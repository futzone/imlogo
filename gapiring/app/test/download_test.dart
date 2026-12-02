// GAPIRING_DL_ROOT=<dir> flutter test test/download_test.dart
import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gapiring_core/native.dart';

void main() {
  test('download edge with resume', () async {
    final root = Platform.environment['GAPIRING_DL_ROOT'];
    if (root == null) return;
    final store = ModelStore(root);
    final v = variantById('edge');
    // start, cancel midway, then resume
    final cancel = Completer<void>();
    try {
      await for (final p in store.download(v, cancel: cancel)) {
        if (p.received > 30e6 && !cancel.isCompleted) cancel.complete();
      }
    } catch (e) {
      print('cancelled: $e');
    }
    expect(store.isInstalled(v), isFalse);
    DownloadProgress? last;
    await for (final p in store.download(v)) {
      last = p;
    }
    print('done ${last?.received}/${last?.total} at ${(last!.bytesPerSec / 1e6).toStringAsFixed(1)} MB/s');
    expect(store.isInstalled(v), isTrue);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
