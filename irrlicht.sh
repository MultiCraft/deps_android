#!/bin/bash -e

BRANCH=IrrlichtMt

. ./sdk.sh

stamp_check irrlichtmt "$(git_head https://github.com/MoNTE48/Irrlicht $BRANCH)" irrlicht.sh libSDL.sh boringssl.sh && exit 0

mkdir -p output/irrlichtmt/lib/$TARGET_ABI
mkdir -p deps; cd deps

fetch_git irrlichtmt-src https://github.com/MoNTE48/Irrlicht $BRANCH --depth 1

cd irrlichtmt-src/source/Irrlicht/Android-SDL

export SDL_PATH="$OUTPUT_PATH/libSDL/"
# No JPEG writer: the game takes no screenshots on Android
$ANDROID_NDK/ndk-build -j \
	NDEBUG=1 \
	LOCAL_CPP_FEATURES="rtti exceptions" \
	APP_ABI="${ANDROID_ABI%% *}" \
	APP_PLATFORM=android-"$API" \
	APP_CFLAGS="$CFLAGS -DNO_IRR_COMPILE_WITH_JPG_WRITER_ -I$OUTPUT_PATH/boringssl/include" \
	APP_CXXFLAGS="$CXXFLAGS -std=gnu++17" \
	APP_CPPFLAGS="$APP_CXXFLAGS -I$OUTPUT_PATH/libjpeg/include" \
	APP_STL="c++_static"

# update headers
rm -rf ../../../../../output/irrlichtmt/include
cp -r ../../../include ../../../../../output/irrlichtmt/include
# update lib
rm -rf ../../../../../output/irrlichtmt/lib/$TARGET_ABI/libirrlichtmt.a
cp ../../../lib/Android-SDL/${ANDROID_ABI%% *}/libIrrlicht.a ../../../../../output/irrlichtmt/lib/$TARGET_ABI/libirrlichtmt.a
# update shaders
rm -rf ../../../../../output/irrlichtmt/shaders
cp -r ../../../media/Shaders ../../../../../output/irrlichtmt/shaders

echo "Irrlicht build successful"

stamp_write
