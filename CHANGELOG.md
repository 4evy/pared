# Changelog

## Unreleased

## 2.4.0 — 2026-12-24

### Added

- `pared --version` prints the installed CLI version
  ([#10](https://redirect.github.com/4evy/pared/issues/10))

### Changed

- The setup guide clarifies that Lockdown Mode can stay on while you update
  Pared or edit settings. Turn it off only when installing or replacing the
  profile ([#5](https://redirect.github.com/4evy/pared/issues/5))

### Fixed

- Homebrew builds with Swift 6.4

## 2.3.0 — 2026-12-15

### Added

- `pared models check` checks model service access without downloading or
  removing models
- `pared disable all --keep siri --keep writingTools` turns on selected
  features and disables the rest in one step
- Review preferences that differ from saved choices in the app or with
  `pared status`. Reapply one feature in the app or with `pared apply siri`
- Keep or request models for Image Wand, Photos Memories, Shortcuts, Voice
  Control AI, and Audio Intelligence without changing app settings
- The app and `pared profile status` warn about legacy download redirects that
  can delay macOS updates
  ([#9](https://redirect.github.com/4evy/pared/issues/9))
- Switch between Siri AI (Beta) and Siri Classic on macOS 27 without toggling
  Siri or Apple Intelligence

### Changed

- The app overview brings feature settings, profile setup, model removal,
  and downloads together
- The wizard keeps selections while you search and lets you review changes
  one page at a time
- The online manual now supports search and light and dark modes
- CLI and app builds require Swift 6.4, matching the Nix toolchain

### Fixed

- Use the per-user model service on macOS 27.3 and later. Cleanup skips
  empty sets and handles each remaining set separately
- Warn before requesting downloads blocked by a RemoveMacAI profile
- Core AI Models downloads include the new macOS 27.3 dependency.
  `pared models download --dry-run` validates local mappings
- Core AI Models and Image Playground downloads validate on macOS 27.2.1.
  Pared ignores empty aliases and uses Apple’s Diffusion mapping for Image
  Playground
- New profiles omit redirects that can block Software Update. Replace older
  profiles before updating macOS
  ([#8](https://redirect.github.com/4evy/pared/issues/8))
- Simplified CLI argument assembly to fix Swift 6.2.4 type-checker timeouts
  in Nix builds
- Nix builds with Swift 6.4 and the macOS 27 SDK use the State property
  wrapper without Apple’s SwiftUI macro plugin

## 2.2.0 — 2026-10-09

### Added

- App menus for selected and bulk feature changes, review, and downloads.
  Command-F focuses feature search
- `pared models cleanup --review` lists supported and skipped sets as JSON.
  Repeat `--asset-set` to remove specific eligible sets

### Changed

- Smaller windows use compact navigation, adaptive action rows, and
  horizontally scrolling model snapshots
- Menus, toolbars, and panes share actions and components. Downloads share
  rows, and reviews use one sheet
- Native settings rows show typed values, inverted settings, profile
  enforcement hints, and raw details
- Private asset calls check connections and validate native and XPC forwarding
  signatures before dispatch
- Inventory matches typed diagnostics against published catalog metadata and
  distinguishes JSON booleans from numbers
- The app and wizard explain why cleanup skips sets with unverified mappings

### Fixed

- Disclosure rows, download buttons, and feature context menus respond across
  their full visible area
- Save stays available for unsaved changes, including in Updates. Confirmation
  prompts you to install the new profile
- VoiceOver reads feature summaries, notices, and the current operation.
  Download setup respects Reduce Motion
- Private asset calls use Intel’s native BOOL convention and reject unsupported
  status getter signatures
- Inventory rejects malformed diagnostics instead of dropping assets. JSON
  includes diagnostic errors and completeness
- Catalog queries omit the fixed certificate issuance date and validate
  Apple’s DER signature format, envelope encoding, and audience
- Holder inspection checks private process layouts, executable path length,
  and the path terminator before decoding
- Empty-folder checks revalidate directory identity and metadata. Protected
  inventory accounts for purged XML catalogs

## 2.1.0 — 2026-10-08

### Added

- `pared models inventory` reports daemon paths, parsed metadata, and matching
  records from Apple’s published catalogs
- `pared models holders` lists processes with selected model files open
- After failed cleanup, the app and wizard offer administrator inspection,
  normal quit, or reviewed force quit with one retry

### Changed

- Cleanup distinguishes remaining folders (exit 1) from unverified removal
  (exit 3). It reports folder access guidance and daemon evidence separately
- The Swift asset bridge retains runtime signature and value checks
- Build, release, inspection, and demo tools have separate directories

### Fixed

- Inventory verifies empty protected folders and accepts daemon paths when
  filesystem metadata accounts for every entry
- Status skips the snapshot query when no payloads remain, avoiding a missing
  atomic-instance lock file error
- Cleanup succeeds when all selected folders are gone, even if macOS retained
  a lock error after forced removal
- App diagnostics preserve CLI error descriptions

## 2.0.0 — 2026-10-06

### Added

- Native macOS app for features, models, and profile setup. Open it from
  Finder or run `pared gui`
- `pared wizard` for feature selection, profile setup, cleanup review, and CLI
  installation
- Installer for verified prebuilt CLI releases and offline archives
- Offline changelog and release link in the app
- Sparkle updates with signed feeds and archives, daily checks, optional
  installation on quit, and **Check for Updates…**
- Siri MDM declaration and a profile restriction for external AI sign-in
- Landing page and expanded CLI and implementation guides

### Changed

- Requires macOS 27 and, for source builds, Swift 6.2.4+
- Separate CLI and Finder app packages. Only the Finder app includes Sparkle
- App versions use the release tag or, for local builds, `VERSION`
- Swift Argument Parser handles help, validation, and shell completions

### Fixed

- The app wizard installs the standalone CLI without a Sparkle dependency
- Cleanup checks model folders and reports remaining or unreadable folders
- Inventory treats absent asset directories as empty and rejects symlinks
- Profile status preserves daemon errors and rejects malformed metadata

## 1.0.0 — 2026-09-22

### Added

- CLI to enable, disable, and reset Apple Intelligence features
- Profile and MDM declaration generation, installation guidance, and status
- Model status, cleanup previews, removal, and downloads
- nix-darwin and Home Manager modules, Homebrew formula, and web manual
