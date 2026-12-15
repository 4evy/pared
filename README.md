<!-- rumdl-disable MD033 MD041 -->

<p align="center">
  <picture>
    <source type="image/svg+xml" srcset=".github/assets/readme-hero.svg">
    <img src=".github/assets/readme-hero.png" width="100%"
      alt="Pared — Manage Apple Intelligence. Turn features on or off individually and remove unused models from your Mac.">
  </picture>
</p>

<p align="center">
  <a id="install" name="install"></a>
  <a href="https://github.com/4evy/pared/releases/latest/download/pared-app-macos-arm64.zip">
    <img src=".github/assets/download-macos.svg" width="228" height="52"
      alt="Download Pared for macOS"></a>
  <a href="#terminal-wizard">
    <img src=".github/assets/install-terminal.svg" width="212" height="52"
      alt="Install via Terminal"></a>
  <br>
  Apple silicon · macOS 27+ · <a href="LICENSE">MIT license</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)"
      srcset="docs/site/public/images/app-features-dark.webp">
    <img src="docs/site/public/images/app-features.webp" width="880"
      alt="Features with Writing Tools set to Off and Siri set to On">
  </picture>
</p>

<p align="center">
  <a href="https://4evy.github.io/pared/">Website</a> ·
  <a href="https://4evy.github.io/pared/docs/">Manual</a> ·
  <a href="docs/cli.md">CLI guide</a> ·
  <a href="docs/how-it-works.md">How it works</a>
</p>

# Configure Apple Intelligence

Unzip Pared, move it to Applications, and open it. Your choices stay in a draft
until you save.

1. Open **Features**. New policies start with **all features off**. Choose
   **On** for features you want to keep or **App Default** to stop Pared
   from overriding a feature’s settings.
2. Click **Save** to apply local preferences and create a configuration
   profile. Saving leaves model files on your Mac.
3. Open **Setup**, click **Install Profile**, and finish in System Settings.
   Replace the profile after each change, including switches to **App Default**.

<details>
  <summary>View profile installation in Setup</summary>
  <picture>
    <source media="(prefers-color-scheme: dark)"
      srcset="docs/site/public/images/app-setup-dark.webp">
    <img src="docs/site/public/images/app-setup.webp" width="880"
      alt="Setup with saved choices, Install Profile, and Check Again">
  </picture>
</details>

## Remove or download models

In **Overview**, click **Review Removal**. Select the model sets you want to
remove, then confirm. **Removal affects all users on the Mac.** System
Integrity Protection stays enabled.

Pared keeps shared models until every known feature that uses them is **Off**.
For example, if you keep Siri on, turning off Writing Tools leaves their
shared models in place.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)"
      srcset="docs/site/public/images/app-overview-dark.webp">
    <img src="docs/site/public/images/app-overview.webp" width="880"
      alt="Overview with feature counts, profile status, and model controls">
  </picture>
</p>

To restore a feature, turn it on, save, and replace the profile. Request its
models under **Overview → Download Models by Feature** or enable the feature
in its Apple app.

## Terminal wizard

The installer opens the wizard without requiring Xcode or Homebrew.

```sh
curl -fsSL --proto '=https' --proto-redir '=https' \
  https://github.com/4evy/pared/releases/latest/download/install.sh | sh
```

Choose **Guided setup**. Press `/` to search, Space to select features, and
Esc to clear the search without losing your selections. Press Enter to review
your draft. The wizard asks you to confirm model removal separately.

<p align="center">
  <img src=".github/assets/wizard.gif" width="880"
    alt="Selecting features, reviewing a draft, and previewing cleanup">
</p>

[Install the CLI](docs/cli.md#install) to reopen the wizard with `pared wizard`.
Run `pared models check` to check model service access without changing models.
Settings, profiles, and local previews work without service access.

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
