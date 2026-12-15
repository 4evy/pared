{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.programs.pared = {
    enable = lib.options.mkEnableOption "Pared’s Apple Intelligence controls";
    cleanupOnActivation = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Remove models on activation if all known consumers are off.
        Skip unchanged policies after success. Retry failures on the next
        activation. macOS can download models again.
        Cleanup record: /var/db/pared/cleaned-policy.json (nix-darwin) or
        $XDG_STATE_HOME/pared/cleaned-policy.json (Home Manager).
      '';
    };
    package = lib.options.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../package.nix { };
      defaultText = lib.options.literalExpression "pkgs.callPackage <pared/nix/package.nix> { }";
      description = "Pared CLI package.";
    };
    defaultState = lib.options.mkOption {
      type = lib.types.nullOr lib.types.bool;
      default = false;
      description = ''
        Default for unlisted features: true enables, false disables,
        and null leaves them unmanaged.
      '';
    };
    features = lib.options.mkOption {
      default = { };
      description = ''
        Override defaultState per feature: true for on, false for off,
        null for unmanaged. Unmanaged features keep existing preferences.
        After rebuilding, install the replacement profile manually.
      '';
      type = lib.types.submodule {
        options = lib.attrsets.mapAttrs (
          _: feature:
          lib.options.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = config.programs.pared.defaultState;
            defaultText = lib.options.literalExpression "config.programs.pared.defaultState";
            description = feature.description;
          }
        ) (lib.trivial.importJSON ../../Sources/Pared/Resources/catalog.json).features;
      };
    };
  };
}
