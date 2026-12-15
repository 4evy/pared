<!-- rumdl-disable MD033 MD041 -->

<p align="center">
  <img src=".github/assets/readme-hero.png" width="100%"
    alt="Pared: Choose Apple Intelligence features and remove unused models on macOS.">
</p>

<a id="install" name="install"></a>

<p align="center">
  <a href="https://github.com/4evy/pared/releases/latest/download/pared-app-macos-arm64.zip">
    <img src=".github/assets/download-macos.svg" width="264" height="64"
      alt="Download Pared for macOS">
  </a>
  <br>
  Unzip Pared and move it to Applications.
</p>

**Terminal wizard** (no Xcode or Homebrew required):

```sh
curl -fsSL --proto '=https' --proto-redir '=https' \
  https://github.com/4evy/pared/releases/latest/download/install.sh | sh
```

Requires Apple silicon and macOS 27+. System Integrity Protection stays enabled.

Run `pared models check` to check model service access without changing models.
Settings, profiles, and local previews work without service access.

<p align="center">
  <a href="https://4evy.github.io/pared/">Website</a> ·
  <a href="https://4evy.github.io/pared/docs/">Manual</a> ·
  <a href="docs/cli.md#install">CLI installation</a> ·
  <a href="docs/how-it-works.md">How it works</a>
</p>

# Configure Apple Intelligence

Open Pared or run `pared wizard`. Changes stay in a draft until you save.

<p align="center">
  <img src="docs/site/public/images/app-overview.webp" width="880"
    alt="Overview: feature settings, model removal, and downloads">
</p>

## Choose features

New policies start with **all features off**. Set each feature to **On**,
**Off**, or **App Default**. Pared keeps shared models if any known feature
that uses them is on or unmanaged.

<p align="center">
  <img src="docs/site/public/images/app-features.webp" width="880"
    alt="Draft policy with Writing Tools off">
</p>

## Apply settings and remove models

1. Save the policy.
2. Install the profile in System Settings. Replace it after each change.
3. Review eligible models and confirm removal separately.

<p align="center">
  <img src="docs/site/public/images/app-setup.webp" width="880"
    alt="Setup: profile status and installation steps">
</p>

To restore a feature, turn it on, save, and replace the profile. Request its
models in Pared or enable the feature in its Apple app.

## Terminal wizard

<p align="center">
  <img src=".github/assets/wizard.gif" width="880"
    alt="Selecting features, reviewing a draft, and previewing cleanup">
</p>

See the [CLI guide](docs/cli.md) for commands and troubleshooting.

## Configure with Nix

The
[nix-darwin and Home Manager modules](https://4evy.github.io/pared/docs/#quick-start)
remove eligible models on activation, even before you install the profile. Set
`programs.pared.cleanupOnActivation = false;` to opt out. Install the generated
profile in System Settings. See the
[Nix options](https://4evy.github.io/pared/docs/#sec-options).

## Build from source

Requires Xcode 27+ and Swift 6.4.

```sh
tools/app/app.sh
open .build/Pared.app
```
