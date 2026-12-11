# Kodi 22 GBM player. One derivation, three published outputs:
#   variant = "vaapi"    x86_64, stock FFmpeg with VAAPI
#   variant = "request"  aarch64 and armv7l, LibreELEC V4L2 request patches
#   variant = "amlogic"  aarch64, chewitt's Amlogic FFmpeg fork
#
# GBM and OpenGL ES only. X11 and Wayland are not built. The package does not
# read janus.* options. Connector and mode are arguments of the kodi-gbm
# wrapper; see $out/share/doc/kodi-gbm/display.txt.
{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  fetchurl,
  buildPackages,
  alsa-lib,
  autoconf,
  automake,
  bison,
  bzip2,
  cmake,
  coreutils,
  curl,
  exiv2,
  flatbuffers,
  fmt,
  fontconfig,
  freetype,
  glib,
  gnutls,
  fribidi,
  fstrcmp,
  giflib,
  gperf,
  harfbuzz,
  lcms2,
  libass,
  libcdio,
  libdisplay-info,
  libdrm,
  libGL,
  libgbm,
  libinput,
  libjpeg,
  libmicrohttpd,
  libpng,
  libtool,
  libuuid,
  libva,
  libxkbcommon,
  libxml2,
  lzo,
  makeWrapper,
  mesa-gl-headers,
  meson,
  nasm,
  ninja,
  nlohmann_json,
  openssl,
  pcre2,
  pkg-config,
  python3,
  spdlog,
  sqlite,
  taglib,
  tinyxml,
  tinyxml-2,
  udev,
  which,
  zlib,
  variant,
}:

let
  pins = import ./pins.nix;

  vaapi = variant == "vaapi";
  request = variant == "request";
  amlogic = variant == "amlogic";

  ffmpeg = callPackage ./ffmpeg.nix { inherit variant; };

  # Kodi 22 always builds libdvdread on Linux, and libdvdcss when ENABLE_DVDCSS
  # is on. libdvdnav is built because nixpkgs still ships 6.1.1 and Kodi wants
  # 7.0.0. The URL overrides are the MODULE name in upper case plus _URL.
  libdvdcss = fetchurl {
    url = pins.libdvdcssUrl;
    hash = pins.libdvdcssHash;
  };
  libdvdread = fetchurl {
    url = pins.libdvdreadUrl;
    hash = pins.libdvdreadHash;
  };
  libdvdnav = fetchurl {
    url = pins.libdvdnavUrl;
    hash = pins.libdvdnavHash;
  };

  # nixpkgs libcrossguid is the 2016 API (guid.h, no pkg-config file). Kodi's
  # pin is the current crossguid/guid.hpp API, so the internal copy is built.
  crossguid = fetchurl {
    url = pins.crossguidUrl;
    hash = pins.crossguidHash;
  };
  swig = fetchurl {
    url = pins.swigUrl;
    hash = pins.swigHash;
  };

  platforms =
    if vaapi then
      [ "x86_64-linux" ]
    else if request then
      [
        "aarch64-linux"
        "armv7l-linux"
      ]
    else
      [ "aarch64-linux" ];
in

assert lib.elem variant [
  "vaapi"
  "request"
  "amlogic"
];

stdenv.mkDerivation (finalAttrs: {
  pname = "kodi-gbm-${variant}";
  version = pins.kodiVersion;

  src = fetchFromGitHub {
    owner = "xbmc";
    repo = "xbmc";
    tag = pins.kodiTag;
    hash = pins.kodiHash;
    name = "xbmc-${pins.kodiTag}";
  };

  # Cross builds cannot run the TexturePacker and JsonSchemaBuilder that the
  # target compiler would produce. Build those two for the build machine.
  depsBuildBuild = [ buildPackages.stdenv.cc ];

  nativeBuildInputs = [
    autoconf
    automake
    bison
    cmake
    gperf
    libtool
    makeWrapper
    meson
    ninja
    pkg-config
    python3
    which
    flatbuffers
  ]
  ++ lib.optionals stdenv.hostPlatform.isx86 [ nasm ]
  ++ lib.optionals (stdenv.hostPlatform != stdenv.buildPlatform) [
    # The in-tree SWIG build follows CMAKE_TOOLCHAIN_FILE, so a cross
    # build would produce a SWIG the build machine cannot run.
    (buildPackages.callPackage ./swig.nix { })
  ];

  buildInputs = [
    alsa-lib
    bzip2
    curl
    exiv2
    ffmpeg
    flatbuffers
    fmt
    fontconfig
    freetype
    glib
    gnutls
    fribidi
    fstrcmp
    giflib
    harfbuzz
    lcms2
    libass
    libcdio
    libdisplay-info
    libdrm
    libGL
    libgbm
    libinput.dev
    libjpeg
    libmicrohttpd
    libpng
    libuuid
    libxkbcommon.dev
    libxml2
    lzo
    mesa-gl-headers
    nlohmann_json
    openssl
    pcre2
    python3
    spdlog
    sqlite
    taglib
    tinyxml
    tinyxml-2
    udev
    zlib
  ]
  ++ lib.optionals vaapi [
    libva
  ];

  cmakeFlags = [
    "-DUSE_INTERNAL_LIBS=OFF"
    "-DENABLE_INTERNAL_FFMPEG=OFF"
    "-DENABLE_INTERNAL_CROSSGUID=ON"
    "-DENABLE_INTERNAL_LIBDVD=ON"
    "-DENABLE_INTERNAL_FSTRCMP=OFF"
    "-DENABLE_INTERNAL_SWIG=ON"
    "-DSWIG_URL=${swig}"
    "-DDISABLE_FFMPEG_SOURCE_PLUGINS=ON"
    "-DFFMPEG_PATH=${ffmpeg}"
    "-DLIBDVDCSS_URL=${libdvdcss}"
    "-DLIBDVDNAV_URL=${libdvdnav}"
    "-DLIBDVDREAD_URL=${libdvdread}"
    "-DCROSSGUID_URL=${crossguid}"
    "-DAPP_RENDER_SYSTEM=gles"
    "-DCORE_PLATFORM_NAME=gbm"
    "-DENABLE_APP_AUTONAME=ON"
    "-DGIT_VERSION=${pins.kodiTag}"
    "-DENABLE_TESTING=OFF"
    "-DENABLE_EVENTCLIENTS=ON"
    "-DENABLE_OPTICAL=ON"
    "-DENABLE_PYTHON=ON"
    "-DENABLE_ALSA=ON"
    "-DENABLE_MICROHTTPD=ON"
    "-DENABLE_LCMS2=ON"
    "-DENABLE_VAAPI=${if vaapi then "ON" else "OFF"}"
    "-DENABLE_VDPAU=OFF"
    "-DENABLE_PULSEAUDIO=OFF"
    "-DENABLE_PIPEWIRE=OFF"
    "-DENABLE_AVAHI=OFF"
    "-DENABLE_BLUETOOTH=OFF"
    "-DENABLE_BLURAY=OFF"
    "-DENABLE_CEC=OFF"
    "-DENABLE_DBUS=OFF"
    "-DENABLE_ISO9660PP=OFF"
    "-DENABLE_LIRCCLIENT=OFF"
    "-DENABLE_MDNS=OFF"
    "-DENABLE_NFS=OFF"
    "-DENABLE_PLIST=OFF"
    "-DENABLE_SMBCLIENT=OFF"
    "-DENABLE_SNDIO=OFF"
    "-DENABLE_UDFREAD=OFF"
    "-DENABLE_XSLT=OFF"
    "-DENABLE_MARIADBCLIENT=OFF"
    "-DENABLE_MYSQLCLIENT=OFF"
    "-DENABLE_AIRTUNES=OFF"
    "-DPYTHON_INTERPRETER_PATH=${buildPackages.python3}/bin"
    "-DKODI_WEBSERVER_EXTRA_WHITELIST=${builtins.storeDir}"
  ]
  ++ lib.optionals (stdenv.hostPlatform != stdenv.buildPlatform) [
    "-DENABLE_INTERNAL_SWIG=OFF"
    "-DWITH_TEXTUREPACKER=${
      lib.getExe (buildPackages.callPackage ./texture-packer.nix { inherit (finalAttrs) version src; })
    }"
    "-DWITH_JSONSCHEMABUILDER=${
      lib.getExe (
        buildPackages.callPackage ./json-schema-builder.nix { inherit (finalAttrs) version src; }
      )
    }"
  ];

  # The cross pkg-config wrapper is installed only as ${targetPrefix}pkg-config.
  # Kodi's FindPkgConfig searches for pkg-config. A miss makes configure
  # download pkgconf from mirrors.kodi.tv.
  preConfigure = lib.optionalString (stdenv.hostPlatform != stdenv.buildPlatform) ''
    mkdir -p "$TMPDIR/pkg-config-bin"
    ln -sf "$(command -v ${stdenv.cc.targetPrefix}pkg-config)" "$TMPDIR/pkg-config-bin/pkg-config"
    export PATH="$TMPDIR/pkg-config-bin:$PATH"
  '';

  strictDeps = true;
  enableParallelBuilding = true;
  doCheck = false;

  postInstall = ''
    mv "$out/bin/kodi" "$out/bin/.kodi-unwrapped"
    substitute ${./kodi-gbm.sh} "$out/bin/kodi" \
      --replace-fail @binary@ "$out/lib/kodi/kodi-gbm" \
      --replace-fail @python@ "${lib.getExe python3}" \
      --replace-fail @mkdir@ "${coreutils}/bin/mkdir" \
      --replace-fail @sleep@ "${coreutils}/bin/sleep"
    chmod 755 "$out/bin/kodi"
    wrapProgram "$out/bin/kodi" \
      --prefix PATH : ${
        lib.makeBinPath [
          python3
        ]
      }
    ln -s kodi "$out/bin/kodi-gbm"
    # The generated standalone script joins every argument into one string.
    substitute ${./kodi-standalone.sh} "$out/bin/kodi-standalone" \
      --replace-fail @kodi@ "$out/bin/kodi" \
      --replace-fail @date@ "${coreutils}/bin/date"
    chmod 755 "$out/bin/kodi-standalone"

    if [ -e "$out/bin/kodi-send" ]; then
      wrapProgram "$out/bin/kodi-send" \
        --prefix PATH : ${lib.makeBinPath [ python3 ]} \
        --prefix PYTHONPATH : "$out/${python3.sitePackages}"
    fi

    mkdir -p "$out/share/doc/kodi-gbm"
    cat > "$out/share/doc/kodi-gbm/pins.txt" <<EOF
    variant: ${variant}
    kodi: ${pins.kodiTag}
    ffmpeg: ${pins.ffmpegVersion}
    libreelec: ${if request then pins.libreelecRev else "-"}
    chewitt: ${if amlogic then pins.chewittRev else "-"}
    EOF
    substitute ${./display.txt} "$out/share/doc/kodi-gbm/display.txt" \
      --replace-fail @variant@ ${variant} \
      --replace-fail @kodi@ ${pins.kodiTag} \
      --replace-fail @ffmpeg@ ${pins.ffmpegVersion} \
      --replace-fail @libreelec@ ${if request then pins.libreelecRev else "-"} \
      --replace-fail @chewitt@ ${if amlogic then pins.chewittRev else "-"}
  '';

  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;

  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/kodi" --version > "$TMPDIR/kodi-version"
    cat "$TMPDIR/kodi-version"
    grep -q 'Kodi Media Center 22' "$TMPDIR/kodi-version"
    bin=$out/lib/kodi/kodi-gbm
    [ -x "$bin" ]
    if ! grep -a -q CWinSystemGbm "$bin"; then
      echo "this build has no GBM window system" >&2
      exit 1
    fi
    if grep -a -q CWinSystemX11 "$bin"; then
      echo "this build contains the X11 window system" >&2
      exit 1
    fi
    readelf -d "$bin" > "$TMPDIR/kodi-needed"
    grep -q 'libgbm\.so' "$TMPDIR/kodi-needed"
    if grep -q 'libX11\.so' "$TMPDIR/kodi-needed"; then
      echo "this build links libX11" >&2
      exit 1
    fi
    if grep -q 'libwayland' "$TMPDIR/kodi-needed"; then
      echo "this build links Wayland" >&2
      exit 1
    fi
    if "$out/bin/kodi" --connector nosuch >/dev/null 2>"$TMPDIR/connector-err"; then
      echo "an unknown connector was accepted" >&2
      exit 1
    fi
    grep -q 'unsupported connector' "$TMPDIR/connector-err"
    if "$out/bin/kodi" --connector=--version --version >/dev/null 2>"$TMPDIR/dash-connector-err"; then
      echo "a flag was accepted as a connector name" >&2
      exit 1
    fi
    grep -q 'unsupported connector' "$TMPDIR/dash-connector-err"
    if ! "$out/bin/kodi" --connector=HDMI-A-1 --version >/dev/null 2>"$TMPDIR/drm-name-err"; then
      echo "a DRM connector name was rejected" >&2
      cat "$TMPDIR/drm-name-err" >&2
      exit 1
    fi
    if ! "$out/bin/kodi" -- --version --mode not-a-mode >/dev/null 2>"$TMPDIR/end-opts-err"; then
      echo "-- did not end launcher options" >&2
      cat "$TMPDIR/end-opts-err" >&2
      exit 1
    fi
    if "$out/bin/kodi" --connector= --version >/dev/null 2>"$TMPDIR/empty-connector-err"; then
      echo "an empty connector was accepted" >&2
      exit 1
    fi
    grep -q 'needs a value' "$TMPDIR/empty-connector-err"
    if "$out/bin/kodi" --connector "" --version >/dev/null 2>"$TMPDIR/blank-connector-err"; then
      echo "a blank connector was accepted" >&2
      exit 1
    fi
    grep -q 'needs a value' "$TMPDIR/blank-connector-err"
    if "$out/bin/kodi" --mode= --version >/dev/null 2>"$TMPDIR/empty-mode-err"; then
      echo "an empty mode was accepted" >&2
      exit 1
    fi
    grep -q 'WIDTHxHEIGHT@RATE' "$TMPDIR/empty-mode-err"
    if "$out/bin/kodi" --mode 1920x1080@59.94 --version >/dev/null 2>"$TMPDIR/mode-err"; then
      echo "a fractional mode was accepted" >&2
      exit 1
    fi
    grep -q 'integer hertz' "$TMPDIR/mode-err"
    if "$out/bin/kodi" --mode 100000x1080@60 --version >/dev/null 2>"$TMPDIR/range-err"; then
      echo "an oversized mode was accepted" >&2
      exit 1
    fi
    grep -q '0..99999' "$TMPDIR/range-err"
    if "$out/bin/kodi" --mode 1920x1080@1000 --version >/dev/null 2>"$TMPDIR/rate-err"; then
      echo "a rate above 999 was accepted" >&2
      exit 1
    fi
    grep -q '0..999' "$TMPDIR/rate-err"
    if grep -F -q 'parsed=' "$out/bin/.kodi-wrapped"; then
      echo "the launcher still flattens arguments" >&2
      exit 1
    fi
    grep -F -q 'set -- "$@" "$1"' "$out/bin/.kodi-wrapped"
    KODI_DATA=$TMPDIR/kodi-profile-unused "$out/bin/kodi" --connector hdmi --mode 1920x1080@60 --version >/dev/null
    if [ -e "$TMPDIR/kodi-profile-unused" ]; then
      echo "--version wrote the profile" >&2
      exit 1
    fi
    # Kodi 22 rewrites the profile as settings version 4. A later start must
    # still update the connector instead of refusing the file.
    mkdir -p "$TMPDIR/kodi-profile-v4/userdata"
    cat > "$TMPDIR/kodi-profile-v4/userdata/guisettings.xml" <<EOF
<?xml version='1.0' encoding='UTF-8'?>
<settings version="4">
  <setting id="locale.language" default="true">resource.language.en_gb</setting>
</settings>
EOF
    KODI_DATA=$TMPDIR/kodi-profile-v4 "$out/bin/kodi" --connector hdmi1 >"$TMPDIR/kodi-v4.out" 2>"$TMPDIR/kodi-v4.err" || true
    if grep -q 'settings version' "$TMPDIR/kodi-v4.err"; then
      echo "a settings version 4 profile was rejected" >&2
      cat "$TMPDIR/kodi-v4.err" >&2
      exit 1
    fi
    if ! grep -q 'HDMI-A-2' "$TMPDIR/kodi-profile-v4/userdata/guisettings.xml"; then
      echo "a version 4 profile did not keep HDMI-A-2" >&2
      cat "$TMPDIR/kodi-v4.err" >&2
      exit 1
    fi
    grep -q 'version="4"' "$TMPDIR/kodi-profile-v4/userdata/guisettings.xml"
    grep -q 'locale.language' "$TMPDIR/kodi-profile-v4/userdata/guisettings.xml"
    # Compare the tree instead of deleting it. A pre-existing /.kodi must
    # stay byte-for-byte unchanged, and a missing one must stay missing.
    root_kodi_stamp=""
    if [ -e /.kodi ]; then
      root_kodi_stamp=$(find /.kodi -printf '%p %y %s %T@\n' | sort | sha256sum)
    fi
    assert_root_kodi() {
      if [ -z "$root_kodi_stamp" ]; then
        if [ -e /.kodi ]; then
          echo "$1" >&2
          exit 1
        fi
      else
        now=$(find /.kodi -printf '%p %y %s %T@\n' | sort | sha256sum)
        if [ "$now" != "$root_kodi_stamp" ]; then
          echo "$1" >&2
          exit 1
        fi
      fi
    }
    rm -rf "$TMPDIR/kodi-mode-lead"
    KODI_DATA=$TMPDIR/kodi-mode-lead "$out/bin/kodi" --connector hdmi --mode 01024x00720@010 >"$TMPDIR/kodi-lead.out" 2>"$TMPDIR/kodi-lead.err" || true
    if ! grep -q '0102400720010.00000pstd' "$TMPDIR/kodi-mode-lead/userdata/guisettings.xml"; then
      echo "a leading-zero mode was not stored as a decimal resolution" >&2
      cat "$TMPDIR/kodi-lead.err" >&2
      exit 1
    fi
    assert_root_kodi "the launcher wrote /.kodi"
    # The installed launcher must name the same fallback Kodi's C++ uses.
    grep -F -q 'profile=/root/.kodi' "$out/bin/.kodi-wrapped"
    set +e
    env -u HOME -u KODI_DATA "$out/bin/kodi" --connector vga >"$TMPDIR/kodi-noroot.out" 2>"$TMPDIR/kodi-noroot.err"
    set -e
    assert_root_kodi "unset HOME wrote /.kodi"
    # A normal root login can create /root/.kodi. A Nix sandbox cannot: the
    # build user may not create /root, and mkdir reports that path rather
    # than the full profile. Either outcome shows the launcher did not use /.kodi.
    if [ -f /root/.kodi/userdata/guisettings.xml ]; then
      if ! grep -q '>VGA-1<' /root/.kodi/userdata/guisettings.xml; then
        echo "unset HOME did not record VGA-1" >&2
        exit 1
      fi
    elif ! grep -q "cannot create directory '/root'" "$TMPDIR/kodi-noroot.err"; then
      echo "unset HOME neither wrote /root/.kodi nor failed while creating /root" >&2
      cat "$TMPDIR/kodi-noroot.err" >&2
      exit 1
    fi
    # mkdir and date are store paths, so a service PATH without coreutils still works.
    grep -F -q "${coreutils}/bin/mkdir" "$out/bin/.kodi-wrapped"
    grep -F -q "${coreutils}/bin/sleep" "$out/bin/.kodi-wrapped"
    grep -F -q "${coreutils}/bin/date" "$out/bin/kodi-standalone"
    "$out/bin/kodi-standalone" --version > "$TMPDIR/standalone-version"
    grep -q 'Kodi Media Center 22' "$TMPDIR/standalone-version"
    # Replay the launcher against a stub so a spaced path stays one argument.
    stub=$TMPDIR/kodi-argv-stub
    # printf, not a heredoc: the settings sample above sits at column 0, so
    # Nix does not dedent this string and a indented EOF would not close.
    printf '%s\n' \
      '#!/bin/sh' \
      'printf "%s\n" "$#" > "$STUB_OUT"' \
      'i=1' \
      'for a in "$@"; do' \
      '  printf "%s\n" "$i:$a" >> "$STUB_OUT"' \
      '  i=$((i + 1))' \
      'done' \
      'printf "%s\n" "KODI_DATA=$KODI_DATA" >> "$STUB_OUT"' \
      'exit 0' \
      > "$stub"
    chmod 755 "$stub"
    sed "s|$out/lib/kodi/kodi-gbm|$stub|g" "$out/bin/.kodi-wrapped" > "$TMPDIR/kodi-argv-launcher"
    chmod 755 "$TMPDIR/kodi-argv-launcher"
    STUB_OUT=$TMPDIR/stub-args \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      "$TMPDIR/kodi-argv-launcher" "my file.mkv" --version
    grep -F -x '2' "$TMPDIR/stub-args"
    grep -F -x '1:my file.mkv' "$TMPDIR/stub-args"
    grep -F -x '2:--version' "$TMPDIR/stub-args"
    STUB_OUT=$TMPDIR/stub-args-pulse \
      env -u KODI_DATA -u KODI_GL_INTERFACE \
      KODI_AE_SINK=PULSE \
      "$TMPDIR/kodi-argv-launcher" --version \
      >"$TMPDIR/stub-pulse.out" 2>"$TMPDIR/stub-pulse.err"
    grep -F -x '1' "$TMPDIR/stub-args-pulse"
    grep -F -x '1:--version' "$TMPDIR/stub-args-pulse"
    if grep -q 'audio-backend' "$TMPDIR/stub-args-pulse"; then
      echo "an unbuilt audio backend was passed to Kodi" >&2
      exit 1
    fi
    grep -q 'not built' "$TMPDIR/stub-pulse.err"
    STUB_OUT=$TMPDIR/stub-args-alsa \
      env -u KODI_DATA -u KODI_GL_INTERFACE \
      KODI_AE_SINK=ALSA \
      "$TMPDIR/kodi-argv-launcher" --version
    grep -F -x '2' "$TMPDIR/stub-args-alsa"
    grep -F -x '1:--version' "$TMPDIR/stub-args-alsa"
    grep -F -x '2:--audio-backend=alsa' "$TMPDIR/stub-args-alsa"
    STUB_OUT=$TMPDIR/stub-args-glx \
      env -u KODI_DATA -u KODI_AE_SINK \
      KODI_GL_INTERFACE=GLX \
      "$TMPDIR/kodi-argv-launcher" --version \
      >"$TMPDIR/stub-glx.out" 2>"$TMPDIR/stub-glx.err"
    grep -F -x '1' "$TMPDIR/stub-args-glx"
    grep -F -x '1:--version' "$TMPDIR/stub-args-glx"
    if grep -q 'gl-interface' "$TMPDIR/stub-args-glx"; then
      echo "GLX was passed to the GBM player" >&2
      exit 1
    fi
    grep -q 'not built' "$TMPDIR/stub-glx.err"
    STUB_OUT=$TMPDIR/stub-args-egl \
      env -u KODI_DATA -u KODI_AE_SINK \
      KODI_GL_INTERFACE=EGL_PB \
      "$TMPDIR/kodi-argv-launcher" --version
    grep -F -x '2' "$TMPDIR/stub-args-egl"
    grep -F -x '1:--version' "$TMPDIR/stub-args-egl"
    grep -F -x '2:--gl-interface=egl-pb' "$TMPDIR/stub-args-egl"
    STUB_OUT=$TMPDIR/stub-args-home \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/stub-home \
      "$TMPDIR/kodi-argv-launcher" --connector vga "my file.mkv"
    grep -F -x '1' "$TMPDIR/stub-args-home"
    grep -F -x '1:my file.mkv' "$TMPDIR/stub-args-home"
    grep -F -x "KODI_DATA=$TMPDIR/stub-home/.kodi" "$TMPDIR/stub-args-home"
    settings=$TMPDIR/stub-home/.kodi/userdata/guisettings.xml
    grep -q '>VGA-1<' "$settings"
    grep -q '>DESKTOP<' "$settings"
    [ "$(stat -c %a "$settings")" = 644 ]
    chmod 640 "$settings"
    STUB_OUT=$TMPDIR/stub-args-mode \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/stub-home \
      "$TMPDIR/kodi-argv-launcher" --connector hdmi
    grep -q '>HDMI-A-1<' "$settings"
    if grep -q '>VGA-1<' "$settings"; then
      echo "the previous monitor was left beside the new one" >&2
      exit 1
    fi
    [ "$(stat -c %a "$settings")" = 640 ]
    mkdir -p "$TMPDIR/keep-home/.kodi/userdata"
    keep=$TMPDIR/keep-home/.kodi/userdata/guisettings.xml
    printf '%s\n' \
      '<settings version="4">' \
      '  <!-- keep-comment -->' \
      '  <setting id="locale.language" default="true">fish &amp; chips</setting>' \
      '</settings>' \
      > "$keep"
    chmod 640 "$keep"
    STUB_OUT=$TMPDIR/stub-args-keep \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/keep-home \
      "$TMPDIR/kodi-argv-launcher" --connector dp
    grep -q 'keep-comment' "$keep"
    grep -q 'fish &amp; chips' "$keep"
    grep -q 'locale.language' "$keep"
    grep -q '>DP-1<' "$keep"
    [ "$(stat -c %a "$keep")" = 640 ]
    mkdir -p "$TMPDIR/comment-home/.kodi/userdata"
    commented=$TMPDIR/comment-home/.kodi/userdata/guisettings.xml
    printf '%s\n' \
      '<settings version="4">' \
      '  <!-- <setting id="videoscreen.monitor" default="true">OLD-MON</setting> -->' \
      '  <setting id="videoscreen.monitor" default="false">VGA-1</setting>' \
      '  <setting id="videoscreen.screenmode" />' \
      '</settings>' \
      > "$commented"
    STUB_OUT=$TMPDIR/stub-args-comment \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/comment-home \
      "$TMPDIR/kodi-argv-launcher" --connector hdmi --mode 1920x1080@60
    grep -q 'OLD-MON' "$commented"
    grep -q -- '-->' "$commented"
    grep -q '>HDMI-A-1<' "$commented"
    grep -q '>0192001080060.00000pstd<' "$commented"
    if grep -q '>VGA-1<' "$commented"; then
      echo "the live monitor was left beside the commented one" >&2
      exit 1
    fi
    mkdir -p "$TMPDIR/open-comment/.kodi/userdata"
    opened=$TMPDIR/open-comment/.kodi/userdata/guisettings.xml
    printf '%s\n' \
      '<settings version="4">' \
      '  <!-- remember <setting id="videoscreen.monitor"> -->' \
      '  <setting id="videoscreen.monitor" default="false">VGA-1</setting>' \
      '  <setting id="locale.language" default="true">resource.language.en_gb</setting>' \
      '</settings>' \
      > "$opened"
    STUB_OUT=$TMPDIR/stub-args-open-comment \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/open-comment \
      "$TMPDIR/kodi-argv-launcher" --connector hdmi
    grep -q 'remember <setting id="videoscreen.monitor">' "$opened"
    grep -q -- '-->' "$opened"
    grep -q 'locale.language' "$opened"
    grep -q '>HDMI-A-1<' "$opened"
    mkdir -p "$TMPDIR/version-comment/.kodi/userdata"
    versioned=$TMPDIR/version-comment/.kodi/userdata/guisettings.xml
    printf '%s\n' \
      '<!-- <settings version="1"> -->' \
      '<settings>' \
      '  <setting id="locale.language" default="true">resource.language.en_gb</setting>' \
      '</settings>' \
      > "$versioned"
    STUB_OUT=$TMPDIR/stub-args-version-comment \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/version-comment \
      "$TMPDIR/kodi-argv-launcher" --connector vga \
      >"$TMPDIR/version-comment.out" 2>"$TMPDIR/version-comment.err"
    if grep -q 'settings version' "$TMPDIR/version-comment.err"; then
      echo "a comment was read as the settings version" >&2
      cat "$TMPDIR/version-comment.err" >&2
      exit 1
    fi
    grep -q '<!-- <settings version="1"> -->' "$versioned"
    grep -q '^<settings>$' "$versioned"
    grep -q 'locale.language' "$versioned"
    grep -q '>VGA-1<' "$versioned"
    if grep -q 'version="4"' "$versioned"; then
      echo "an unversioned settings file was stamped as version 4" >&2
      exit 1
    fi
    mkdir -p "$TMPDIR/migrate-home/.kodi/userdata"
    migrate=$TMPDIR/migrate-home/.kodi/userdata/guisettings.xml
    printf '%s\n' \
      '<settings>' \
      '  <setting id="musicplayer.replaygainpreamp" default="false">89</setting>' \
      '  <setting id="dvds.autorun" default="false">true</setting>' \
      '</settings>' \
      > "$migrate"
    STUB_OUT=$TMPDIR/stub-args-migrate \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/migrate-home \
      "$TMPDIR/kodi-argv-launcher" --connector vga
    grep -q 'musicplayer.replaygainpreamp' "$migrate"
    grep -q '>89<' "$migrate"
    grep -q 'dvds.autorun' "$migrate"
    grep -q '>true<' "$migrate"
    grep -q '>VGA-1<' "$migrate"
    if grep -q 'version="4"' "$migrate"; then
      echo "an unversioned settings file was stamped as version 4" >&2
      exit 1
    fi
    if grep -q 'replaygainpreampdb' "$migrate" || grep -q 'dvds.autoaction' "$migrate"; then
      echo "the launcher migrated settings Kodi still has to migrate" >&2
      exit 1
    fi
    mkdir -p "$TMPDIR/spaced-home/.kodi/userdata"
    spaced=$TMPDIR/spaced-home/.kodi/userdata/guisettings.xml
    printf '%s\n' \
      '<settings version="4">' \
      '  <setting id = "videoscreen.monitor" default = "true">VGA-1</setting>' \
      '  <setting id = "videoscreen.screenmode" default = "true">DESKTOP</setting>' \
      '</settings>' \
      > "$spaced"
    STUB_OUT=$TMPDIR/stub-args-spaced \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/spaced-home \
      "$TMPDIR/kodi-argv-launcher" --connector hdmi --mode 1920x1080@60
    if [ "$(grep -o 'videoscreen.monitor' "$spaced" | wc -l)" -ne 1 ]; then
      echo "a spaced monitor attribute was duplicated" >&2
      cat "$spaced" >&2
      exit 1
    fi
    if [ "$(grep -o 'videoscreen.screenmode' "$spaced" | wc -l)" -ne 1 ]; then
      echo "a spaced screenmode attribute was duplicated" >&2
      cat "$spaced" >&2
      exit 1
    fi
    grep -q '>HDMI-A-1<' "$spaced"
    grep -q '>0192001080060.00000pstd<' "$spaced"
    if grep -q '>VGA-1<' "$spaced" || grep -q 'default = "true"' "$spaced"; then
      echo "a spaced default=\"true\" attribute was left for Kodi to reset" >&2
      cat "$spaced" >&2
      exit 1
    fi
    mkdir -p "$TMPDIR/bad-xml/.kodi/userdata"
    bad=$TMPDIR/bad-xml/.kodi/userdata/guisettings.xml
    printf '%s\n' \
      '<settings version="4">' \
      '  <setting id="locale.language" default="true">fish & chips</setting>' \
      '</settings>' \
      > "$bad"
    cp "$bad" "$TMPDIR/bad-xml-before"
    if env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/bad-xml \
      "$TMPDIR/kodi-argv-launcher" --connector dp \
      >"$TMPDIR/bad-xml.out" 2>"$TMPDIR/bad-xml.err"; then
      echo "malformed settings were accepted" >&2
      exit 1
    fi
    grep -q 'cannot read' "$TMPDIR/bad-xml.err"
    cmp -s "$bad" "$TMPDIR/bad-xml-before"
    mkdir -p "$TMPDIR/old-profile/userdata"
    old=$TMPDIR/old-profile/userdata/guisettings.xml
    printf '%s\n' \
      '<settings version="1">' \
      '  <setting id="dvds.autorun" default="false">true</setting>' \
      '</settings>' \
      > "$old"
    STUB_OUT=$TMPDIR/stub-args-v1 \
      env -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      KODI_DATA=$TMPDIR/old-profile \
      "$TMPDIR/kodi-argv-launcher" --connector vga \
      >"$TMPDIR/old-settings.out" 2>"$TMPDIR/old-settings.err"
    if grep -q 'settings version' "$TMPDIR/old-settings.err"; then
      echo "settings version 1 was rejected" >&2
      cat "$TMPDIR/old-settings.err" >&2
      exit 1
    fi
    grep -q '<settings version="1">' "$old"
    grep -q 'dvds.autorun' "$old"
    grep -q '>true<' "$old"
    grep -q '>VGA-1<' "$old"
    if grep -q 'version="4"' "$old"; then
      echo "settings version 1 was stamped as version 4" >&2
      exit 1
    fi
    mkdir -p "$TMPDIR/v0-profile/userdata"
    v0=$TMPDIR/v0-profile/userdata/guisettings.xml
    printf '%s\n' \
      '<settings version="0">' \
      '  <setting id="musicplayer.replaygainpreamp" default="false">89</setting>' \
      '</settings>' \
      > "$v0"
    STUB_OUT=$TMPDIR/stub-args-v0 \
      env -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      KODI_DATA=$TMPDIR/v0-profile \
      "$TMPDIR/kodi-argv-launcher" --connector hdmi \
      >"$TMPDIR/v0.out" 2>"$TMPDIR/v0.err"
    if grep -q 'settings version' "$TMPDIR/v0.err"; then
      echo "settings version 0 was rejected" >&2
      cat "$TMPDIR/v0.err" >&2
      exit 1
    fi
    grep -q '<settings version="0">' "$v0"
    grep -q '>89<' "$v0"
    grep -q '>HDMI-A-1<' "$v0"
    if grep -q 'version="4"' "$v0"; then
      echo "settings version 0 was stamped as version 4" >&2
      exit 1
    fi
    mkdir -p "$TMPDIR/v5-profile/userdata"
    v5=$TMPDIR/v5-profile/userdata/guisettings.xml
    printf '%s\n' \
      '<settings version="5">' \
      '  <setting id="locale.language" default="true">resource.language.en_gb</setting>' \
      '</settings>' \
      > "$v5"
    cp "$v5" "$TMPDIR/v5-before"
    if env -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      KODI_DATA=$TMPDIR/v5-profile \
      "$TMPDIR/kodi-argv-launcher" --connector vga \
      >"$TMPDIR/v5.out" 2>"$TMPDIR/v5.err"; then
      echo "settings version 5 was accepted" >&2
      exit 1
    fi
    grep -q 'settings version' "$TMPDIR/v5.err"
    cmp -s "$v5" "$TMPDIR/v5-before"
    STUB_OUT=$TMPDIR/stub-args-end \
      env -u KODI_DATA -u KODI_AE_SINK -u KODI_GL_INTERFACE -u KODI_GBM_CONNECTOR -u KODI_GBM_MODE \
      HOME=$TMPDIR/end-home \
      "$TMPDIR/kodi-argv-launcher" -- --mode 1920x1080@60 "my file.mkv"
    grep -F -x '4' "$TMPDIR/stub-args-end"
    grep -F -x '1:--' "$TMPDIR/stub-args-end"
    grep -F -x '2:--mode' "$TMPDIR/stub-args-end"
    grep -F -x '3:1920x1080@60' "$TMPDIR/stub-args-end"
    grep -F -x '4:my file.mkv' "$TMPDIR/stub-args-end"
    if [ -e "$TMPDIR/end-home/.kodi" ]; then
      echo "-- did not stop --mode from writing the profile" >&2
      exit 1
    fi
    printf '%s\n' '#!/bin/sh' "echo x >> '$TMPDIR/exit65.count'" 'exit 65' > "$TMPDIR/exit65"
    chmod 755 "$TMPDIR/exit65"
    sed "s|$out/lib/kodi/kodi-gbm|$TMPDIR/exit65|g" "$out/bin/.kodi-wrapped" > "$TMPDIR/kodi-exit65"
    chmod 755 "$TMPDIR/kodi-exit65"
    rm -f "$TMPDIR/exit65.count"
    set +e
    env -u KODI_DATA -u KODI_GBM_CONNECTOR -u KODI_GBM_MODE -u KODI_AE_SINK -u KODI_GL_INTERFACE \
      HOME=$TMPDIR/exit-home \
      "$TMPDIR/kodi-exit65" >"$TMPDIR/exit65.out" 2>"$TMPDIR/exit65.err"
    ret=$?
    set -e
    if [ "$ret" -ne 65 ]; then
      echo "exit 65 was not bounded (status $ret)" >&2
      cat "$TMPDIR/exit65.err" >&2
      exit 1
    fi
    grep -q 'exited 65' "$TMPDIR/exit65.err"
    if [ "$(wc -l < "$TMPDIR/exit65.count")" -ne 5 ]; then
      echo "exit 65 did not stop after five starts" >&2
      exit 1
    fi
    runHook postInstallCheck
  '';

  passthru = {
    inherit ffmpeg variant;
    pins = {
      kodi = pins.kodiTag;
      ffmpeg = pins.ffmpegVersion;
      libreelec = if request then pins.libreelecRev else null;
      chewitt = if amlogic then pins.chewittRev else null;
    };
  };

  meta = {
    description =
      if vaapi then
        "Kodi ${pins.kodiVersion} GBM player with VAAPI"
      else if request then
        "Kodi ${pins.kodiVersion} GBM player with V4L2 request decode"
      else
        "Kodi ${pins.kodiVersion} GBM player with the Amlogic FFmpeg fork";
    homepage = "https://kodi.tv/";
    license = with lib.licenses; [
      gpl2Plus
      gpl3Plus
    ];
    maintainers = [ ];
    mainProgram = "kodi-gbm";
    inherit platforms;
  };
})
