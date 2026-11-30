#!/system/bin/sh
# 在开发机上交叉编译守护进程（不是设备脚本）。
# 用法：ANDROID_NDK=/path/to/ndk sh tools/build-daemon.sh
set -e
NDK="${ANDROID_NDK:?请设置 ANDROID_NDK 指向 NDK 根目录}"
case "$(uname -s)" in
    Linux*)   HOST=linux-x86_64 ;;
    Darwin*)  HOST=darwin-x86_64 ;;
    *)        HOST=windows-x86_64 ;;
esac
CC="$NDK/toolchains/llvm/prebuilt/$HOST/bin/aarch64-linux-android21-clang"
[ -x "$CC" ] || CC="$CC.cmd"
"$CC" -O2 -Wall -Wextra -static -o bin/penbtnd src/penbtnd.c
ls -l bin/penbtnd
