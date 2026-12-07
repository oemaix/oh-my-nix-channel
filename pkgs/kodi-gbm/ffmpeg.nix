# FFmpeg closed over by the Kodi GBM players. One variant per output:
# the request patches and the Amlogic fork cannot share a build.
{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitHub,
  fetchgit,
  pkg-config,
  nasm,
  zlib,
  bzip2,
  openssl,
  libxml2,
  dav1d,
  libdrm,
  udev,
  libva,
  removeReferencesTo,
  buildPackages,
  variant,
}:

let
  pins = import ./pins.nix;

  stockSrc = fetchurl {
    url = pins.ffmpegUrl;
    hash = pins.ffmpegHash;
  };

  chewittSrc = fetchFromGitHub {
    owner = "chewitt";
    repo = "FFmpeg";
    rev = pins.chewittRev;
    hash = pins.chewittHash;
  };

  # Patches from the LibreELEC commit pinned in pins.nix. rootDir makes the
  # patch directory itself the store root.
  libreelecPatches = fetchgit {
    url = "https://github.com/LibreELEC/LibreELEC.tv.git";
    rev = pins.libreelecRev;
    hash = pins.libreelecHash;
    fetchSubmodules = false;
    rootDir = "packages/multimedia/ffmpeg/patches";
  };

  request = variant == "request";
  amlogic = variant == "amlogic";
  vaapi = variant == "vaapi";

  # v4l2-request carries the Pi HEVC SAND/COL128 formats used by mainline
  # rpivid and the stateless hwaccels used by mainline rkvdec. v4l2-drmprime
  # is the stateful mem2mem DRM_PRIME export LibreELEC stacks on top of that
  # series for RK3399; the same export is what the Pi's stateful H.264 codec
  # needs. The downstream LibreELEC rpi patch is a different tree and is not
  # applied. libreelec/0001 keeps dav1d's get_format callback so a missing
  # decoder node falls back to software instead of stalling.
  requestPatches = [
    "${libreelecPatches}/libreelec/0001-libreelec.patch"
    "${libreelecPatches}/v4l2-request/0001-v4l2-request.patch"
    "${libreelecPatches}/v4l2-request/0002-v4l2-request-vc1.patch"
    "${libreelecPatches}/v4l2-request/0003-vc1-mpeg12-backports.patch"
    "${libreelecPatches}/v4l2-drmprime/0001-v4l2-drmprime.patch"
  ];
in

assert lib.elem variant [
  "vaapi"
  "request"
  "amlogic"
];

stdenv.mkDerivation (finalAttrs: {
  pname = "ffmpeg-kodi-gbm-${variant}";
  version = pins.ffmpegVersion;

  src = if amlogic then chewittSrc else stockSrc;

  patches = lib.optionals request requestPatches;

  # GNU patch's default fuzz is required: the LibreELEC series is carried
  # against this tarball with a few lines of context drift.
  patchFlags = [ "-p1" ];

  postPatch = ''
    if [ ! -f RELEASE ]; then
      echo "${pins.ffmpegVersion}" > RELEASE
    fi
  ''
  + lib.optionalString request ''
    # The Pi column formats are compiled only when the kernel headers define
    # the macros. Insert the Raspberry Pi fourccs when they are missing.
    awk '
      !done && /#include <linux\/videodev2.h>/ {
        print
        while ((getline line < insert) > 0) print line
        close(insert)
        done = 1
        next
      }
      { print }
    ' insert=${./pi-hevc-fmts.h} libavutil/hwcontext_v4l2request.h > hwcontext_v4l2request.h.new
    mv hwcontext_v4l2request.h.new libavutil/hwcontext_v4l2request.h
    if ! grep -q "v4l2_fourcc('N', 'c', '1', '2')" libavutil/hwcontext_v4l2request.h; then
      echo "Pi HEVC formats were not inserted" >&2
      exit 1
    fi
  '';

  configurePlatforms = [ ];
  setOutputFlags = false;

  configureFlags = [
    "--prefix=${placeholder "out"}"
    "--target-os=${stdenv.hostPlatform.parsed.kernel.name}"
    "--arch=${stdenv.hostPlatform.parsed.cpu.name}"
    "--pkg-config=${buildPackages.pkg-config.targetPrefix}pkg-config"
    "--disable-static"
    "--enable-shared"
    "--enable-gpl"
    "--enable-version3"
    "--enable-pic"
    "--disable-doc"
    "--disable-ffplay"
    "--enable-ffmpeg"
    "--enable-ffprobe"
    "--enable-avcodec"
    "--enable-avformat"
    "--enable-avutil"
    "--enable-swscale"
    "--enable-swresample"
    "--enable-avfilter"
    "--enable-network"
    "--enable-pthreads"
    "--enable-runtime-cpudetect"
    "--disable-gnutls"
    "--enable-openssl"
    "--enable-zlib"
    "--enable-bzlib"
    "--enable-libxml2"
    "--enable-libdav1d"
    "--enable-libdrm"
    "--disable-xlib"
    "--disable-vdpau"
    "--disable-vulkan"
  ]
  ++ lib.optionals vaapi [
    "--enable-vaapi"
    "--disable-v4l2-m2m"
  ]
  # These are autodetect features. --enable requests them, so configure
  # stops if libdrm, libudev, or the V4L2 headers are missing. The help
  # text only prints the --disable form.
  ++ lib.optionals (request || amlogic) [
    "--enable-v4l2-m2m"
    "--enable-v4l2-request"
    "--enable-libudev"
    "--disable-vaapi"
  ]
  ++ lib.optionals (stdenv.hostPlatform != stdenv.buildPlatform) [
    "--enable-cross-compile"
    "--cross-prefix=${stdenv.cc.targetPrefix}"
    "--host-cc=${buildPackages.stdenv.cc}/bin/cc"
  ];

  # --host-cc embeds the build compiler's store path into config.h.
  postConfigure = ''
    ${lib.optionalString (stdenv.hostPlatform != stdenv.buildPlatform) ''
      remove-references-to -t ${buildPackages.stdenv.cc} config.h
    ''}
    # grep -q on a pipe trips pipefail: grep exits before cat finishes.
    cat config.h config_components.h > config-defines.txt
    ${lib.optionalString (request || amlogic) ''
      for sym in CONFIG_V4L2_REQUEST CONFIG_V4L2_M2M CONFIG_LIBDRM CONFIG_LIBUDEV; do
        if ! grep -q "#define $sym 1" config-defines.txt; then
          echo "FFmpeg did not enable $sym" >&2
          exit 1
        fi
      done
    ''}
    ${lib.optionalString vaapi ''
      if ! grep -q '#define CONFIG_VAAPI 1' config-defines.txt; then
        echo "FFmpeg did not enable VAAPI" >&2
        exit 1
      fi
      if grep -q '#define CONFIG_V4L2_REQUEST 1' config-defines.txt; then
        echo "VAAPI FFmpeg must not enable the V4L2 request API" >&2
        exit 1
      fi
    ''}
  '';

  nativeBuildInputs = [
    pkg-config
    removeReferencesTo
  ]
  ++ lib.optionals stdenv.hostPlatform.isx86 [ nasm ];

  buildInputs = [
    zlib
    bzip2
    openssl
    libxml2
    dav1d
    libdrm
  ]
  ++ lib.optionals (request || amlogic) [ udev ]
  ++ lib.optionals vaapi [ libva ];

  strictDeps = true;
  enableParallelBuilding = true;

  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;

  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/ffmpeg" -version > "$TMPDIR/ffmpeg-version"
    grep -q '${pins.ffmpegVersion}' "$TMPDIR/ffmpeg-version"
    "$out/bin/ffmpeg" -hide_banner -buildconf > "$TMPDIR/ffmpeg-buildconf"
    ${lib.optionalString vaapi ''
      grep -q -- '--enable-vaapi' "$TMPDIR/ffmpeg-buildconf"
      if grep -q -- '--enable-v4l2-request' "$TMPDIR/ffmpeg-buildconf"; then
        echo "VAAPI FFmpeg must not enable the V4L2 request API" >&2
        exit 1
      fi
    ''}
    ${lib.optionalString (request || amlogic) ''
      grep -q -- '--enable-v4l2-request' "$TMPDIR/ffmpeg-buildconf"
      grep -q -- '--enable-libudev' "$TMPDIR/ffmpeg-buildconf"
      grep -q -- '--enable-libdrm' "$TMPDIR/ffmpeg-buildconf"
      grep -q -- '--enable-v4l2-m2m' "$TMPDIR/ffmpeg-buildconf"
      if grep -q -- '--enable-vaapi' "$TMPDIR/ffmpeg-buildconf"; then
        echo "this FFmpeg variant must not enable VAAPI" >&2
        exit 1
      fi
      "$out/bin/ffmpeg" -hide_banner -decoders > "$TMPDIR/ffmpeg-decoders"
      grep -q h264_v4l2m2m "$TMPDIR/ffmpeg-decoders"
    ''}
    ${lib.optionalString request ''
      # The column-format fourccs are data, not strings. Little-endian they
      # read as Nc12 and Nc30 inside libavutil.
      if ! grep -a -q Nc12 "$out"/lib/libavutil.so*; then
        echo "Pi HEVC NV12MT_COL128 mapping was not compiled" >&2
        exit 1
      fi
      if ! grep -a -q Nc30 "$out"/lib/libavutil.so*; then
        echo "Pi HEVC NV12MT_10_COL128 mapping was not compiled" >&2
        exit 1
      fi
    ''}
    runHook postInstallCheck
  '';

  passthru = {
    inherit variant;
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
        "FFmpeg ${pins.ffmpegVersion} with VAAPI for Kodi GBM"
      else if request then
        "FFmpeg ${pins.ffmpegVersion} with LibreELEC's V4L2 request patches"
      else
        "chewitt FFmpeg fork used by LibreELEC for Amlogic";
    homepage = if amlogic then "https://github.com/chewitt/FFmpeg" else "https://ffmpeg.org/";
    license = with lib.licenses; [
      gpl2Plus
      gpl3Plus
      lgpl21Plus
      lgpl3Plus
    ];
    maintainers = [ ];
    mainProgram = "ffmpeg";
    platforms = lib.platforms.linux;
  };
})
