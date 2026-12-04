// SPDX-License-Identifier: GPL-3.0-or-later
//
// Round-trip compatibility tests: Secluse Vault's KDBX stack (kpasslib) and
// KeePassXC must read each other's files with nothing lost. See
// docs/keepassxc-compatibility-tests.md. DUMMY VAULTS ONLY.

import 'dart:io';

import 'package:kpasslib/kpasslib.dart';
import 'package:kpxc_compat/kpxc_compat.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Dummy master password for throwaway test vaults.
const dummyPassword = 'dummy-master-password';

final cli = KpxcCli();
late Directory tmp;
String? skipReason;

KdbxCredentials get creds =>
    KdbxCredentials(password: ProtectedData.fromString(dummyPassword));

Future<KdbxDatabase> openWithKpasslib(String path) async =>
    KdbxDatabase.fromBytes(
        data: await File(path).readAsBytes(), credentials: creds);

/// Same pattern the app must use: temp file, then rename over the original.
Future<void> saveWithKpasslib(KdbxDatabase db, String path) async {
  final temp = File('$path.tmp');
  await temp.writeAsBytes(await db.save(), flush: true);
  await temp.rename(path);
}

Future<VaultSnapshot> snapshotViaKeePassXC(String path) async =>
    VaultSnapshot.fromKeePassXml(await cli.exportXml(path, dummyPassword));

KdbxEntry entryByTitle(KdbxDatabase db, String title) =>
    db.root.allEntries.singleWhere((e) => e.fields['Title']?.text == title);

KdbxTextField text(String value, {bool protected = false}) =>
    KdbxTextField.fromText(text: value, protected: protected);

/// The fields a Secluse Vault "Login" entry is expected to store, exactly.
final loginFields = <String, FieldValue>{
  'Title': const FieldValue('Dummy Bank'),
  'UserName': const FieldValue('dummy.user'),
  'Password': const FieldValue('not-a-real-password', protected: true),
  'URL': const FieldValue('https://bank.example.com'),
  'Notes': const FieldValue(
      'First line\nSecond line\n\tindented, with "quotes" & <angle>'),
  'Account Number': const FieldValue('00-0000-0000000-00'),
  'PIN': const FieldValue('0000', protected: true),
  'Expiry Date': const FieldValue('2027-03-31'),
  'Security answer: first pet?': const FieldValue('Dummy Dog', protected: true),
  'Café ☕ field': const FieldValue('naïve – ✓ 日本語'),
  'Empty field': const FieldValue(''),
  'Leading and trailing spaces': const FieldValue('  padded  '),
  // Reserved names written by Secluse Vault must look exactly as KeePassXC
  // writes them (docs/keepassxc-reserved-keys.md).
  'otp': const FieldValue(
      'otpauth://totp/Dummy:dummy.user?secret=JBSWY3DPEHPK3PXP&period=30&digits=6&issuer=Dummy',
      protected: true),
  'KP2A_URL': const FieldValue('https://alt.bank.example.com'),
  'KP2A_URL_1': const FieldValue('androidapp://com.example.dummybank'),
};

void main() {
  setUpAll(() async {
    final version = await cli.version();
    if (version == null) {
      skipReason =
          'keepassxc-cli not found. Install KeePassXC or set KEEPASSXC_CLI.';
      if (Platform.environment['CI'] != null) fail(skipReason!);
      return;
    }
    stderr.writeln('Using keepassxc-cli $version (${cli.executable})');
    tmp = await Directory.systemTemp.createTemp('secluse_kpxc_');
  });

  tearDownAll(() async {
    if (skipReason == null) await tmp.delete(recursive: true);
  });

  group('kpasslib writes, KeePassXC reads', () {
    for (final version in [(4, 1), (4, 0), (3, 1)]) {
      final label = 'KDBX ${version.$1}.${version.$2}';

      test('$label: template, entry, fields, protect flags, tags, custom data',
          () async {
        if (skipReason != null) return markTestSkipped(skipReason!);
        final path =
            p.join(tmp.path, 'kpasslib_${version.$1}${version.$2}.kdbx');

        final db = KdbxDatabase.create(credentials: creds, name: 'Dummy Vault');
        db.version = version;

        // Template group, marked the standard way and hidden from search.
        final templates = db.createGroup(parent: db.root, name: 'Templates')
          ..isSearchingEnabled = false
          ..isAutoTypeEnabled = false;
        db.meta.entryTemplatesGroup = templates.uuid;
        final template = db.createEntry(parent: templates);
        template.fields.addAll({
          for (final e in loginFields.entries)
            e.key: text(e.key == 'Title' ? 'Login' : '',
                protected: e.value.protected),
        });
        template.customData = KdbxCustomData()
          ..map['SecluseTemplate'] = KdbxCustomItem(
              value: '{"v":1,"fields":[{"name":"PIN","type":"secret"}]}');

        // A real entry cloned from the template: only fields and a tag.
        final finance = db.createGroup(parent: db.root, name: 'Finance');
        final entry = db.createEntry(parent: finance);
        entry.fields.addAll({
          for (final e in loginFields.entries)
            e.key: text(e.value.value, protected: e.value.protected),
        });
        entry.tags = ['Login', 'Dummy'];

        await saveWithKpasslib(db, path);

        // Source of truth: KeePassXC's own decrypted XML.
        final snap = await snapshotViaKeePassXC(path);
        expect(snap.entryTemplatesGroup, templates.uuid.string);
        final tGroup = snap.groups[templates.uuid.string]!;
        expect(tGroup.enableSearching?.toLowerCase(), 'false');

        final tEntry = snap.entries[template.uuid.string]!;
        expect(tEntry.customData.keys, contains('SecluseTemplate'));

        final got = snap.entryByPath('Finance/Dummy Bank');
        expect(got.fields, equals(loginFields),
            reason: 'every attribute, value and protect flag must match');
        expect(got.tags.toSet(), {'Login', 'Dummy'});
        expect(got.customData, isEmpty,
            reason: 'real entries carry nothing extra (contract rule 4)');

        // Contract enforcement wording: keepassxc-cli show -a per attribute.
        for (final e in loginFields.entries) {
          final shown = await cli.showAttribute(
              path, dummyPassword, 'Finance/Dummy Bank', e.key);
          expect(shown, e.value.value, reason: 'show -a "${e.key}"');
        }
        expect(
            await cli.showAttribute(
                path, dummyPassword, 'Finance/Dummy Bank', 'Tags'),
            anyOf('Login,Dummy', 'Dummy,Login'));

        // Protect flags as KeePassXC reports them without -s.
        final masked =
            await cli.showAll(path, dummyPassword, 'Finance/Dummy Bank');
        for (final e in loginFields.entries.where((e) => e.value.protected)) {
          expect(masked, contains('${e.key}: PROTECTED\n'));
        }
        expect(masked, isNot(contains('not-a-real-password')));
      });
    }
  });

  test('kpasslib edit adds a history version and keeps everything else',
      () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    final path = p.join(tmp.path, 'edit.kdbx');
    await cli.importXml(_fixture('reserved_keys.xml'), path, dummyPassword);
    final before = await snapshotViaKeePassXC(path);
    final beforeEntry = before.entryByPath('Web/Example Login');

    final db = await openWithKpasslib(path);
    final entry = entryByTitle(db, 'Example Login');
    entry.pushHistory();
    entry.fields['PIN'] = text('1111', protected: true);
    entry.times.touch();
    await saveWithKpasslib(db, path);

    final after = await snapshotViaKeePassXC(path);
    final afterEntry = after.entryByPath('Web/Example Login');
    expect(afterEntry.fields['PIN'], const FieldValue('1111', protected: true));
    expect(afterEntry.history.length, beforeEntry.history.length + 1);
    expect(afterEntry.history.last.fields['PIN'],
        const FieldValue('0000', protected: true));

    final expected = Map.of(beforeEntry.fields)
      ..['PIN'] = const FieldValue('1111', protected: true);
    expect(afterEntry.fields, equals(expected));
    expect(afterEntry.customData, beforeEntry.customData);
    expect(afterEntry.tags, beforeEntry.tags);
  });

  group('KeePassXC writes, kpasslib preserves', () {
    test('open and save without changes loses nothing', () async {
      if (skipReason != null) return markTestSkipped(skipReason!);
      final path = p.join(tmp.path, 'reserved.kdbx');
      await cli.importXml(_fixture('reserved_keys.xml'), path, dummyPassword);
      final before = await snapshotViaKeePassXC(path);
      expect(before.entries, hasLength(6), reason: 'fixture imported');

      final db = await openWithKpasslib(path);
      await saveWithKpasslib(db, path);

      final after = await snapshotViaKeePassXC(path);
      expect(before.diff(after), isEmpty);
    });

    test('editing an unrelated field keeps reserved keys untouched', () async {
      if (skipReason != null) return markTestSkipped(skipReason!);
      final path = p.join(tmp.path, 'reserved_edit.kdbx');
      await cli.importXml(_fixture('reserved_keys.xml'), path, dummyPassword);
      final before = await snapshotViaKeePassXC(path);

      final db = await openWithKpasslib(path);
      for (final title in ['Example Login', 'Dummy Passkey', 'Legacy TOTP']) {
        final e = entryByTitle(db, title);
        e.pushHistory();
        e.fields['Notes'] = text('edited by Secluse Vault');
        e.times.touch();
      }
      await saveWithKpasslib(db, path);

      final after = await snapshotViaKeePassXC(path);
      final changes = before
          .diff(after, includeHistory: false)
          .where((d) => !d.contains('"Notes"') && !d.contains('"fields"'))
          .toList();
      expect(changes, isEmpty);
      for (final title in ['Example Login', 'Dummy Passkey', 'Legacy TOTP']) {
        final b = before.entries.values.singleWhere((e) => e.title == title);
        final a = after.entries[b.uuid]!;
        final expected = Map.of(b.fields)
          ..['Notes'] = const FieldValue('edited by Secluse Vault');
        expect(a.fields, equals(expected), reason: title);
      }
    });

    test('entries added and edited with keepassxc-cli read back in kpasslib',
        () async {
      if (skipReason != null) return markTestSkipped(skipReason!);
      final path = p.join(tmp.path, 'cli_written.kdbx');
      await cli.createDatabase(path, dummyPassword);
      await cli.addEntry(path, dummyPassword, 'CLI Entry',
          username: 'cli.user',
          url: 'https://cli.example.com',
          notes: 'from keepassxc-cli',
          entryPassword: 'not-a-real-password-cli');
      await cli.editEntry(path, dummyPassword, 'CLI Entry',
          title: 'CLI Entry Renamed');

      final db = await openWithKpasslib(path);
      final e = entryByTitle(db, 'CLI Entry Renamed');
      expect(e.fields['UserName']?.text, 'cli.user');
      expect(e.fields['URL']?.text, 'https://cli.example.com');
      expect(e.fields['Notes']?.text, 'from keepassxc-cli');
      expect(e.fields['Password']?.text, 'not-a-real-password-cli');
      expect(e.fields['Password'], isA<ProtectedTextField>());
      expect(e.history, isNotEmpty, reason: 'keepassxc-cli edit keeps history');
    });
  });
}

String _fixture(String name) => p.join('test', 'fixtures', name);
