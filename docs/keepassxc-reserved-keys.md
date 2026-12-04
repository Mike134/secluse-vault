# Reserved attributes and custom data used by KeePassXC

Compiled from the KeePassXC source at tag **2.8.0** (latest stable on 2026-12-04,
commit `1c2f23ef5914c0f442a00533def1689857afb5a7`). Every row links to the
file and line that defines or uses the name. Re-check this list when KeePassXC
releases a new minor version.

Rule 5 of the compatibility contract in `CLAUDE.md` applies to everything here:
Secluse Vault **reads and preserves** these names but never renames,
reformats or removes them. The UI should show them under their own feature
(TOTP, additional URLs, passkey, browser settings) or under "Other fields",
never as editable free-form fields unless the user asks for that.

Source links use `https://github.com/keepassxreboot/keepassxc/blob/2.8.0/` as base,
shortened to `src/...` below.

## 1. Entry string attributes

All names are case-sensitive in KDBX. Note that `keepassxc-cli show -a` also
matches attribute names case-insensitively (`src/cli/Utils.cpp` L408-L420), which
is one more reason for contract rule 8 (no names that differ only in case).

### Standard fields

| Name | Notes | Source |
|---|---|---|
| `Title`, `UserName`, `Password`, `URL`, `Notes` | The five default attributes. `Password` is protected by default (database MemoryProtection). | [src/core/EntryAttributes.cpp L27-L33](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L27-L33) |

### TOTP

| Name | Written by KeePassXC? | Notes | Source |
|---|---|---|---|
| `otp` | Yes (default) | `otpauth://` URI, stored **protected**. KeePassXC's default format. Also read in KeeOTP form (`key=…&size=…&step=…`). | [src/core/Totp.h L70](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Totp.h#L70), [src/core/Entry.cpp L609-L627](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Entry.cpp#L609-L627), [src/core/Totp.cpp L96-L127](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Totp.cpp#L96-L127) |
| `TOTP Seed` | Legacy format only | Secret, stored protected. | [src/core/Totp.h L71](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Totp.h#L71) |
| `TOTP Settings` | Legacy format only | `step;digits` (or `step;S` for Steam). Takes priority over `otp` when present. | [src/core/Totp.h L72](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Totp.h#L72), [src/core/Entry.cpp L632-L646](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Entry.cpp#L632-L646) |
| `TimeOtp-Secret-Base32`, `TimeOtp-Algorithm`, `TimeOtp-Length`, `TimeOtp-Period` | Read only | KeePass 2.x native TOTP. Lowest priority. | [src/core/Totp.h L74-L78](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Totp.h#L74-L78) |

Important: when TOTP is set through KeePassXC's UI, it **removes** `otp`,
`TOTP Seed` and `TOTP Settings` and writes one fresh format
([Entry.cpp L612-L626](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Entry.cpp#L612-L626)).
Secluse Vault should only rewrite TOTP when the user edits it, and then write `otp`
(protected), matching KeePassXC's default.

### Additional URLs (browser integration)

| Name | Notes | Source |
|---|---|---|
| `KP2A_URL`, `KP2A_URL_1`, `KP2A_URL_2`, … | Any attribute whose name **starts with** `KP2A_URL` is an extra URL for browser matching. KeePassXC names new ones `KP2A_URL`, then `KP2A_URL_1`, `KP2A_URL_2`. Convention shared with Keepass2Android. | [src/core/EntryAttributes.cpp L43](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L43), [src/core/Entry.cpp L414-L428](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Entry.cpp#L414-L428), [src/gui/entry/EditEntryWidget.cpp L454-L460](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/gui/entry/EditEntryWidget.cpp#L454-L460) |
| `KPEX_PASSKEY_RELYING_PARTY` | Also used as a URL for matching. | [src/core/Entry.cpp L420](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Entry.cpp#L420) |

### Passkeys

Any attribute starting with `KPEX_PASSKEY` marks the entry as a passkey
([EntryAttributes.cpp L360-L363](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L360-L363)).
Deleting the passkey removes every `KPEX_PASSKEY*` attribute.

| Name | Protected when KeePassXC writes it | Source |
|---|---|---|
| `KPEX_PASSKEY_USERNAME` | No | [EntryAttributes.cpp L47](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L47) |
| `KPEX_PASSKEY_CREDENTIAL_ID` | Yes | [L48](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L48) |
| `KPEX_PASSKEY_PRIVATE_KEY_PEM` | Yes (PEM, `-----BEGIN PRIVATE KEY-----`) | [L49](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L49), [L52-L53](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L52-L53) |
| `KPEX_PASSKEY_RELYING_PARTY` | No | [L50](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L50) |
| `KPEX_PASSKEY_USER_HANDLE` | Yes | [L51](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L51) |
| `KPEX_PASSKEY_FLAG_BE`, `KPEX_PASSKEY_FLAG_BS` | No (`1` or `true`) | [L54-L55](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L54-L55) |
| `KPEX_PASSKEY_GENERATED_USER_ID` | Read only (StrongBox compatibility) | [L58](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L58), [src/browser/PasskeyUtils.cpp L390-L392](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/PasskeyUtils.cpp#L390-L392) |
| `KPXC_PASSKEY_USERNAME` | Read only (StrongBox compatibility) | [L59](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L59), [PasskeyUtils.cpp L402-L404](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/PasskeyUtils.cpp#L402-L404) |

When KeePassXC registers a passkey it also adds the tag `Passkey` (translated
into the UI language) ([src/browser/BrowserService.cpp L865-L872](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L865-L872)).

### Other entry attributes

| Name | Notes | Source |
|---|---|---|
| `_EXEC_CMD` | `1` or `0`: remembers the user's answer to "run this `cmd://` URL?". | [src/core/EntryAttributes.cpp L38-L42](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/EntryAttributes.cpp#L38-L42), [src/gui/DatabaseWidget.cpp L1007-L1034](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/gui/DatabaseWidget.cpp#L1007-L1034) |
| `FDO_SECRETS_CONTENT_TYPE` | Linux Secret Service integration: MIME type of the secret. | [src/fdosecrets/objects/Item.cpp L61](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/fdosecrets/objects/Item.cpp#L61) |

## 2. Entry attachments with reserved names

| Name | Notes | Source |
|---|---|---|
| `KeeAgent.settings` | SSH agent settings (KeeAgent-compatible XML). | [src/sshagent/KeeAgentSettings.cpp L341-L344](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/sshagent/KeeAgentSettings.cpp#L341-L344) |
| `FDO_SECRETS_DATA` | Secret Service: binary secret payload. | [src/fdosecrets/objects/Item.cpp L60](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/fdosecrets/objects/Item.cpp#L60) |

## 3. Entry custom data (hidden, KDBX 4)

| Key | Value | Source |
|---|---|---|
| `KeePassXC-Browser Settings` | JSON `{"Allow":[hosts],"Deny":[hosts],"Realm":""}`: hosts the user allowed or denied for this entry. | [src/browser/BrowserService.cpp L55](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L55), [src/browser/BrowserEntryConfig.h L31-L33](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserEntryConfig.h#L31-L33) |
| `BrowserHideEntry`, `BrowserSkipAutoSubmit`, `BrowserOnlyHttpAuth`, `BrowserNotHttpAuth` | `true` / `false`. Per-entry browser options (also on groups, see 4). | [src/browser/BrowserService.cpp L65-L68](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L65-L68), [src/gui/entry/EditEntryWidget.cpp L1395-L1407](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/gui/entry/EditEntryWidget.cpp#L1395-L1407) |
| `KnownBad` | Legacy "exclude from reports" flag. KeePassXC converts it to the KDBX 4.1 `<QualityCheck>` element on load and removes the key. | [src/core/CustomData.cpp L26](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L26), [src/format/KdbxXmlReader.cpp L782-L785](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/format/KdbxXmlReader.cpp#L782-L785) |
| `_LAST_MODIFIED` | Auto-generated timestamp, rewritten by KeePassXC on every load. Preserve, but don't compare. | [src/core/CustomData.cpp L23](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L23), [L185-L208](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L185-L208) |

## 4. Group custom data

Group options are tri-state: `true`, `false`, or key absent (= inherit from parent)
([src/core/Group.cpp L282-L295](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Group.cpp#L282-L295)).

| Key | Notes | Source |
|---|---|---|
| `BrowserHideEntry` | `true` hides the group's entries from browser integration. **Use this on the Templates group.** | [src/browser/BrowserService.cpp L66](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L66), [L1028](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L1028) |
| `BrowserSkipAutoSubmit`, `BrowserOnlyHttpAuth`, `BrowserNotHttpAuth`, `BrowserOmitWww` | Browser matching options. | [BrowserService.cpp L65-L69](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L65-L69) |
| `BrowserRestrictKey` | Limits the group to one browser connection key. | [BrowserService.cpp L70](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L70), [L1034](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L1034) |
| `KeeShare/Reference` | Base64 KeeShare sync settings for a shared group. | [src/keeshare/KeeShare.cpp L28](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/keeshare/KeeShare.cpp#L28) |

To hide templates from search, use the standard group element
`<EnableSearching>false</EnableSearching>`, not custom data.

## 5. Database (Meta) custom data

| Key | Notes | Source |
|---|---|---|
| `KPXC_BROWSER_<id>` | Public key of each associated KeePassXC-Browser connection. **This is how browser pairing is stored.** Secluse Vault's browser bridge (Phase 1c) should read and write this same format so pairings carry over. | [src/core/CustomData.cpp L25](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L25), [src/browser/BrowserService.cpp L606-L632](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L606-L632) |
| `_CREATED_<id>` | Date the browser connection `<id>` was created. | [CustomData.cpp L24](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L24), [BrowserService.cpp L620](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/browser/BrowserService.cpp#L620) |
| `KPXC_DECRYPTION_TIME_PREFERENCE` | Target unlock time (ms) chosen in database settings. | [src/gui/dbsettings/DatabaseSettingsWidgetEncryption.cpp L32](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/gui/dbsettings/DatabaseSettingsWidgetEncryption.cpp#L32) |
| `KPXC_SavedSearch` | JSON of saved searches. | [src/core/Metadata.cpp L36](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Metadata.cpp#L36) |
| `KPXC_autosaveDelayMin` | Autosave delay in minutes. | [Metadata.cpp L37](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Metadata.cpp#L37) |
| `KPXC_RANDOM_SLUG` | Random padding, auto-generated on save to vary file size. Preserve, but don't compare. | [CustomData.cpp L28](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L28), [src/core/Database.cpp L322](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Database.cpp#L322) |
| `KPXC_REMOTE_SYNC_SETTINGS` | Remote sync command settings. | [CustomData.cpp L29](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L29) |
| `FDO_SECRETS_EXPOSED_GROUP` | UUID of the group exposed to the Linux Secret Service. | [CustomData.cpp L27](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L27) |
| `_LAST_MODIFIED` | Auto-generated, as in section 3. | [CustomData.cpp L23](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/CustomData.cpp#L23) |

## 6. Tags

- Stored in the entry's standard `<Tags>` element. KeePassXC splits on `,`, `;` or
  tab ([src/core/Entry.cpp L42](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Entry.cpp#L42)),
  trims, removes duplicates and **sorts** tags on edit, and writes them joined with `,`
  ([Entry.cpp L195-L198](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Entry.cpp#L195-L198),
  [L717-L729](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/core/Entry.cpp#L717-L729)).
  Verified: `Login;Dummy` comes back as `Dummy,Login` after a KeePassXC import.
- So template-name tags must not rely on tag order, and tag names must not contain
  `,` `;` or tab.
- `Passkey` is added by KeePassXC to passkey entries (section 1).

## 7. Names KeePassXC's importers create (not reserved)

KeePassXC's 1Password, Bitwarden and Proton Pass importers flatten structured
items into prefixed attributes such as `card_*`, `identity_*`, `login_email`,
`wifi_security`, `ssh_public_key`, `ssh_private_key`
([src/format/BitwardenReader.cpp L147-L188](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/format/BitwardenReader.cpp#L147-L188),
[src/format/ProtonPassReader.cpp L81-L125](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/format/ProtonPassReader.cpp#L81-L125)).
They are ordinary attributes, but they are the input the migration tool (template
catalog) will map onto templates.

## 8. Standard KDBX elements to keep

Not custom names, but KeePassXC reads and writes them and kpasslib must keep them:
`EntryTemplatesGroup` in Meta
([src/format/KdbxXmlReader.cpp L284-L287](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/format/KdbxXmlReader.cpp#L284-L287)),
KDBX 4.1 `QualityCheck` and `PreviousParentGroup`
([L755](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/format/KdbxXmlReader.cpp#L755),
[L789](https://github.com/keepassxreboot/keepassxc/blob/2.8.0/src/format/KdbxXmlReader.cpp#L789)),
and group `EnableSearching` / `EnableAutoType`.
