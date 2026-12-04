// SPDX-License-Identifier: GPL-3.0-or-later
//
// Normalizes a KeePass 2 XML export (keepassxc-cli export -f xml) into plain
// Dart values that tests can compare. Everything that the compatibility
// contract says must survive a round trip is captured here.

import 'package:collection/collection.dart';
import 'package:xml/xml.dart';

const _deep = DeepCollectionEquality();

/// One string field of an entry.
class FieldValue {
  const FieldValue(this.value, {this.protected = false});

  final String value;
  final bool protected;

  @override
  bool operator ==(Object other) =>
      other is FieldValue &&
      other.value == value &&
      other.protected == protected;

  @override
  int get hashCode => Object.hash(value, protected);

  @override
  String toString() => '${protected ? '[protected] ' : ''}${_short(value)}';
}

class EntrySnapshot {
  EntrySnapshot({
    required this.uuid,
    required this.groupPath,
    required this.fields,
    required this.tags,
    required this.customData,
    required this.attachments,
    required this.history,
    this.qualityCheck,
  });

  final String uuid;

  /// Group names from the root down, joined with '/'. Root name excluded.
  final String groupPath;
  final Map<String, FieldValue> fields;

  /// Raw <Tags> text split on KeePassXC's delimiters (`,` `;` tab), in order.
  final List<String> tags;
  final Map<String, String> customData;
  final Set<String> attachments;
  final List<EntrySnapshot> history;
  final bool? qualityCheck;

  String get title => fields['Title']?.value ?? '';
  String get path => groupPath.isEmpty ? title : '$groupPath/$title';

  /// Everything except history and times, for "nothing lost" comparisons.
  Map<String, Object?> get content => {
        'fields': fields,
        'tags': tags,
        'customData': customData,
        'attachments': attachments,
        'qualityCheck': qualityCheck,
      };

  @override
  String toString() => 'Entry($path, $uuid)';
}

class GroupSnapshot {
  GroupSnapshot(this.uuid, this.path, this.customData, this.enableSearching,
      this.enableAutoType);

  final String uuid;
  final String path;
  final Map<String, String> customData;
  final String? enableSearching;
  final String? enableAutoType;
}

class VaultSnapshot {
  VaultSnapshot({
    required this.metaCustomData,
    required this.entryTemplatesGroup,
    required this.groups,
    required this.entries,
  });

  /// Parses `keepassxc-cli export -f xml` output.
  factory VaultSnapshot.fromKeePassXml(String xml) {
    final doc = XmlDocument.parse(xml);
    final file = doc.getElement('KeePassFile')!;
    final meta = file.getElement('Meta')!;
    final root = file.getElement('Root')!.getElement('Group')!;

    final groups = <String, GroupSnapshot>{};
    final entries = <String, EntrySnapshot>{};

    void walk(XmlElement group, String path) {
      final uuid = _text(group, 'UUID');
      groups[uuid] = GroupSnapshot(
        uuid,
        path,
        _customData(group),
        group.getElement('EnableSearching')?.innerText,
        group.getElement('EnableAutoType')?.innerText,
      );
      for (final e in group.findElements('Entry')) {
        final entry = _entry(e, path);
        entries[entry.uuid] = entry;
      }
      for (final child in group.findElements('Group')) {
        final name = _text(child, 'Name');
        walk(child, path.isEmpty ? name : '$path/$name');
      }
    }

    walk(root, '');

    final templates = meta.getElement('EntryTemplatesGroup')?.innerText;
    return VaultSnapshot(
      metaCustomData: _customData(meta),
      entryTemplatesGroup:
          (templates == null || templates == _zeroUuid) ? null : templates,
      groups: groups,
      entries: entries,
    );
  }

  final Map<String, String> metaCustomData;
  final String? entryTemplatesGroup;
  final Map<String, GroupSnapshot> groups;
  final Map<String, EntrySnapshot> entries;

  EntrySnapshot entryByPath(String path) =>
      entries.values.singleWhere((e) => e.path == path,
          orElse: () => throw StateError('no entry at $path'));

  /// Lists every difference in stored content between two snapshots.
  /// Empty means nothing was lost, added or changed.
  List<String> diff(VaultSnapshot after, {bool includeHistory = true}) {
    final out = <String>[];
    void cmpMap(String where, Map a, Map b) {
      for (final k in {...a.keys, ...b.keys}) {
        if (!a.containsKey(k)) {
          out.add('$where: added "$k" = ${b[k]}');
        } else if (!b.containsKey(k)) {
          out.add('$where: removed "$k" (was ${a[k]})');
        } else if (!_deep.equals(a[k], b[k])) {
          out.add('$where: "$k" changed ${a[k]} -> ${b[k]}');
        }
      }
    }

    cmpMap('meta customData', metaCustomData, after.metaCustomData);
    if (entryTemplatesGroup != after.entryTemplatesGroup) {
      out.add(
          'EntryTemplatesGroup $entryTemplatesGroup -> ${after.entryTemplatesGroup}');
    }
    for (final id in {...groups.keys, ...after.groups.keys}) {
      final a = groups[id], b = after.groups[id];
      if (a == null || b == null) {
        out.add('group $id ${a == null ? 'added' : 'removed'}');
        continue;
      }
      cmpMap('group ${a.path} customData', a.customData, b.customData);
      if (a.enableSearching != b.enableSearching) {
        out.add(
            'group ${a.path} EnableSearching ${a.enableSearching} -> ${b.enableSearching}');
      }
    }
    for (final id in {...entries.keys, ...after.entries.keys}) {
      final a = entries[id], b = after.entries[id];
      if (a == null || b == null) {
        out.add('entry $id ${a == null ? 'added' : 'removed'}');
        continue;
      }
      cmpMap('entry ${a.path}', a.content, b.content);
      if (includeHistory) {
        if (a.history.length != b.history.length) {
          out.add(
              'entry ${a.path} history ${a.history.length} -> ${b.history.length}');
        } else {
          for (var i = 0; i < a.history.length; i++) {
            cmpMap('entry ${a.path} history[$i]', a.history[i].content,
                b.history[i].content);
          }
        }
      }
    }
    return out;
  }
}

const _zeroUuid = 'AAAAAAAAAAAAAAAAAAAAAA==';

String _text(XmlElement parent, String name) =>
    parent.getElement(name)?.innerText ?? '';

String _short(String s) {
  final oneLine = s.replaceAll('\n', r'\n');
  return oneLine.length > 60
      ? '"${oneLine.substring(0, 57)}..."'
      : '"$oneLine"';
}

/// Custom data keys KeePassXC generates itself and rewrites on every load
/// (CustomData::isAutoGenerated). Their values are not stable between two
/// exports of the same file, so they are left out of comparisons.
const autoGeneratedCustomDataKeys = {'_LAST_MODIFIED', 'KPXC_RANDOM_SLUG'};

Map<String, String> _customData(XmlElement parent) {
  final cd = parent.getElement('CustomData');
  if (cd == null) return {};
  return {
    for (final item in cd.findElements('Item'))
      if (!autoGeneratedCustomDataKeys.contains(_text(item, 'Key')))
        _text(item, 'Key'): _text(item, 'Value'),
  };
}

final _tagDelimiters = RegExp(r'[,;\t]');

EntrySnapshot _entry(XmlElement e, String groupPath) {
  final fields = <String, FieldValue>{};
  for (final s in e.findElements('String')) {
    final value = s.getElement('Value');
    fields[_text(s, 'Key')] = FieldValue(
      value?.innerText ?? '',
      protected: (value?.getAttribute('ProtectInMemory') ?? '').toLowerCase() ==
          'true',
    );
  }
  final tagsText = _text(e, 'Tags');
  final quality = e.getElement('QualityCheck')?.innerText;
  return EntrySnapshot(
    uuid: _text(e, 'UUID'),
    groupPath: groupPath,
    fields: fields,
    tags: tagsText
        .split(_tagDelimiters)
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList(),
    customData: _customData(e),
    attachments: {for (final b in e.findElements('Binary')) _text(b, 'Key')},
    history: [
      for (final h
          in e.getElement('History')?.findElements('Entry') ?? <XmlElement>[])
        _entry(h, groupPath),
    ],
    qualityCheck: quality == null ? null : quality.toLowerCase() == 'true',
  );
}
