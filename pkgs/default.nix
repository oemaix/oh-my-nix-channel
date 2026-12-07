# Register every package here. Each one lives in pkgs/<name>/default.nix
# and is written as a nixpkgs `callPackage` file so it can be copied upstream later.
{ pkgs }:
let
  # Upstream renamed Vireo to Hylki. Keep the old attribute so existing configs still evaluate.
  hylki = pkgs.callPackage ./vireo { };
in
{
  chatbox = pkgs.callPackage ./chatbox { };
  deepl-linux-electron = pkgs.callPackage ./deepl-linux-electron { };
  kodi-gbm-amlogic = pkgs.callPackage ./kodi-gbm { variant = "amlogic"; };
  kodi-gbm-request = pkgs.callPackage ./kodi-gbm { variant = "request"; };
  kodi-gbm-vaapi = pkgs.callPackage ./kodi-gbm { variant = "vaapi"; };
  digital-paper-companion = pkgs.callPackage ./digital-paper-companion { };
  dl-desktop = pkgs.callPackage ./dl-desktop { };
  lv-desktop = pkgs.callPackage ./lv-desktop { };
  inherit hylki;
  msty-studio = pkgs.callPackage ./msty-studio { };
  notion-electron = pkgs.callPackage ./notion-electron { };
  vireo = hylki;
  zen-browser-app = pkgs.callPackage ./zen-browser-app { };
}
