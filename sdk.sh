#!/bin/bash -e

export ARCH="$(grep '^arch' local.properties | sed 's/^.*=[[:space:]]*//')"

if [ -z "$ARCH" ];
then
	echo "Please specify ARCH using Start.sh"
	exit 1
fi

export ANDROID_NDK="$(grep '^ndk\.dir' local.properties | sed 's/^.*=[[:space:]]*//')"

if [ ! -d "$ANDROID_NDK" ];
then
	echo "Please specify NDK path using Start.sh"
	exit 1
fi

case "$ARCH" in
	"armv7")
		### toolchain config for ARMv7
		export TARGET_ABI=armeabi-v7a
		export TARGET_NAME=android-arm
		export ANDROID_ABI="$TARGET_ABI with NEON"
		export TARGET=armv7a-linux-androideabi ;;
	"armv7ve")
		### ARMv7 with the hardware divide, which Cortex-A9 and older lack, in a folder of its own
		export TARGET_ABI=armeabi-v7a-ve
		export TARGET_NAME=android-arm
		export ANDROID_ABI="armeabi-v7a with NEON"
		export TARGET=armv7a-linux-androideabi ;;
	"arm64")
		### toolchain config for ARM64
		export TARGET_ABI=arm64-v8a
		export TARGET_NAME=android-arm64
		export ANDROID_ABI=$TARGET_ABI
		export TARGET=aarch64-linux-android ;;
	"x86_64")
		### toolchain config for x86_64
		export TARGET_ABI=x86_64
		export TARGET_NAME=android-x86_64
		export ANDROID_ABI=$TARGET_ABI
		export TARGET=x86_64-linux-android ;;
	*)
		echo "Don't ask to use $ARCH"
		exit 1 ;;
esac

export API=23
export CFLAGS="-Ofast -flto -fPIC -fvisibility=hidden -ffunction-sections -fdata-sections -D__ANDROID_MIN_SDK_VERSION__=$API -D__FILE__=__FILE_NAME__ -Wno-deprecated-ofast -Wno-builtin-macro-redefined"
export CFLAGS_NO_FAST="-O3 -fPIC -D__ANDROID_MIN_SDK_VERSION__=$API"
# Thumb-2, which CMake and ndk-build pick on their own, but configure and plain $CC do not
if [ "$ARCH" = armv7 ] || [ "$ARCH" = armv7ve ]; then
	CFLAGS="$CFLAGS -mthumb"
fi
# Not in CFLAGS_NO_FAST: LuaJIT gives them to its host compiler too
if [ "$ARCH" = armv7ve ]; then
	CFLAGS="$CFLAGS -march=armv7ve"
fi
export CXXFLAGS="$CFLAGS -fvisibility-inlines-hidden -fexceptions -frtti"
export NATIVE_API_LEVEL="android-$API"

echo "Configured for $TARGET_ABI"

case "$OSTYPE" in
	linux*)
		export TOOLCHAIN=$ANDROID_NDK/toolchains/llvm/prebuilt/linux-x86_64
		echo "Configured for Linux" ;;
	darwin*)
		export TOOLCHAIN=$ANDROID_NDK/toolchains/llvm/prebuilt/darwin-x86_64
		export MACOSX_DEPLOYMENT_TARGET=11.0
		echo "Configured for Mac OS" ;;
	*)
		echo "Just use right OS instead $OSTYPE"
		exit 1 ;;
esac

export CC=$TOOLCHAIN/bin/$TARGET$API-clang
export CXX=$TOOLCHAIN/bin/$TARGET$API-clang++
export AR=$TOOLCHAIN/bin/llvm-ar
#export LD=$TOOLCHAIN/bin/ld
export RANLIB=$TOOLCHAIN/bin/llvm-ranlib
export STRIP=$TOOLCHAIN/bin/llvm-strip

export ANDR_ROOT=$(pwd)
export OUTPUT_PATH="$ANDR_ROOT/output"

fetch_git() {
	local dest=$1 url=$2 branch=$3; shift 3
	local args=()

	if [ ! -d "$dest" ]; then
		[ -n "$branch" ] && args+=(-b "$branch")
		git clone "${args[@]}" "$@" "$url" "$dest"
		return
	fi

	git -C "$dest" fetch --depth 1 origin "${branch:-HEAD}"
	git -C "$dest" reset --hard FETCH_HEAD
	git -C "$dest" clean -xdff
}

# A library is rebuilt only when its revision, its own recipe, sdk.sh, the NDK or a recipe it needs changes
# stamp_check <name> <revision> <recipe>...
stamp_check() {
	local inputs=("$ANDR_ROOT/sdk.sh" "$ANDROID_NDK/source.properties") recipe
	for recipe in "${@:3}"; do inputs+=("$ANDR_ROOT/$recipe"); done

	STAMP="$ANDR_ROOT/stamps/$1-$TARGET_ABI"
	STAMP_TOKEN="$2 $(cat "${inputs[@]}" | shasum | cut -c1-16)"

	if [ "$(cat "$STAMP" 2>/dev/null)" = "$STAMP_TOKEN" ]; then
		echo "$1 is up to date"
		return 0
	fi
	return 1
}

stamp_write() {
	mkdir -p "$ANDR_ROOT/stamps"
	echo "$STAMP_TOKEN" > "$STAMP"
}

# The commit a moving branch points at, so the stamp follows upstream
git_head() {
	git ls-remote "$1" "${2:-HEAD}" | head -1 | cut -f1
}
