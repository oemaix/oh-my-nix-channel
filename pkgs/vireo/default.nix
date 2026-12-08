{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  wrapGAppsHook4,
  desktop-file-utils,
  gettext,
  glib,
  gtk4,
  libadwaita,
  webkitgtk_6_0,
  glib-networking,
  gst_all_1,
  openssl,
  sqlcipher,
  libsecret,
  poppler,
  dbus,
  wayland,
  shared-mime-info,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "hylki";
  version = "1.50.1";

  src = fetchFromGitHub {
    owner = "hyprlab";
    repo = "hylki";
    rev = "v${finalAttrs.version}";
    hash = "sha256-WKVBWaM1CFG4+OYIt4XBkgXpfEwboJH8D7m2AIsYgvA=";
  };

  cargoHash = "sha256-gVtAc6JRoozK8VjrjPT0y44R/8vMgLnVt2AAOIgKfr8=";

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook4
    desktop-file-utils
    gettext
    glib
  ];

  # guess_mime() asks GIO, which reads this database.
  buildInputs = [
    gtk4
    libadwaita
    webkitgtk_6_0
    glib
    glib-networking
    openssl
    # bundled-sqlcipher looks up libsqlcipher once Nixpkgs disables the amalgamation.
    sqlcipher
    libsecret
    poppler
    dbus
    wayland
    shared-mime-info
    # New-mail sounds dlopen libgstreamer and play Ogg through playbin.
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
  ];

  # native-tls / openssl-sys should use the Nix openssl, not a vendored copy.
  env.OPENSSL_NO_VENDOR = 1;

  # GIO only sees the suffix table when this database is on XDG_DATA_DIRS.
  # shared-mime-info has no setup hook, so both the tests and the wrapper need it.
  preCheck = ''
    export XDG_DATA_DIRS="${shared-mime-info}/share''${XDG_DATA_DIRS:+:}$XDG_DATA_DIRS"
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix XDG_DATA_DIRS : "${shared-mime-info}/share"
      --prefix LD_LIBRARY_PATH : "${lib.getLib gst_all_1.gstreamer}/lib"
      --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : "$GST_PLUGIN_SYSTEM_PATH_1_0"
    )
    unset GST_PLUGIN_SYSTEM_PATH_1_0
  '';

  postInstall = ''
    install -Dm644 data/icons/hicolor/256x256/apps/co.hyprlab.Hylki.png \
      $out/share/icons/hicolor/256x256/apps/co.hyprlab.Hylki.png
    install -Dm644 data/icons/hicolor/512x512/apps/co.hyprlab.Hylki.png \
      $out/share/icons/hicolor/512x512/apps/co.hyprlab.Hylki.png
    install -Dm644 data/icons/hicolor/scalable/apps/co.hyprlab.Hylki.svg \
      $out/share/icons/hicolor/scalable/apps/co.hyprlab.Hylki.svg
    install -Dm644 data/icons/hicolor/symbolic/apps/co.hyprlab.Hylki-symbolic.svg \
      $out/share/icons/hicolor/symbolic/apps/co.hyprlab.Hylki-symbolic.svg

    install -d $out/share/applications
    msgfmt --desktop --template=data/co.hyprlab.Hylki.desktop -d po \
      -o $out/share/applications/co.hyprlab.Hylki.desktop

    install -Dm644 data/co.hyprlab.Hylki.metainfo.xml \
      $out/share/metainfo/co.hyprlab.Hylki.metainfo.xml

    for po in po/*.po; do
      lang=$(basename "$po" .po)
      install -d $out/share/locale/$lang/LC_MESSAGES
      msgfmt -o $out/share/locale/$lang/LC_MESSAGES/hylki.mo "$po"
    done
  '';

  meta = {
    description = "GNOME-native email client with IMAP/SMTP and OAuth";
    homepage = "https://hylki.hyprlab.co";
    changelog = "https://github.com/hyprlab/hylki/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Plus;
    maintainers = [ ];
    mainProgram = "hylki";
    platforms = lib.platforms.linux;
  };
})
