/// Generation options (voice, role, manner, pace…), shared by every Gapiring front end.
library;

class SpeakOptions {
  final String voice;
  final String role;
  final String? manner;
  final String? pace;
  final bool serious;
  final bool hesitant;
  final bool normalize;
  final double pause;
  final int seed;
  const SpeakOptions({
    this.voice = 'f1',
    this.role = 'assistant',
    this.manner,
    this.pace,
    this.serious = false,
    this.hesitant = false,
    this.normalize = true,
    this.pause = 0.25,
    this.seed = 0,
  });

  Map<String, dynamic> toJson() => {
        'voice': voice,
        'role': role,
        'manner': manner,
        'pace': pace,
        'serious': serious,
        'hesitant': hesitant,
        'normalize': normalize,
        'pause': pause,
        'seed': seed,
      };

  factory SpeakOptions.fromJson(Map<String, dynamic> j) => SpeakOptions(
        voice: j['voice'] as String? ?? 'f1',
        role: j['role'] as String? ?? 'assistant',
        manner: j['manner'] as String?,
        pace: j['pace'] as String?,
        serious: j['serious'] as bool? ?? false,
        hesitant: j['hesitant'] as bool? ?? false,
        normalize: j['normalize'] as bool? ?? true,
        pause: (j['pause'] as num?)?.toDouble() ?? 0.25,
        seed: j['seed'] as int? ?? 0,
      );
}
