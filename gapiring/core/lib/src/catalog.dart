// The Gapiring v2 model variants on Hugging Face, and the choice of one for this device.

const hfRepo = 'islomov/gapi-uz-gapiring-v2';
const hfBase = 'https://huggingface.co/$hfRepo/resolve/main';

class ModelFile {
  final String path; // inside the repo, e.g. edge/bundle.json
  final int size;
  const ModelFile(this.path, this.size);
  String get url => '$hfBase/$path';
  String get name => path.split('/').skip(1).join('/');
}

enum Tier { light, balanced, high }

class ModelVariant {
  final String id;
  final String title;
  final String subtitle;
  final String suffix; // "_int8" or ""
  final int params; // millions
  final int peakRamMb;
  final double speed; // x real time on a desktop CPU (model card)
  final int quality; // 1..5, relative
  final Tier tier;
  final List<ModelFile> files;
  const ModelVariant({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.suffix,
    required this.params,
    required this.peakRamMb,
    required this.speed,
    required this.quality,
    required this.tier,
    required this.files,
  });

  int get totalBytes => files.fold(0, (a, f) => a + f.size);
}

const _shared = [
  ('tokenizer.json', 130097),
  ('voices/f1.bin', 266240),
  ('voices/m1.bin', 266240),
];

List<ModelFile> _files(String folder, int bundle, List<(String, int)> graphs) => [
      ModelFile('$folder/bundle.json', bundle),
      for (final s in _shared) ModelFile('$folder/${s.$1}', s.$2),
      for (final g in graphs) ModelFile('$folder/${g.$1}', g.$2),
    ];

final catalog = <ModelVariant>[
  ModelVariant(
    id: 'edge',
    title: 'Gapiring Edge',
    subtitle: 'Yengil va tez. Har qanday kompyuter va telefon uchun.',
    suffix: '_int8',
    params: 110,
    peakRamMb: 300,
    speed: 9.7,
    quality: 3,
    tier: Tier.light,
    files: _files('edge', 10703, [
      ('text_conditioner_int8.onnx', 8274203),
      ('flow_lm_main_int8.onnx', 76290641),
      ('flow_lm_flow_int8.onnx', 10048804),
      ('mimi_decoder_int8.onnx', 22599552),
    ]),
  ),
  ModelVariant(
    id: 'large_int8',
    title: 'Gapiring Large',
    subtitle: 'Yuqori sifat, siqilgan (int8). Zamonaviy kompyuterlar uchun.',
    suffix: '_int8',
    params: 336,
    peakRamMb: 760,
    speed: 3.8,
    quality: 4,
    tier: Tier.balanced,
    files: _files('large', 23346, [
      ('text_conditioner_int8.onnx', 8274203),
      ('flow_lm_main_int8.onnx', 305024392),
      ('flow_lm_flow_int8.onnx', 10048804),
      ('mimi_decoder_int8.onnx', 22599552),
    ]),
  ),
  ModelVariant(
    id: 'large',
    title: 'Gapiring Large Pro',
    subtitle: "To'liq aniqlik (fp32). Eng yuqori sifat, kuchli kompyuter talab qiladi.",
    suffix: '',
    params: 336,
    peakRamMb: 1900,
    speed: 1.8,
    quality: 5,
    tier: Tier.high,
    files: _files('large', 23346, [
      ('text_conditioner.onnx', 16548060),
      ('flow_lm_main.onnx', 1209446807),
      ('flow_lm_flow.onnx', 39090732),
      ('mimi_decoder.onnx', 41362208),
    ]),
  ),
];

ModelVariant variantById(String id) => catalog.firstWhere((v) => v.id == id);

enum Fit { recommended, ok, highPerformance, tooHeavy }

class Recommendation {
  final ModelVariant recommended;
  final Map<String, Fit> fit;
  final String reason;
  Recommendation(this.recommended, this.fit, this.reason);
}

Recommendation recommend(DeviceSpec d) {
  final ram = d.ramGb;
  final ModelVariant pick;
  String reason;
  if (d.isMobile || ram < 6 || d.cores < 4) {
    pick = catalog[0];
    reason = '${ram.toStringAsFixed(0)} GB RAM va ${d.cores} yadroli qurilma uchun Edge eng barqaror ishlaydi.';
  } else if (ram >= 16 && d.cores >= 8 && d.freeDiskGb > 4) {
    pick = catalog[1];
    reason = 'Kompyuteringiz kuchli: Large sifat va tezlikning eng yaxshi muvozanatini beradi. '
        'Pro versiyasini ham ishlata olasiz.';
  } else {
    pick = catalog[1];
    reason = '${ram.toStringAsFixed(0)} GB RAM uchun Large (int8) sifat va tezlik muvozanatini beradi.';
  }
  final fit = <String, Fit>{};
  for (final v in catalog) {
    final needGb = v.peakRamMb / 1024;
    if (v == pick) {
      fit[v.id] = Fit.recommended;
    } else if (needGb * 2.5 > ram || v.totalBytes / 1e9 > d.freeDiskGb) {
      fit[v.id] = v.tier.index > pick.tier.index ? Fit.tooHeavy : Fit.ok;
    } else {
      fit[v.id] = v.tier.index > pick.tier.index ? Fit.highPerformance : Fit.ok;
    }
  }
  return Recommendation(pick, fit, reason);
}

class DeviceSpec {
  final String os;
  final String arch;
  final double ramGb;
  final int cores;
  final double freeDiskGb;
  final String cpu;
  const DeviceSpec(
      {required this.os,
      required this.arch,
      required this.ramGb,
      required this.cores,
      required this.freeDiskGb,
      required this.cpu});

  bool get isMobile => os == 'android' || os == 'ios';
}
