# Host SWIG 4.5.0. Kodi 22's Python bindings refuse anything older, and the
# in-tree copy is a native tool that still inherits the target toolchain
# when Nix is cross-compiling. Build it for the build platform instead.
{
  stdenv,
  fetchurl,
  bison,
  pcre2,
}:

let
  pins = import ./pins.nix;
in

stdenv.mkDerivation {
  pname = "swig";
  version = "4.5.0";

  src = fetchurl {
    url = pins.swigUrl;
    hash = pins.swigHash;
  };

  strictDeps = true;

  nativeBuildInputs = [
    bison
    pcre2
  ];

  buildInputs = [ pcre2 ];

  configureFlags = [ "--without-tcl" ];

  enableParallelBuilding = true;

  meta.mainProgram = "swig";
}
