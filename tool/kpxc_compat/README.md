# keepassxc-cli round-trip tests

Automated check of the compatibility contract in `CLAUDE.md`: files written by
Secluse Vault's KDBX stack (kpasslib) must open in KeePassXC with every
attribute, value, protect flag, tag and custom data item intact, and files
written by KeePassXC must survive a kpasslib open/edit/save with nothing lost.

**Dummy vaults only.** Tests create throwaway vaults in a temp folder with a
dummy password. Never point this at a real vault.

## Run

Requirements: Dart SDK 3.6+ and `keepassxc-cli` (ships with KeePassXC on
Windows, macOS and Linux; on Ubuntu `apt install keepassxc`).

```sh
cd tool/kpxc_compat
dart pub get
dart test
```

To test a specific KeePassXC build, set `KEEPASSXC_CLI`, for example
`KEEPASSXC_CLI="C:\Program Files\KeePassXC\keepassxc-cli.exe"`.
Without keepassxc-cli the round-trip tests are skipped locally and fail in CI
(when `CI` is set).

## What is checked

| Test | Direction | Verifies |
|---|---|---|
| `kpasslib writes, KeePassXC reads` (KDBX 4.1, 4.0, 3.1) | kpasslib → KeePassXC | Templates group set as `EntryTemplatesGroup`, search off; template custom data; a Login entry's fields (custom, protected, multi-line, Unicode, empty, padded, ISO date, `otp`, `KP2A_URL*`) match exactly in KeePassXC's XML export, through `show -a` per attribute, and as `PROTECTED` in `show --all`; tags; no custom data on real entries |
| `kpasslib edit adds a history version…` | KeePassXC → kpasslib → KeePassXC | One new history version holding the old value; all other fields, tags and custom data unchanged |
| `open and save without changes loses nothing` | KeePassXC → kpasslib → KeePassXC | Full diff of the reserved-keys fixture is empty |
| `editing an unrelated field keeps reserved keys untouched` | KeePassXC → kpasslib → KeePassXC | TOTP, passkey, browser and meta custom data survive an edit |
| `entries added and edited with keepassxc-cli…` | KeePassXC → kpasslib | Standard fields, protected password and history read correctly |
| `snapshot_test.dart` | none | The diff catches dropped or renamed keys, lost protect flags, changed values, dropped tags and custom data |

The source of truth is `keepassxc-cli export -f xml`: unlike `show`, it gives
raw stored values (no placeholder resolution), every `ProtectInMemory` flag, all
custom data and history. `show -a` is checked as well because the contract names it.

`test/fixtures/reserved_keys.xml` holds one example of each reserved name from
`docs/keepassxc-reserved-keys.md`. It is imported with `keepassxc-cli import`,
so the .kdbx under test is written by KeePassXC itself.

## Adding a feature test

When a Secluse Vault feature writes to the vault, add a test that performs the
write through the app's vault engine, then compares
`VaultSnapshot.fromKeePassXml(await cli.exportXml(...))` against the expected
fields. Failing round-trip tests block the merge.
