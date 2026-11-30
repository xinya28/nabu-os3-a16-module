#!/system/bin/sh
# 鍦ㄥ紑鍙戞満涓婁氦鍙夌紪璇戝畧鎶よ繘绋嬶紙涓嶆槸璁惧鑴氭湰锛夈€?# 浼樺厛鐢?Android NDK锛涙病鏈?NDK 鏃堕€€鍥?gcc 浜ゅ弶宸ュ叿閾撅紙涓?CI 涓€鑷达級銆?# 鐢ㄦ硶锛欰NDROID_NDK=/path/to/ndk sh tools/build-daemon.sh
#   鎴栵細CROSS=aarch64-linux-gnu-gcc sh tools/build-daemon.sh
set -e
mkdir -p bin

if [ -n "${CROSS:-}" ]; then
    "$CROSS" -O2 -Wall -Wextra -static -o bin/penbtnd src/penbtnd.c
elif [ -n "${ANDROID_NDK:-}" ]; then
    case "$(uname -s)" in
        Linux*)   HOST=linux-x86_64 ;;
        Darwin*)  HOST=darwin-x86_64 ;;
        *)        HOST=windows-x86_64 ;;
    esac
    CC="$ANDROID_NDK/toolchains/llvm/prebuilt/$HOST/bin/aarch64-linux-android21-clang"
    [ -x "$CC" ] || CC="$CC.cmd"
    "$CC" -O2 -Wall -Wextra -static -o bin/penbtnd src/penbtnd.c
else
    echo "璇疯缃?ANDROID_NDK 鎴?CROSS=aarch64-linux-gnu-gcc" >&2
    exit 2
fi
ls -l bin/penbtnd
