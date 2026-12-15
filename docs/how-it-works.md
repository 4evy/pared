# How Pared manages settings and models

Saving a policy applies local preferences and generates a profile. Installing
that profile applies supported managed controls. Cleanup runs separately.

The app, wizard, CLI, and Nix modules share a
[feature catalog](../Sources/Pared/Resources/catalog.json). It maps features to
settings and model sets (Apple’s *asset sets*).

## Select model groups

Cleanup requires every known consumer of an asset set to be off. For example,
Siri keeps its shared foundation models unless you disable it. Apple may use
dependencies outside Pared’s catalog.

## Profile compatibility

Apple
[deprecated the Intelligence and Siri restrictions](https://github.com/apple/device-management/blob/release/mdm/profiles/com.apple.applicationaccess.yaml)
in macOS 26.4. macOS can install a profile without enforcing those keys. Forced
preferences work independently.

Pared exports replacement Intelligence, External Intelligence, and Siri
declarations for
[supervised MDM enrollment](https://developer.apple.com/documentation/devicemanagement/intelligencesettings).
System Settings can’t install them.

## Replace older profiles before updating macOS

Older profiles redirected downloads to loopback with
`DownloadServerBaseURLOverride-<assetType>` in `com.apple.MobileAsset`.
The redirects also affect Software Update when it stages the same asset types.
Updating Pared or rebuilding with Nix doesn’t replace an installed profile.

1. Run `pared profile status`. If `hasLegacyDownloadPayload` is `true`, run
   `pared profile open` with your saved policy.
2. Install the replacement in System Settings → General → Device Management.
3. Run `pared profile status` again to verify the redirects are gone.

If Software Update has stalled, remove the old profile and retry the update.

Current profiles restrict feature use, not downloads. The private MobileAsset
scheduler allowlist affects unrelated assets and misses some download paths.
If models return, preview cleanup with `pared models cleanup --dry-run`.

## Connect to Apple’s asset service

Apple’s daemon removes protected assets with SIP enabled. Pared loads
`UnifiedAssetFramework` with `dlopen`. On macOS 27.3 and later it connects to
the per-user asset service. Earlier versions use the subscription service.
The Swift bridge uses
`UAFXPCProxyServiceInterface.defaultInterface` to preserve the XPC signature
and allowed classes for `operationWithConfig:completion:`. It rejects unknown
signatures and metadata rather than reporting empty results.

Before cleanup or download, Pared requests a reset of a nonexistent set. The
expected missing-configuration reply confirms access without touching real
models. If the check fails, Pared stops before changing subscriptions.

## Remove downloaded models

Pared checks each set’s `autoAssetType` in `UAFConfigurationManager` against
its catalog. A mismatch stops removal. Pared then cancels matching `org.pared`
subscriptions. It skips resets for sets with verified empty folders and sends
one reset per remaining set:

```json
{
  "Operation": "ResetAssetSets",
  "AssetSets": ["com.apple.modelcatalog"]
}
```

Pared always specifies `AssetSets`. Omitting it resets **every set**. A reset
affects all users but leaves other apps’ and Apple’s subscriptions intact.
A rejection for one set doesn’t prevent removal of the others. A timeout or
disconnect stops the operation without retrying.

A successful reply doesn’t prove removal. Cleanup checks the selected folders
and returns a nonzero exit code if any remain or can’t be inspected. It doesn’t
measure recovered APFS space. After a timeout or disconnect, check
`pared models status` before retrying.

## Download models again

Enable the feature and replace the profile first. Local preferences can’t lift
installed restrictions or legacy redirects.

Pared resolves usage aliases, validates usage names against Apple’s
configuration, and creates `UAFAssetSetSubscription` objects with
`initWithName:assetSets:usageAliases:`. A reset can leave subscriptions behind,
and Apple skips identical subscriptions. Pared sends `Unsubscribe` before
`Subscribe`, so a failed refresh can leave partial changes.

Apple downloads models in the background. Acceptance doesn’t mean completion.
`pared models status` reports a snapshot and local directories.

## Compatibility limits

Runtime checks detect unsupported private APIs, not every change in service
behavior. See the [CLI guide](cli.md) for diagnostics.
