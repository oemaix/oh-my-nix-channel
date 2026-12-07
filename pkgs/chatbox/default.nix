# Official AppImage. nixpkgs removed this attribute because the bundle ships
# Electron 26, which is end of life. The name stays `chatbox` so the overlay
# replaces that throw. Proprietary: consumers need `nixpkgs.config.allowUnfree`.
#
# Electron reads productName and calls setDesktopName("xyz.chatboxapp.app.desktop"),
# which overwrites CHROME_DESKTOP. GNOME only uses this desktop file's icon when
# the file name, Icon, and StartupWMClass are that id. The upstream desktop entry
# also passed --no-sandbox; both installed entries omit it, so the Chromium
# sandbox stays on. chatbox.desktop is the path callers look up and is hidden
# from the menu so it does not add a second launcher.
{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "chatbox";
  version = "1.20.3";
  appId = "xyz.chatboxapp.app";

  src = fetchurl {
    url = "https://download.chatboxai.app/releases/Chatbox-${version}-x86_64.AppImage";
    hash = "sha256-m2nCVYa2OGd1vV685+0Z3K6g4LjkHL5edhJ43ENWAZM=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm644 ${appimageContents}/${appId}.desktop \
      $out/share/applications/${appId}.desktop
    substituteInPlace $out/share/applications/${appId}.desktop \
      --replace-fail 'Exec=AppRun --no-sandbox %U' 'Exec=chatbox %U' \
      --replace-fail 'StartupWMClass=Chatbox' 'StartupWMClass=${appId}'

    # Same launcher under the name callers already use. Icon=chatbox needs
    # its own file; NoDisplay keeps a second menu entry from appearing.
    substitute ${appimageContents}/${appId}.desktop \
      $out/share/applications/chatbox.desktop \
      --replace-fail 'Exec=AppRun --no-sandbox %U' 'Exec=chatbox %U' \
      --replace-fail 'Icon=${appId}' 'Icon=chatbox' \
      --replace-fail 'StartupWMClass=Chatbox' 'StartupWMClass=${appId}'
    printf 'NoDisplay=true\n' >> $out/share/applications/chatbox.desktop

    for size in ${appimageContents}/usr/share/icons/hicolor/*/apps/${appId}.png; do
      size_dir=$(basename "$(dirname "$(dirname "$size")")")
      install -Dm644 "$size" "$out/share/icons/hicolor/$size_dir/apps/${appId}.png"
    done
    install -Dm644 \
      ${appimageContents}/usr/share/icons/hicolor/512x512/apps/${appId}.png \
      $out/share/icons/hicolor/512x512/apps/chatbox.png

    for desktop in \
      $out/share/applications/${appId}.desktop \
      $out/share/applications/chatbox.desktop
    do
      grep -qx 'Exec=chatbox %U' "$desktop"
      grep -qx 'StartupWMClass=${appId}' "$desktop"
      if grep -F -q -- '--no-sandbox' "$desktop"; then
        echo "desktop entry still passes --no-sandbox: $desktop" >&2
        exit 1
      fi
    done
    grep -qx 'Icon=${appId}' $out/share/applications/${appId}.desktop
    grep -qx 'Icon=chatbox' $out/share/applications/chatbox.desktop
    grep -qx 'NoDisplay=true' $out/share/applications/chatbox.desktop
    test -s $out/share/icons/hicolor/512x512/apps/chatbox.png
    test -s $out/share/icons/hicolor/512x512/apps/${appId}.png
    test -s $out/share/icons/hicolor/48x48/apps/${appId}.png
  '';

  meta = {
    description = "AI client application and smart assistant";
    homepage = "https://chatboxai.app";
    downloadPage = "https://chatboxai.app/en#download";
    changelog = "https://chatboxai.app/en/help-center/changelog";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    maintainers = [ ];
    mainProgram = "chatbox";
    platforms = [ "x86_64-linux" ];
  };
}
