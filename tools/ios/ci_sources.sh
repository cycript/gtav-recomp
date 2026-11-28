#!/bin/sh
# What tools/ios/build_shell.sh needs on a Mac without the SDK trees (GitHub's macOS runners):
# - rexglue-sdk/, thirdparty/plume, thirdparty/XenosRecomp from the v0.5.0 source archive (the
#   release's exact commits, every submodule), with this repo's *.patch files applied;
# - MoltenVK and the reference ios/ folder from the v0.5.0 Mac package (the MoltenVK the released
#   shell ships): CI/moltenvk/MoltenVK (MOLTENVK_FW=CI/moltenvk) and CI/upstream-ios.
#   tools/ios/ci_sources.sh CI_DIR
set -eu
R=$(cd "$(dirname "$0")/../.." && pwd)
CI=$1
REL=https://github.com/andrewnakas/gtav-recomp/releases/download/v0.5.0
mkdir -p "$CI"
fetch() {  # fetch FILE SHA256: download into CI/ once, always verified
  [ -f "$CI/$1" ] || curl -fsSL -o "$CI/$1" "$REL/$1"
  echo "$2  $CI/$1" | shasum -a 256 -c -
}
fetch gtav-recomp-src-v0.5.0.tar.xz 5148dfbfbfdef2740dd7723980e056309f332d74dac5ab20b6f60c96fe1d15e0
fetch gtav-recomp-macos-arm64.zip 1af843a4f5ac5cab9d50181ba98414534d9b9c5548bfb63fd8e26468476f2cd6

rm -rf "$CI/src" "$CI/mac" "$R/rexglue-sdk" "$R/thirdparty/plume" "$R/thirdparty/XenosRecomp"
mkdir -p "$CI/src" "$CI/mac" "$R/thirdparty"
tar -xJf "$CI/gtav-recomp-src-v0.5.0.tar.xz" -C "$CI/src"
TOP=$(dirname "$(find "$CI/src" -maxdepth 2 -type d -name rexglue-sdk | head -1)")
mv "$TOP/rexglue-sdk" "$R/rexglue-sdk"
mv "$TOP/plume" "$R/thirdparty/plume"
mv "$TOP/XenosRecomp" "$R/thirdparty/XenosRecomp"
find "$R/rexglue-sdk" "$R/thirdparty" -name '._*' -delete  # AppleDouble files from the packer's Mac
# The archive comes from `git archive`: the SDK's CMake wants every submodule to have a .git.
for repo in "$R/rexglue-sdk" "$R/thirdparty/plume" "$R/thirdparty/XenosRecomp"; do
  [ -f "$repo/.gitmodules" ] || continue
  sed -n 's/^[[:space:]]*path = //p' "$repo/.gitmodules" | while read -r path; do
    if [ -d "$repo/$path" ]; then mkdir -p "$repo/$path/.git"; fi
  done
done
cd "$R"
# The SDK patch's submodule lines only mark sdl3 and FFmpeg dirty: their own patches follow.
git apply --directory=rexglue-sdk --exclude=rexglue-sdk/thirdparty/FFmpeg --exclude=rexglue-sdk/thirdparty/sdl3 \
  rexglue-sdk-gtav-linux.patch
git apply --directory=rexglue-sdk/thirdparty/sdl3 sdl3-gtav.patch
git apply --directory=rexglue-sdk/thirdparty/FFmpeg ffmpeg-gtav.patch
git apply --directory=thirdparty/plume plume-gtav.patch
git apply --directory=thirdparty/XenosRecomp xenosrecomp-gtav.patch

unzip -q "$CI/gtav-recomp-macos-arm64.zip" '*/ios/*' -d "$CI/mac"
UPSTREAM_IOS=$(dirname "$(find "$CI/mac" -type d -path '*/ios/GTAV.app' | head -1)")
rm -rf "$CI/upstream-ios" "$CI/moltenvk"
mv "$UPSTREAM_IOS" "$CI/upstream-ios"
mkdir -p "$CI/moltenvk"
cp "$CI/upstream-ios/GTAV.app/libMoltenVK.dylib" "$CI/moltenvk/MoltenVK"
echo "sources ready; MOLTENVK_FW=$CI/moltenvk"
