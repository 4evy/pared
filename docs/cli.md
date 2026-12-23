# Pared CLI

Requires Apple silicon and macOS 27+. Run `pared wizard` for interactive setup,
`pared --help` for commands, or `pared --version` to print the CLI version.

## Install

### Guided installer

```sh
curl --fail --location --proto '=https' --proto-redir '=https' \
  --output "$HOME/Downloads/pared-install.sh" \
  https://github.com/4evy/pared/releases/latest/download/install.sh &&
sh "$HOME/Downloads/pared-install.sh"
```

The installer verifies the CLI’s SHA-256 checksum and opens the wizard. No
Xcode or Homebrew required.

Choose **Install the Pared command** to keep the CLI in `~/.local` or another
prefix. Start a new shell after changing `PATH`. Updates preserve your policy
and won’t overwrite unrelated installations.

For offline setup, put `install.sh`, `pared-macos-arm64.tar.gz`, and
`pared-macos-arm64.tar.gz.sha256` from one release in the same directory:

```sh
sh install.sh --archive ./pared-macos-arm64.tar.gz
```

Put `--archive` first. The installer passes remaining arguments to the wizard.
Use `--prefix /full/path` to suggest a prefix or `--policy FILE` to select a
policy. See `sh install.sh --help`.

### Homebrew

Requires Xcode 27+.

```sh
brew tap 4evy/pared https://github.com/4evy/pared.git
brew install 4evy/pared/pared
```

### Nix

With flakes enabled:

```sh
nix run github:4evy/pared -- status
nix profile install github:4evy/pared
```

In a checkout, `nix build` produces `./result/bin/pared`.

## Guided setup

Run `pared wizard` in a terminal of at least 40 columns and 16 rows. Choose
**Guided setup**. Skipping a step doesn’t undo earlier actions.

| Key       | Action                                          |
| --------- | ----------------------------------------------- |
| ↑ / ↓     | Move                                            |
| Space     | Toggle a feature                                |
| `/` / Esc | Search / clear search without losing selections |
| Enter     | Choose an action or review the draft            |

New policies start with **all features off**. Choose **Change more features**
to keep editing or **Discard changes and return** to cancel. After saving,
install the profile in System Settings. Model removal has a separate preview
and confirmation. Confirmations default to **No**.

## Inspect your settings

```sh
pared features
pared status
```

`features` lists feature IDs. `status` compares preferences with the selected
policy, not enforcement. Each preference’s `matchesPolicy` is `true` or
`false`, or `null` for an unmanaged feature or an unobserved value.
The default policy is
`~/Library/Application Support/pared/policy.json`. Use `--policy FILE` to
select or create another policy.

After an update, use **Review Differences** in the app or run `pared status`.
To reapply one feature’s local preferences, choose **Reapply Saved Choice** or
run `pared apply siri` with the feature ID. Omit the ID to apply all managed
preferences. A forced mismatch requires changing the controlling profile.

## Choose features and install the profile

On a new policy, this enables only Writing Tools:

```sh
pared enable writingTools
pared profile open
```

`enable`, `disable`, and `reset` save the policy and apply supported local
preferences. They don’t download or remove models.

To apply changes to profile controls, install the updated profile in System
Settings. You can make several changes before installing it once. Existing
restrictions apply until you replace or remove the profile. Some
[controls require MDM](how-it-works.md#profile-compatibility).
[Replace older profiles before updating macOS](how-it-works.md#replace-older-profiles-before-updating-macos).

### Lockdown Mode

[Lockdown Mode](https://support.apple.com/en-us/105120) blocks manual profile
installation. You can leave it on while editing settings or updating Pared.
Neither action replaces the installed profile. If a Pared update changes the
profile, you only need to replace it to apply those changes.

If you choose to install or replace the profile, turn off Lockdown Mode, run
`pared profile open`, install the profile in System Settings, then turn
Lockdown Mode back on.

## Remove downloaded models

Install the matching profile first. Cleanup keeps shared models unless every
known feature that uses them is off.

```sh
pared models check
pared models cleanup --dry-run
pared models cleanup --review
```

- `check` probes service access without touching real models. It doesn’t
  confirm that a particular removal or download will succeed.
- `--dry-run` lists eligible sets without validating Apple’s mappings.
- `--review` checks mappings and reports supported `targets` and `skipped`
  sets with reasons. Don’t combine it with `--dry-run`.

**Cleanup runs without confirmation and affects all users.** To remove only
reviewed sets, repeat `--asset-set` with distinct IDs from `targets`:

```sh
pared models cleanup --asset-set com.apple.modelcatalog
```

Pared rechecks eligibility and mappings. The app and wizard keep skipped and
unselected sets. To request cleanup of all eligible sets:

```sh
pared models cleanup
```

### Interpret cleanup results

| Exit | Result                                                                           |
| ---- | -------------------------------------------------------------------------------- |
| 0    | All selected folders are gone, even if macOS reported an earlier lock.           |
| 1    | Cleanup failed or selected folders remain.                                       |
| 3    | Apple accepted removal, but Pared couldn’t verify the folders.                   |
| 69   | Service check failed before cleanup or download changed subscriptions or models. |

Cleanup skips resets for verified empty sets. A rejection for one set doesn’t
stop the others. A timeout or disconnect stops cleanup (exit 2). Run
`pared models status` before retrying. Removal may have succeeded.
Pared checks folders, not reclaimed APFS space. System Settings may
update its totals later. macOS can download models again.

### Check folder access

Pared warns before removal if it can’t inspect folders. Denied access doesn’t
mean a model is in use.

1. Check System Settings → Privacy & Security → Full Disk Access for your
   terminal or Pared. For rebuilt ad hoc binaries, remove and re-add the app.
2. Relaunch the app and run `pared models status`. This won’t repeat cleanup.

Some folders require Apple entitlements that neither sudo nor Full Disk Access
provides. If verification fails, Pared checks recent MobileAsset daemon logs.
It reports completion only if each selected type has a successful completion
and a matching request with no payload descriptors or locked payloads.
Missing, unreadable, or unrecognized records are inconclusive. Logs don’t
verify folders or free space, so exit 3 still applies. Pared never repeats
removal to collect logs.

### Inspect open files

```sh
pared models holders
```

Pass feature IDs to limit the JSON snapshot. Use sudo to include processes
from other accounts. An open file doesn’t prove a process blocked cleanup.
An empty snapshot doesn’t rule out locks.

If models are in use, close affected apps, log out, or restart. Run
`pared models status` before retrying.

After failed cleanup, the app and wizard offer administrator inspection for
other accounts. Foreground apps can quit normally, prompt to save, or refuse.
Normal quit rechecks status without retrying cleanup.

**Save your work before choosing Force Quit and Retry.** This terminates the
reviewed processes and can interrupt requests. Other accounts’ processes
require administrator approval.

Pared rechecks the policy, executable, process version, and selected open files
before sending SIGKILL. The kernel checks the process version again to prevent
PID reuse from targeting another process. Pared retries the reviewed sets once,
checks folders, and lists remaining or restarted processes without killing them
again.

## Inspect model inventory

```sh
pared models inventory
pared models inventory --asset-type com.apple.MobileAsset.UAF.FM.Overrides
```

This read-only command reports daemon paths and parsed metadata in
`reportedAssets`. It omits archive decryption keys and raw `Info.plist` and XML
bytes. It doesn’t change subscriptions, download models, or retain asset locks.

| Field                          | Meaning                                                                                |
| ------------------------------ | -------------------------------------------------------------------------------------- |
| `directoryListingComplete`     | Filesystem metadata accounts for all entries or confirms an empty or absent directory. |
| `metadataFileContentsComplete` | Always false. The daemon omits fields such as download and retention policies.         |
| `catalogMetadataMatched`       | Every reported asset has an unambiguous match in Apple’s published catalog.            |

Incomplete directory coverage returns exit 1 with `inventoryError`. An empty
daemon reply alone doesn’t prove an empty directory.

### Protected directories

If listing fails, Pared checks entry counts. It accepts an empty type directory
or one containing only an empty `purpose_auto` directory. For nonempty storage,
Pared checks daemon-reported paths against filesystem metadata. Asset folders
and the observed XML catalog or its `.purged` copy must account for every entry
in the known layout.

Missing candidates, extra entries, symlinks, unknown layouts, or changes to
directory identity, counts, modification time, or change time leave coverage
unverified. This check doesn’t grant file access.

`models status` includes `directoryEntries` when the broker listing succeeds.
A verified empty inventory skips the atomic-instance query, which needs a lock
file that may no longer exist.

### Published catalog

For reported assets, Pared queries Apple’s configured HTTPS catalog endpoint
and audience. Requests include device and hardware models, OS version, and
build, but no serial number or unique device ID. Each request has a 35-second
timeout and a 32 MiB response limit. Pared doesn’t cache responses on disk.

`catalogMetadata` requires matching asset type, specifier, version, archive ID,
and shared broker fields. All compatible records must agree. Pared lists
uncompared local annotations in `catalogUncomparedBrokerFields`.
`catalogSource`, `catalogAssetSetID`, and `catalogPostingDate` describe the
published catalog, not the local cache or file contents.

Missing assets, conflicting or ambiguous metadata, and unavailable catalogs
return exit 1. A verified empty inventory skips the request and reports zero
matches.

## Keep Siri

To disable everything except Siri and voice activation:

```sh
pared disable all --keep siri --keep siriVoiceTrigger
pared profile open
```

Each `--keep` turns one feature **on**, even if it was previously off or
unmanaged. Use it only with `disable all`. Add `--dry-run` to preview the
policy. Install the profile and check System Settings → Siri. Omit
`--keep siriVoiceTrigger` for keyboard activation only.

Enabled or unmanaged Siri retains shared foundation models. Removing them can
break basic Siri. Other features use Siri services, so running processes don’t
prove Siri is on.

### Choose your Siri version

| Command                | Effect on your account                                         |
| ---------------------- | -------------------------------------------------------------- |
| `pared disable siriAI` | Select Siri Classic.                                           |
| `pared enable siriAI`  | Allow Siri AI where available. Apple’s beta setup is separate. |
| `pared reset siriAI`   | Remove the local override.                                     |

These commands don’t toggle Siri or Apple Intelligence. Siri Classic lacks
Siri AI’s screen reading and summaries. For Writing Tools summaries, keep
Apple Intelligence on and retain **Core AI Models**.

## Let an app use its defaults

```sh
pared reset inlinePredictions
pared profile open
```

Install the replacement profile. `reset` removes local overrides without
restoring previous values. Apple’s defaults apply unless another policy
supersedes them.

## Download models again

```sh
pared enable genmoji
pared profile open
# Install the replacement profile in System Settings before continuing
pared models download genmoji --dry-run
pared models download genmoji
pared models status genmoji
```

`--dry-run` validates the subscription and model sets against this Mac’s
configuration. It doesn’t send a request or check installed restrictions.
Extra download dependencies aren’t cleanup targets.

Apple downloads models in the background. Success means acceptance, not
completion. `models status` reports a snapshot and local folders. If Pared
lacks a download mapping or service access, enable the feature in its Apple app.

`imageWand`, `photosMemories`, `shortcutsIntelligence`, `voiceControlAI`, and
`audioIntelligence` retain shared models and support downloads without changing
app or accessibility settings.

## Open the macOS app

Run `pared gui`. Select another policy with **File → Open Settings File** or
`pared gui --policy FILE`. See
[Build from source](../README.md#build-from-source).

## Use a Nix-managed policy

The CLI uses its own policy unless you pass `--policy`:

```sh
pared models cleanup --policy /etc/pared/policy.json --dry-run
```

| Module       | Policy directory                                     | Cleanup record directory |
| ------------ | ---------------------------------------------------- | ------------------------ |
| nix-darwin   | `/etc/pared`                                         | `/var/db/pared`          |
| Home Manager | `$XDG_CONFIG_HOME/pared` (usually `~/.config/pared`) | `$XDG_STATE_HOME/pared`  |

The app and CLI treat `/nix/store` policies as read-only. Edit your [Nix
configuration](https://4evy.github.io/pared/docs/#quick-start), rebuild, and
install `disable-apple-intelligence.mobileconfig` from the policy directory in
System Settings. The adjacent `declarations.json` requires supervised MDM.

Both modules remove eligible models on activation, without installing the
profile. Cleanup runs again after a policy change or failure. Home Manager
respects activation dry runs. To opt out, set
`programs.pared.cleanupOnActivation = false;`.
