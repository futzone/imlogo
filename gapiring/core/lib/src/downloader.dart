// Resumable download of a model variant from Hugging Face into <data>/models/<id>/.
import 'dart:async';
import 'dart:io';

import 'catalog.dart';

class DownloadProgress {
  final int received;
  final int total;
  final String file;
  final double bytesPerSec;
  DownloadProgress(this.received, this.total, this.file, this.bytesPerSec);
  double get fraction => total == 0 ? 0 : received / total;
}

class ModelStore {
  final String root; // <app support>/models
  ModelStore(this.root);

  String dirOf(ModelVariant v) => '$root/${v.id}';

  bool isInstalled(ModelVariant v) {
    final d = dirOf(v);
    if (!File('$d/.complete').existsSync()) return false;
    return v.files.every((f) => File('$d/${f.name}').existsSync());
  }

  List<ModelVariant> installed() => catalog.where(isInstalled).toList();

  Future<void> remove(ModelVariant v) async {
    final d = Directory(dirOf(v));
    if (d.existsSync()) await d.delete(recursive: true);
  }

  /// Downloads missing or partial files (HTTP Range resume). Cancel with [cancel].
  Stream<DownloadProgress> download(ModelVariant v, {Completer<void>? cancel}) async* {
    final dir = dirOf(v);
    await Directory('$dir/voices').create(recursive: true);
    final client = HttpClient()..userAgent = 'Gapiring-Desktop/1.0';
    final total = v.totalBytes;
    var done = 0;
    for (final f in v.files) {
      final file = File('$dir/${f.name}');
      if (file.existsSync() && file.lengthSync() == f.size) done += f.size;
    }
    final sw = Stopwatch()..start();
    var sinceStart = 0;
    try {
      for (final f in v.files) {
        final file = File('$dir/${f.name}');
        if (file.existsSync() && file.lengthSync() == f.size) continue;
        final part = File('${file.path}.part');
        var have = part.existsSync() ? part.lengthSync() : 0;
        if (have > f.size) {
          part.deleteSync();
          have = 0;
        }
        var attempt = 0;
        while (true) {
          try {
            final req = await client.getUrl(Uri.parse(f.url));
            if (have > 0) req.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
            final res = await req.close();
            if (res.statusCode == 200 && have > 0) {
              have = 0; // server ignored Range
            } else if (res.statusCode != 200 && res.statusCode != 206) {
              throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(f.url));
            }
            final sink = part.openWrite(mode: have > 0 ? FileMode.append : FileMode.write);
            var last = 0;
            try {
              await for (final chunk in res) {
                if (cancel?.isCompleted ?? false) throw const _Cancelled();
                sink.add(chunk);
                have += chunk.length;
                sinceStart += chunk.length;
                if (sw.elapsedMilliseconds - last > 120) {
                  last = sw.elapsedMilliseconds;
                  yield DownloadProgress(done + have, total, f.name, sinceStart / (sw.elapsedMilliseconds / 1000));
                }
              }
            } finally {
              await sink.close();
            }
            break;
          } on _Cancelled {
            rethrow;
          } catch (e) {
            if (++attempt >= 5) rethrow;
            await Future<void>.delayed(Duration(seconds: 2 * attempt));
            have = part.existsSync() ? part.lengthSync() : 0;
          }
        }
        if (part.lengthSync() != f.size) {
          throw StateError('${f.name}: hajm mos emas (${part.lengthSync()} != ${f.size})');
        }
        await part.rename(file.path);
        done += f.size;
        yield DownloadProgress(done, total, f.name, sinceStart / (sw.elapsedMilliseconds / 1000 + 1e-3));
      }
      await File('$dir/.complete').writeAsString(DateTime.now().toIso8601String());
    } finally {
      client.close(force: true);
    }
  }
}

class _Cancelled implements Exception {
  const _Cancelled();
  @override
  String toString() => 'Yuklab olish bekor qilindi';
}
