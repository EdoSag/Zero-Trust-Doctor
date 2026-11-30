import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// What a program printed and how it ended.
class CommandResult {
  const CommandResult(this.exitCode, this.out, this.err);

  final int exitCode;
  final String out;
  final String err;

  bool get ok => exitCode == 0;
}

/// Runs the system's own read-only tools. Tests give canned answers.
abstract interface class CommandRunner {
  /// Null when the program is not on this device or did not finish in
  /// [timeout].
  Future<CommandResult?> run(
    String program,
    List<String> arguments, {
    Duration timeout,
  });
}

/// Starts the program directly, never through a shell, so no argument is
/// ever read as a command.
class SystemCommandRunner implements CommandRunner {
  const SystemCommandRunner();

  @override
  Future<CommandResult?> run(
    String program,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final Process process;
    try {
      process = await Process.start(
        program,
        arguments,
        // English output on Linux, whatever the system's language, so the
        // parsers read the same words everywhere.
        environment: Platform.isWindows ? null : const {'LC_ALL': 'C'},
        runInShell: false,
      );
    } on ProcessException {
      return null;
    }
    // Nothing is ever typed into these tools.
    unawaited(process.stdin.close().catchError((Object _) {}));
    const decoder = Utf8Decoder(allowMalformed: true);
    final out = process.stdout.transform(decoder).join();
    final err = process.stderr.transform(decoder).join();
    try {
      final code = await process.exitCode.timeout(timeout);
      return CommandResult(code, await out, await err);
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      return null;
    }
  }
}
