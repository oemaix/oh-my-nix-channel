# Host TexturePacker for a cross build. The target build cannot run the
# packer it would compile itself.
{
  stdenv,
  cmake,
  pkg-config,
  giflib,
  libjpeg,
  libpng,
  lzo,
  zlib,
  version,
  src,
}:

stdenv.mkDerivation {
  pname = "kodi-texture-packer";
  inherit version src;

  sourceRoot = "${src.name}/tools/depends/native/TexturePacker/src";

  nativeBuildInputs = [
    cmake
    pkg-config
  ];

  buildInputs = [
    giflib
    libjpeg
    libpng
    lzo
    zlib
  ];

  env.NIX_CFLAGS_COMPILE = "-DTARGET_POSIX";

  preConfigure = ''
    cmakeFlagsArray+=(-DKODI_SOURCE_DIR=$src -DCMAKE_MODULE_PATH=$src/cmake/modules)
  '';

  meta.mainProgram = "TexturePacker";
}
