# System lzo for the standalone TexturePacker build.
#
# Kodi 22's cmake/modules/FindLzo2.cmake does
# include(cmake/scripts/common/ModuleHelpers.cmake). CMake searches
# CMAKE_MODULE_PATH for that name with an extra ".cmake" suffix, then falls
# back to the current source directory. TexturePacker's source directory is
# not the Kodi tree, so the include fails there. The player links nixpkgs lzo
# and does not build Kodi's internal copy.

find_package(PkgConfig REQUIRED)
pkg_check_modules(PC_LZO2 REQUIRED IMPORTED_TARGET lzo2)

if(NOT APP_NAME_LC)
  set(APP_NAME_LC texturepacker)
endif()

if(NOT TARGET ${APP_NAME_LC}::Lzo2)
  add_library(${APP_NAME_LC}::Lzo2 ALIAS PkgConfig::PC_LZO2)
endif()

include(FindPackageHandleStandardArgs)
find_package_handle_standard_args(
  Lzo2
  REQUIRED_VARS PC_LZO2_LINK_LIBRARIES
  VERSION_VAR PC_LZO2_VERSION
)
