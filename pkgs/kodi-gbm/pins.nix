# Pins for the Kodi 22 GBM players.
#
# Kodi 22 "Piers" has no final tag yet. 22.0rc2-Piers (12 November 2026) is the
# newest release candidate and the tag Kodi's own depends build links to
# FFmpeg 9.0.2. A later RC or the final 22.0 tag replaces kodiTag.
#
# LibreELEC moved its stock FFmpeg tarball to 9.0.3 on 30 November 2026
# (commit b841972) without changing the v4l2-request series in that commit.
# libreelecRev is the parent, the last tree whose ffmpeg package is still
# 9.0.2, so the request patches apply to this tarball.
#
# The Amlogic ffmpeg is chewitt's armsoc-9.0.2 branch at the commit LibreELEC
# checks out for the Amlogic project. That commit is the same in the 9.0.2
# tree and on LibreELEC master.
{
  kodiTag = "22.0rc2-Piers";
  kodiVersion = "22.0rc2";
  kodiHash = "sha256-Y5oJ7QMp6n2y4IxtTxgWO1Zgmcd+1B+4mNtRPODPwkk=";

  ffmpegVersion = "9.0.2";
  ffmpegUrl = "https://ffmpeg.org/releases/ffmpeg-9.0.2.tar.xz";
  ffmpegHash = "sha256-jDhQKD6yX6AmSCB4oEBR4L4XNHsJ74GghJvsFaluAC4=";

  # LibreELEC/LibreELEC.tv @ 91d852da — ffmpeg package still at 9.0.2.
  libreelecRev = "91d852da9f4331ff0c47e182dc6b44f7477c2f0a";
  libreelecHash = "sha256-lvlWXsoq7tPioakY2OlH7odlHvUfOPiD8jEwW1DjgGI=";

  # chewitt/FFmpeg armsoc-9.0.2 @ ad8c2e36.
  chewittRev = "ad8c2e36ee2d5a30442f6e4ca0e82df2622f8958";
  chewittHash = "sha256-xVeO6y532qqvNziDcrdpetU0Cytd0a9Jq8NGtYpr7ec=";

  # Tarballs Kodi 22 builds internally. The hashes are the Nix hashes of the
  # files whose SHA-512 matches tools/depends/target/*/ *-VERSION.
  crossguidUrl = "https://mirrors.kodi.tv/build-deps/sources/crossguid-ca1bf4b810e2d188d04cb6286f957008ee1b7681.tar.gz";
  crossguidHash = "sha256-a+J+CzpJB/DNPPrewlXuG5JVaeG9BuZ6TS9CZymbacQ=";
  libdvdcssUrl = "https://mirrors.kodi.tv/build-deps/sources/libdvdcss-1.5.0.tar.bz2";
  libdvdcssHash = "sha256-8gSp2KyKhBQJXVVjc+Wvm5W7fMcr8UZ9k2pIyWHoxHQ=";
  libdvdreadUrl = "https://mirrors.kodi.tv/build-deps/sources/libdvdread-7.0.1.tar.bz2";
  libdvdreadHash = "sha256-tp902c7qHtFztXneupn2acLLQvP9BtfSOzP/IiqmN2M=";
  libdvdnavUrl = "https://mirrors.kodi.tv/build-deps/sources/libdvdnav-7.0.0.tar.bz2";
  libdvdnavHash = "sha256-E2PN+vbpLAtXRXkpm1SA9YZ/symJRRRooo8/QC7Eh4c=";

  # nixpkgs swig is 4.4. Kodi 22's Python bindings require 4.5.0.
  swigUrl = "https://mirrors.kodi.tv/build-deps/sources/swig-4.5.0.tar.gz";
  swigHash = "sha256-Iq4OiH+MyoAxoyXGfQBSB2UyALQOce2z+IeA4o5H0P8=";
}
