# oh-my-nix-channel

Extra [Nix](https://nixos.org) packages that are missing from nixpkgs, provided as a
standalone overlay. Works with and without flakes.

## Packages

| Attribute | Description | Platforms | License |
|---|---|---|---|
| `chatbox` | AI client and smart assistant | x86_64-linux | unfree |
| `deepl-linux-electron` | Unofficial DeepL translator desktop client | x86_64-linux | MIT |
| `kodi-gbm-vaapi` | Kodi 22 GBM/GLES with VAAPI | x86_64-linux | GPL-2.0-or-later / GPL-3.0-or-later |
| `kodi-gbm-request` | Kodi 22 GBM/GLES with V4L2 request decode | aarch64-linux, armv7l-linux | GPL-2.0-or-later / GPL-3.0-or-later |
| `kodi-gbm-amlogic` | Kodi 22 GBM/GLES with the Amlogic FFmpeg fork | aarch64-linux | GPL-2.0-or-later / GPL-3.0-or-later |
| `digital-paper-companion` | Companion for Sony Digital Paper and Fujitsu Quaderno | x86_64-linux | Apache-2.0 / MIT |
| `dl-desktop` | Unofficial Duolingo desktop client | x86_64-linux, aarch64-linux | GPL-3.0-or-later |
| `lv-desktop` | Unofficial Lingvist desktop client | x86_64-linux, aarch64-linux | GPL-3.0-only |
| `msty-studio` | Desktop app for local and online AI models | x86_64-linux | unfree |
| `notion-electron` | Unofficial Notion desktop client | x86_64-linux, aarch64-linux | MIT |
| `hylki` | GNOME-native email client (IMAP/SMTP, OAuth). `vireo` is the same package | linux | AGPL-3.0-or-later |
| `zen-browser-app` | Firefox-based browser focused on privacy | x86_64-linux, aarch64-linux | MPL-2.0 |

Most packages repackage official binary releases (AppImages). `hylki`,
`dl-desktop`, and the `kodi-gbm-*` players are built from source. `dl-desktop` runs on the nixpkgs Electron 43
binary (upstream still declares Electron 42, which nixpkgs marks EOL). `chatbox` is the upstream AppImage 1.20.3 and still bundles Electron 26.
Electron names the window `xyz.chatboxapp.app`, so the menu entry uses that desktop file and icon.
The file `chatbox.desktop` is still installed for callers and hidden from the menu.
Both entries omit upstream's `--no-sandbox`, so the Chromium sandbox stays on.
The attribute is named `chatbox` so the overlay replaces the nixpkgs throw.
Upstream renamed Hylki from Vireo; the `vireo` attribute
still points at the same package. `zen-browser-app` carries the `-app` suffix so the overlay will
not shadow a future `zen-browser` attribute in nixpkgs.

### Kodi GBM

Kodi 22 has no final release yet. The players are `22.0rc2-Piers` (the newest
release candidate) linked to FFmpeg 9.0.2. `kodi-gbm-request` applies the
LibreELEC V4L2 patches from `91d852da9f4331ff0c47e182dc6b44f7477c2f0a`, the last
LibreELEC commit whose FFmpeg package is still 9.0.2. `kodi-gbm-amlogic` uses
chewitt's `armsoc-9.0.2` tree at `ad8c2e36ee2d5a30442f6e4ca0e82df2622f8958` and
does not apply those patches. `kodi-gbm-vaapi` is stock FFmpeg with VAAPI.
Each install records the pins in `$out/share/doc/kodi-gbm/pins.txt`.

The players link nixpkgs Python 3.14. Windowing is GBM and OpenGL ES. The launcher is `kodi-gbm` (also `kodi`).
It clears `DISPLAY` and `WAYLAND_DISPLAY` and execs `lib/kodi/kodi-gbm`, so arguments keep their spaces.
The profile is `KODI_DATA`, or `$HOME/.kodi`, or `/root/.kodi` when `HOME` is unset. The launcher exports
that path as `KODI_DATA`. The install prefix is not written.

```bash
kodi-gbm --connector hdmi --mode 1920x1080@60
kodi-gbm --connector vga
KODI_GBM_CONNECTOR=hdmi1 KODI_GBM_MODE=1280x720@50 kodi-gbm
```

A flag overrides the matching environment variable. `--connector` accepts
`hdmi`, `hdmi0`, `hdmi1`, `vga`, `dp`, or a DRM name such as `HDMI-A-1`.
A DRM name does not start with a hyphen. An empty value is an error, and a
lone `--` ends these options.
`--mode` is `WIDTHxHEIGHT@RATE` with an integer hertz. Omitting the mode
while setting a connector follows the sink EDID. Exit 65 restarts the
player at most five times. The mapping and the Amlogic DRM_PRIME limitation
are in `$out/share/doc/kodi-gbm/display.txt`.

`nix flake check` does not build these players. On the matching system:

```bash
nix build .#kodi-gbm-vaapi
nix build .#kodi-gbm-request
nix build .#kodi-gbm-amlogic
```

## Try a package without installing

With flakes enabled:

```bash
# run it once
nix run github:oemaix/oh-my-nix-channel#zen-browser-app

# or put it on PATH for the current shell session
nix shell github:oemaix/oh-my-nix-channel#notion-electron
```

Without flakes:

```bash
nix-shell -p '(import (builtins.fetchTarball
  "https://github.com/oemaix/oh-my-nix-channel/archive/main.tar.gz") {}).notion-electron'
```

Note: the non-flake variant builds against your system's `<nixpkgs>`, so the first
run may download a large dependency closure.

## Install on NixOS — without flakes (`configuration.nix`)

Add the overlay, then use the packages like any other `pkgs.*` attribute:

```nix
{ config, pkgs, ... }:
{
  nixpkgs.overlays = [
    (import "${builtins.fetchTarball
      "https://github.com/oemaix/oh-my-nix-channel/archive/main.tar.gz"}/overlay.nix")
  ];

  environment.systemPackages = with pkgs; [
    zen-browser-app
    notion-electron
  ];
}
```

`main.tar.gz` is rolling. To pin an exact state, use a commit URL instead:
`https://github.com/oemaix/oh-my-nix-channel/archive/<commit-sha>.tar.gz`.

## Install on NixOS — with flakes

Add the input and either the ready-made module or the overlay:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    oh-my-nix = {
      url = "github:oemaix/oh-my-nix-channel";
      inputs.nixpkgs.follows = "nixpkgs"; # build against your nixpkgs
    };
  };

  outputs = { nixpkgs, oh-my-nix, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      modules = [
        ./configuration.nix
        oh-my-nix.nixosModules.overlay   # adds the packages to pkgs.*
      ];
    };
  };
}
```

Then in `configuration.nix`:

```nix
environment.systemPackages = with pkgs; [ zen-browser-app notion-electron ];
```

Alternatively, skip the overlay and reference one package directly:

```nix
environment.systemPackages = [
  oh-my-nix.packages.${pkgs.system}.zen-browser-app
];
```

## Home Manager

Same overlay, different option:

```nix
nixpkgs.overlays = [ /* as above, tarball or flake input */ ];
home.packages = with pkgs; [ notion-electron ];
```

## Classic channel (`nix-env`)

```bash
nix-channel --add https://github.com/oemaix/oh-my-nix-channel/archive/main.tar.gz oh-my-nix
nix-channel --update
nix-env -f '<oh-my-nix>' -iA notion-electron
```

## Unfree packages

`chatbox` and `msty-studio` are proprietary.

- `nix run github:oemaix/oh-my-nix-channel#chatbox` and `#msty-studio` work out of the box
  (the flake's own package set allows unfree).
- As an overlay user you need `nixpkgs.config.allowUnfree = true;`
  (or `NIXPKGS_ALLOW_UNFREE=1` for `nix-env`/`nix-shell`).

---

## Maintainer notes

### Add a package

1. Copy `pkgs/TEMPLATE.nix` to `pkgs/<pname>/default.nix` and fill in source,
   build, and `meta`.
2. Register it in `pkgs/default.nix`.
3. `nix build .#<pname>` and `nix run .#<pname>`.

Keep each `default.nix` free of repo-specific helpers, so a later nixpkgs PR
is a copy, not a rewrite.

### Update a package

Bump `version` in `pkgs/<name>/default.nix`, refresh the hash with
`nix store prefetch-file <url>` (on a hash mismatch, Nix also prints the
expected value at build time).

New Msty Studio versions are announced at
`https://next-assets.msty.studio/app/latest/linux/latest-linux.yml`;
the versioned download lives at
`https://next-assets.msty.studio/app/releases/<version>/linux/MstyStudio_x86_64.AppImage`.

### Submit to nixpkgs

When a package is stable: clone [nixpkgs](https://github.com/NixOS/nixpkgs)
separately, copy `pkgs/<pname>/default.nix` into the right category, follow
[CONTRIBUTING.md](https://github.com/NixOS/nixpkgs/blob/master/CONTRIBUTING.md),
and run `nixpkgs-review`. Packages built from unfree binaries usually stay here.

### Layout

```text
flake.nix                 flake outputs: packages, overlay, NixOS module
overlay.nix               nixpkgs overlay
default.nix               non-flake / channel entry point
pkgs/default.nix          package registry
pkgs/<name>/default.nix   one derivation, nixpkgs style
pkgs/TEMPLATE.nix         starting point for a new package
```

### Develop

```bash
nix fmt <files>
nix flake check    # builds every package except kodi-gbm-*
nix build .#<name>
```

Opening the folder in a container is optional. The environment is still this
flake. On a NixOS host the container bind-mounts the host store and does not
install a second Nix. Without Docker, the commands above are unchanged.
