// SPDX-License-Identifier: GPL-3.0-or-later
//
// Thin wrapper around the keepassxc-cli binary. Passwords are passed on stdin,
// never on the command line, so they do not show up in process listings.

import 'dart:convert';
import 'dart:io';

/// Thrown when keepassxc-cli exits with a non-zero status.
class KpxcCliException implements Exception {
  KpxcCliException(this.args, this.exitCode, this.stderr);

  final List<String> args;
  final int exitCode;
  final String stderr;

  @override
  String toString() =>
      'keepassxc-cli ${args.join(' ')} failed ($exitCode): ${stderr.trim()}';
}

/// Drives keepassxc-cli. Set KEEPASSXC_CLI to point at a specific binary
/// (for example a KeePassXC 2.8 build); otherwise `keepassxc-cli` on PATH.
class KpxcCli {
  KpxcCli({String? executable})
      : executable = executable ??
            Platform.environment['KEEPASSXC_CLI'] ??
            'keepassxc-cli';

  final String executable;

  /// Lowest target decryption time keepassxc-cli accepts, in ms. Keeps the
  /// KDF cheap so tests run fast. Dummy vaults only.
  static const fastDecryptionMs = '100';

  Future<String> run(List<String> args,
      {List<String> stdinLines = const []}) async {
    final process = await Process.start(executable, args,
        environment: {'QT_QPA_PLATFORM': 'offscreen'});
    for (final line in stdinLines) {
      process.stdin.writeln(line);
    }
    await process.stdin.close();
    final out = process.stdout.transform(utf8.decoder).join();
    final err = process.stderr.transform(utf8.decoder).join();
    final code = await process.exitCode;
    if (code != 0) {
      throw KpxcCliException(args, code, await err);
    }
    return out;
  }

  /// Returns null if the binary cannot be started.
  Future<String?> version() async {
    try {
      return (await run(['--version'])).trim();
    } on ProcessException {
      return null;
    }
  }

  Future<void> createDatabase(String dbPath, String password) => run(
        ['db-create', '-q', '-p', '-t', fastDecryptionMs, dbPath],
        stdinLines: [password, password],
      );

  /// Creates [dbPath] from a KeePass 2 XML file.
  Future<void> importXml(String xmlPath, String dbPath, String password) => run(
        ['import', '-q', '-p', '-t', fastDecryptionMs, xmlPath, dbPath],
        stdinLines: [password, password],
      );

  /// Decrypted KeePass 2 XML of the whole database. This is the raw stored
  /// data: values are not placeholder-resolved and every ProtectInMemory flag,
  /// tag, custom data item and history version is present.
  Future<String> exportXml(String dbPath, String password) =>
      run(['export', '-q', '-f', 'xml', dbPath], stdinLines: [password]);

  /// `show --all`: every attribute plus Uuid and Tags, one `Name: value` per
  /// line. Without [showProtected], protected values print as `PROTECTED`.
  /// Note: values are placeholder-resolved and multi-line values span lines,
  /// so use [exportXml] for exact comparisons.
  Future<String> showAll(String dbPath, String password, String entryPath,
          {bool showProtected = false}) =>
      run([
        'show',
        '-q',
        '--all',
        if (showProtected) '-s',
        dbPath,
        entryPath,
      ], stdinLines: [
        password
      ]);

  /// `show -a <name>`: the single value of one attribute.
  Future<String> showAttribute(
      String dbPath, String password, String entryPath, String name) async {
    final out = await run(['show', '-q', '-a', name, dbPath, entryPath],
        stdinLines: [password]);
    return out.endsWith('\n') ? out.substring(0, out.length - 1) : out;
  }

  Future<void> addEntry(String dbPath, String password, String entryPath,
          {String? username,
          String? url,
          String? notes,
          String? entryPassword}) =>
      run([
        'add',
        '-q',
        if (username != null) ...['-u', username],
        if (url != null) ...['--url', url],
        if (notes != null) ...['--notes', notes],
        if (entryPassword != null) '-p',
        dbPath,
        entryPath,
      ], stdinLines: [
        password,
        if (entryPassword != null) entryPassword
      ]);

  Future<void> editEntry(String dbPath, String password, String entryPath,
          {String? title, String? username, String? url, String? notes}) =>
      run([
        'edit',
        '-q',
        if (title != null) ...['-t', title],
        if (username != null) ...['-u', username],
        if (url != null) ...['--url', url],
        if (notes != null) ...['--notes', notes],
        dbPath,
        entryPath,
      ], stdinLines: [
        password
      ]);
}
