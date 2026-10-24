import 'dart:io';

/// Product analytics. v1 records nothing.
abstract interface class Analytics {
  void event(String name, [Map<String, Object> params = const {}]);
}

class NoAnalytics implements Analytics {
  const NoAnalytics();
  @override
  void event(String name, [Map<String, Object> params = const {}]) {}
}

/// Crash and error reporting. v1 appends to a local log the user can choose to share.
abstract interface class CrashReporter {
  void record(Object error, StackTrace stack, {bool fatal = false});
}

class LocalLogCrashReporter implements CrashReporter {
  LocalLogCrashReporter(this.logFile, {this.maxBytes = 1 << 20});
  final File logFile;
  final int maxBytes;

  @override
  void record(Object error, StackTrace stack, {bool fatal = false}) {
    try {
      logFile.parent.createSync(recursive: true);
      if (logFile.existsSync() && logFile.lengthSync() > maxBytes) {
        logFile.renameSync('${logFile.path}.1');
      }
      final entry =
          '${DateTime.now().toUtc().toIso8601String()} ${fatal ? 'FATAL' : 'ERROR'} $error\n$stack\n';
      logFile.writeAsStringSync(entry, mode: FileMode.append, flush: true);
    } on FileSystemException {
      // Reporting must never crash the app.
    }
  }
}

/// A plain-text report the user may choose to share: device facts and the local crash log
/// (the newest 64 KB). Nothing is sent anywhere by the app itself.
Future<File> writeDiagnosticsReport({
  required File out,
  required File crashLog,
  required Map<String, Object?> device,
}) async {
  final b = StringBuffer()
    ..writeln('motionZ diagnostics')
    ..writeln('created: ${DateTime.now().toUtc().toIso8601String()}')
    ..writeln(
      'os: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    )
    ..writeln();
  for (final MapEntry(:key, :value) in device.entries) {
    b.writeln('$key: $value');
  }
  b
    ..writeln()
    ..writeln('--- crash log ---');
  for (final f in [File('${crashLog.path}.1'), crashLog]) {
    if (await f.exists()) {
      final text = await f.readAsString();
      b.write(
        text.length > 64 * 1024
            ? text.substring(text.length - 64 * 1024)
            : text,
      );
    }
  }
  await out.parent.create(recursive: true);
  return out.writeAsString(b.toString());
}
