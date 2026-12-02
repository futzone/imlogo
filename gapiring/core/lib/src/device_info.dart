import 'dart:io';

import 'catalog.dart' show DeviceSpec;

export 'catalog.dart' show DeviceSpec;

Future<String> _run(String cmd, List<String> args) async {
  try {
    final r = await Process.run(cmd, args);
    return (r.stdout as String).trim();
  } catch (_) {
    return '';
  }
}

Future<DeviceSpec> detectDevice(String dataDir) async {
  var ram = 0.0, disk = 0.0;
  var arch = '', cpu = '';
  final cores = Platform.numberOfProcessors;
  if (Platform.isMacOS) {
    ram = (int.tryParse(await _run('sysctl', ['-n', 'hw.memsize'])) ?? 0) / 1073741824;
    arch = await _run('uname', ['-m']);
    cpu = await _run('sysctl', ['-n', 'machdep.cpu.brand_string']);
    final df = (await _run('df', ['-k', dataDir])).split('\n');
    if (df.length > 1) disk = (int.tryParse(df[1].split(RegExp(r'\s+'))[3]) ?? 0) / 1048576;
  } else if (Platform.isWindows) {
    final out = await _run('powershell', [
      '-NoProfile',
      '-Command',
      r"$m=(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory;"
          r"$c=(Get-CimInstance Win32_Processor | Select-Object -First 1).Name;"
          r"$d=(Get-PSDrive -Name ($env:LOCALAPPDATA.Substring(0,1))).Free;"
          r'"$m|$c|$d"'
    ]);
    final p = out.split('|');
    if (p.length == 3) {
      ram = (int.tryParse(p[0].trim()) ?? 0) / 1073741824;
      cpu = p[1].trim();
      disk = (int.tryParse(p[2].trim()) ?? 0) / 1073741824;
    }
    arch = Platform.environment['PROCESSOR_ARCHITECTURE'] ?? '';
  } else if (Platform.isAndroid || Platform.isLinux) {
    try {
      final mem = File('/proc/meminfo').readAsLinesSync().firstWhere((l) => l.startsWith('MemTotal'));
      ram = int.parse(RegExp(r'\d+').firstMatch(mem)![0]!) / 1048576;
    } catch (_) {}
    try {
      final info = File('/proc/cpuinfo').readAsLinesSync();
      cpu = info
          .firstWhere((l) => l.startsWith('Hardware') || l.startsWith('model name'), orElse: () => ': ')
          .split(':')
          .last
          .trim();
    } catch (_) {}
    final df = (await _run('df', ['-k', dataDir])).split('\n');
    if (df.length > 1) {
      final cols = df.last.split(RegExp(r'\s+'));
      if (cols.length > 3) disk = (int.tryParse(cols[3]) ?? 0) / 1048576;
    }
  }
  if (ram <= 0) ram = 4;
  if (disk <= 0) disk = 10;
  return DeviceSpec(
      os: Platform.operatingSystem, arch: arch, ramGb: ram, cores: cores, freeDiskGb: disk, cpu: cpu);
}
