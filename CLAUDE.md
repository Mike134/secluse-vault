# Secluse Vault — Project Instructions

Sections are marked **Decided**, **Proposed** (recommended, not yet confirmed) or **Open**.

## What it is (Decided)
- **Secluse Vault**: an open-source, KeePass-compatible password manager for **Windows and Android**.
- Tagline: *A KeePass-compatible password manager. Works with KeePassXC-Browser.*
- Part of the Secluse family. It gets a product page on **secluse.app**.
- License: **GPL-3.0-or-later**. Use the SPDX identifier `GPL-3.0-or-later` in source headers.

## Goal (Decided)
A complete UI rewrite over standard .kdbx files, with **structured, typed and sortable fields**. In existing KeePass clients, every field beyond Title, Username, Password, URL and Notes appears as a flat, unsortable list of attributes. Vaults imported from other password managers end up with all their structured fields flattened into that list, often with duplicates.

## Stack (Decided)
- **Flutter / Dart**
- **kpasslib** (pub.dev, MIT) to read, modify and write KDBX 3 and 4. It handles AES, ChaCha20, Salsa20 and Argon2 and supports merging without conflicts. Use the latest version.
- No KeePassXC code. If any GPL code from KeePassXC is ever borrowed, the GPL-3.0-or-later license keeps the project compatible.

## Requirements (Decided)
- **Browser autofill is mandatory.**
- The app does not depend on KeePassXC being installed.

## Phases
- **Phase 1:** replace the KeePassXC UI.
- **Phase 2:** hooks between Secluse and Secluse Vault.

Proposed breakdown:
- **1a:** Vault UI, read-only: templates, a form view per entry, and a sortable grid view across entries.
- **1b:** Safe writing (rules below).
- **1c:** Windows browser autofill bridge. **Do a proof of concept first.** This decides whether the project is feasible.
- **1d:** Android autofill service.
- **2:** Secluse hooks: Secluse stores **only entry UUIDs**, plus a URI scheme (e.g. `secluse-vault://entry/<uuid>`) to open an entry. Secrets never go into Secluse's data.

## Browser autofill design (Proposed)
**Windows:** reuse the open-source **KeePassXC-Browser extension**, unmodified, and implement the server side of its protocol. KeePassNatMsg does the same for KeePass 2.
- Native messaging host manifest, registered for Edge, Chrome and Firefox
- A small custom proxy executable (stdin/stdout to a named pipe)
- A named-pipe server in the app (FFI through the `win32` package)
- NaCl box crypto (`pinenacl` or `sodium`)
- Messages: change-public-keys, associate, test-associate, get-logins, set-login, generate-password, get-totp. Passkeys come later.
- URL matching logic
- Protocol spec: keepassxc-browser repo, `keepassxc-protocol.md`. The spec says it is still under development, so an extension update could change it.
- KeePassXC and Secluse Vault can't both run browser integration at the same time.
- Alternative kept open: write our own extension later.

**Android:** a native Kotlin `AutofillService` connected through a platform channel. Chrome 135+ supports third-party autofill natively through the "Autofill using another service" setting.

## Structured fields (Open: choose the scheme before writing UI code)
The KDBX format has no field order, types or sections. Options:
1. **KPEntryTemplates convention:** template entries in a "Templates" group and `_etm_` attributes on each entry. Possibly understood by Keepass2Android and KeePassDX. Verify this with a test entry.
2. **Our own scheme** in KDBX 4 per-entry CustomData (hidden metadata).
- Store dates in ISO format (YYYY-MM-DD).
- Map common categories (Login, Credit Card, Identity, Wi-Fi…) to templates.
- Provide a migration tool that maps imported entries to templates and removes duplicate fields. It only ever runs against a copy of the vault.

## Safety rules (Decided)
- Develop **only against dummy vaults**. Never let a real vault, key file or secret into the repo, logs or AI tool context.
- `.gitignore` excludes `*.kdbx`, `*.key`, `*.keyx`, except `test/fixtures/*.kdbx` (dummy data only).
- **Atomic save:** write a temp file, then rename it over the original.
- **Detect outside changes:** if the file changed on disk, reload and merge with kpasslib before saving.
- **Back up before every save:** a dated local copy outside any synced folder.
- **Round-trip test:** after saving, the file must still open cleanly in KeePassXC and Keepass2Android with nothing lost.
- Secrets stay in memory only. Clear the clipboard automatically after copying.

## Other Phase 1 features (Proposed)
Unlock with master password and optional key file. Quick unlock with Windows Hello or fingerprint (`local_auth` plus secure storage). Group tree with icons. Search. Password generator. TOTP (`otp` package). Attachments.

## Build notes
- Cloud environments run on Linux and can't build or test a Windows desktop app, named pipes, registry entries, Windows Hello or browser integration. Do that work in a local Windows environment. Cross-platform Dart work (vault engine, kpasslib wrapper, merge logic, templates) can run anywhere.
