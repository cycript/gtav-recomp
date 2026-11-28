#!/bin/sh
# The iPhone shell (the packages' ios/ folder): the SDK runtime and gtav for iOS 17 / A14+ without
# game code, then tools/ios/make_shell.sh. Used by tools/release/build_release_macos.sh (IOS_SHELL=1)
# and the GitHub macOS runner (.github/workflows/ios-shell.yml). Needs Xcode, CMake, Ninja, Python 3,
# the patched SDK tree in rexglue-sdk/ and MOLTENVK_FW (see make_shell.sh).
#   tools/ios/build_shell.sh BUILD_DIR    -> BUILD_DIR/ios-shell-app
# An installed iOS SDK runtime (rexglue-sdk/out/install/ios-rel) is reused: delete it after a patch change.
set -eu
R=$(cd "$(dirname "$0")/../.." && pwd)
B=$1
J=${JOBS:-3}
IOS="-DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphoneos -DCMAKE_OSX_ARCHITECTURES=arm64
     -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++"
FI="-mcpu=apple-a14 -ffile-prefix-map=$R=."
ISDK=$R/rexglue-sdk/out/install/ios-rel
if [ ! -f "$ISDK/lib/librexruntime.dylib" ]; then
  (cd "$R/rexglue-sdk" &&
    cmake -S . -B out/build/ios-rel -G Ninja $IOS "-DCMAKE_C_FLAGS=$FI" "-DCMAKE_CXX_FLAGS=$FI" \
      -DCMAKE_CXX_STANDARD=23 -DREXGLUE_ENABLE_TRACY=OFF -DREXGLUE_BUILD_TESTS=OFF -DCMAKE_INSTALL_PREFIX="$ISDK" &&
    cmake --build out/build/ios-rel -j "$J" &&
    cmake --install out/build/ios-rel)
fi
# The install registers itself as a CMake package: a Mac configure could pick up the iOS SDK.
grep -l "ios-rel" "$HOME"/.cmake/packages/rexglue/* 2>/dev/null | xargs rm -f
rm -rf "$B/ios-shell"
cmake -S "$R/gtav" -B "$B/ios-shell" -G Ninja $IOS "-DCMAKE_CXX_FLAGS=$FI" -DCMAKE_PREFIX_PATH="$ISDK" \
  -DCMAKE_FIND_ROOT_PATH="$ISDK" -DGTAV_GAME_DLL=ON
cmake --build "$B/ios-shell" -j "$J"
GTAV_SHELL="$B/ios-shell/gtav_fast.app/gtav_fast" GTAV_IOS_SDK="$ISDK" "$R/tools/ios/make_shell.sh" "$B/ios-shell-app"
