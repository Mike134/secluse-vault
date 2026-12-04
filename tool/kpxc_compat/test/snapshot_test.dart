// SPDX-License-Identifier: GPL-3.0-or-later
//
// Checks that the snapshot comparison itself catches losses, so a passing
// round-trip test means something. Needs no keepassxc-cli.

import 'dart:io';

import 'package:kpxc_compat/kpxc_compat.dart';
import 'package:test/test.dart';

void main() {
  final xml = File('test/fixtures/reserved_keys.xml').readAsStringSync();

  test('identical input has no differences', () {
    expect(
        VaultSnapshot.fromKeePassXml(xml)
            .diff(VaultSnapshot.fromKeePassXml(xml)),
        isEmpty);
  });

  test('parses fields, protect flags, tags and custom data', () {
    final s = VaultSnapshot.fromKeePassXml(xml);
    final e = s.entryByPath('Web/Example Login');
    expect(e.fields['PIN'], const FieldValue('0000', protected: true));
    expect(e.fields['Notes']!.value, 'Line one\nLine two');
    expect(e.tags, ['Login', 'Dummy']);
    expect(e.customData['BrowserSkipAutoSubmit'], 'true');
    expect(e.history, hasLength(1));
    expect(s.entryTemplatesGroup, 'VGVtcGxhdGVzR3JvdXAwMQ==');
    expect(s.metaCustomData.keys, contains('KPXC_BROWSER_dummy-client'));
  });

  final mutations = <String, (String, String)>{
    'dropped reserved attribute': (
      '<String><Key>KP2A_URL_1</Key>',
      '<String><Key>X_RENAMED</Key>'
    ),
    'lost protect flag': (
      '<Value ProtectInMemory="True">0000</Value>',
      '<Value>0000</Value>'
    ),
    'changed value': ('2027-03-31', '2027-3-31'),
    'renamed by case': ('<Key>otp</Key>', '<Key>OTP</Key>'),
    'dropped tag': ('<Tags>Login;Dummy</Tags>', '<Tags>Login</Tags>'),
    'dropped entry custom data': (
      '<Key>BrowserSkipAutoSubmit</Key>',
      '<Key>Other</Key>'
    ),
    'dropped meta custom data': (
      '<Key>KPXC_DECRYPTION_TIME_PREFERENCE</Key>',
      '<Key>Other</Key>'
    ),
    'dropped group custom data': (
      '<Key>BrowserOmitWww</Key>',
      '<Key>Other</Key>'
    ),
    'changed history': ('not-a-real-password-0', 'changed'),
    'cleared templates group': (
      '<EntryTemplatesGroup>VGVtcGxhdGVzR3JvdXAwMQ==',
      '<EntryTemplatesGroup>AAAAAAAAAAAAAAAAAAAAAA=='
    ),
  };
  for (final m in mutations.entries) {
    test('detects ${m.key}', () {
      final (from, to) = m.value;
      expect(xml.contains(from), isTrue,
          reason: 'fixture changed; update test');
      final before = VaultSnapshot.fromKeePassXml(xml);
      final after = VaultSnapshot.fromKeePassXml(xml.replaceFirst(from, to));
      expect(before.diff(after), isNotEmpty);
    });
  }
}
