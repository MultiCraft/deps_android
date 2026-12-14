#!/bin/bash -e

# The SDL branch makes libIrrlicht, `irrlicht.sh IrrlichtMt` makes libirrlichtmt for 5.6 and later
BRANCH=${1:-SDL}
case "$BRANCH" in
	IrrlichtMt) NAME=irrlichtmt LIB=libirrlichtmt.a ;;
	*) NAME=irrlicht LIB=libIrrlicht.a ;;
esac

. ./sdk.sh

stamp_check $NAME "$(git_head https://github.com/MoNTE48/Irrlicht $BRANCH)" irrlicht.sh libSDL.sh boringssl.sh && exit 0

mkdir -p output/$NAME/lib/$TARGET_ABI
mkdir -p deps; cd deps

fetch_git $NAME-src https://github.com/MoNTE48/Irrlicht $BRANCH --depth 1

cd $NAME-src/source/Irrlicht/Android-SDL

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
rm -rf ../../../../../output/$NAME/include
cp -r ../../../include ../../../../../output/$NAME/include
# update lib
rm -rf ../../../../../output/$NAME/lib/$TARGET_ABI/$LIB
cp ../../../lib/Android-SDL/${ANDROID_ABI%% *}/libIrrlicht.a ../../../../../output/$NAME/lib/$TARGET_ABI/$LIB
# update shaders
rm -rf ../../../../../output/$NAME/shaders
cp -r ../../../media/Shaders ../../../../../output/$NAME/shaders

echo "Irrlicht build successful"

stamp_write
