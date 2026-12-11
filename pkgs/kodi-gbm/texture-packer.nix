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

  # Kodi 22's FindLzo2 includes cmake/scripts/common/ModuleHelpers.cmake.
  # Putting the Kodi root on CMAKE_MODULE_PATH does not resolve that include:
  # CMake looks up a module path entry as <name>.cmake, so the search becomes
  # ModuleHelpers.cmake.cmake and then falls back to TexturePacker's source
  # directory. Load a find module that uses nixpkgs lzo instead.
  preConfigure = ''
    moduleDir=$TMPDIR/kodi-texture-packer-cmake
    mkdir -p "$moduleDir"
    cp ${./texture-packer-FindLzo2.cmake} "$moduleDir/FindLzo2.cmake"
    cmakeFlagsArray+=(
      -DKODI_SOURCE_DIR=$src
      -DCMAKE_MODULE_PATH="$moduleDir"
    )
  '';

  meta.mainProgram = "TexturePacker";
}
