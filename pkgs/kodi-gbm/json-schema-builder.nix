# Host JsonSchemaBuilder for a cross build.
{
  stdenv,
  cmake,
  version,
  src,
}:

stdenv.mkDerivation {
  pname = "kodi-json-schema-builder";
  inherit version src;

  sourceRoot = "${src.name}/tools/depends/native/JsonSchemaBuilder/src";

  nativeBuildInputs = [ cmake ];

  meta.mainProgram = "JsonSchemaBuilder";
}
