#!/usr/bin/env bash
# Dependency-light Linux build (JDK 17+, curl, zip/unzip). Does not contact ALS.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT="${1:-$ROOT/build/outputs/apk/debug/Krispy-Android.apk}"
[[ "$OUTPUT" = /* ]] || OUTPUT="$PWD/$OUTPUT"
SDK_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
CACHE="${KRISPY_SDK_CACHE:-${WINGMAN_SDK_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/wingman-android}}"
mkdir -p "$CACHE" "$(dirname -- "$OUTPUT")"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

if [[ -n "${JAVA_HOME:-}" ]]; then
    JAVA="$JAVA_HOME/bin/java"
    JAVAC="$JAVA_HOME/bin/javac"
    KEYTOOL="$JAVA_HOME/bin/keytool"
else
    JAVA=java
    JAVAC=javac
    KEYTOOL=keytool
fi
command -v "$JAVAC" >/dev/null || { echo "A JDK (not JRE) 17+ is required." >&2; exit 1; }

download() {
    local name="$1" digest="$2"
    if ! (cd "$CACHE" && printf '%s  %s\n' "$digest" "$name" | sha256sum --status -c -); then
        rm -f -- "$CACHE/$name.partial"
        curl --fail --silent --show-error --location --retry 3 \
            "https://dl.google.com/android/repository/$name" -o "$CACHE/$name.partial"
        (cd "$CACHE" && printf '%s  %s\n' "$digest" "$name.partial" | sha256sum -c -)
        mv -- "$CACHE/$name.partial" "$CACHE/$name"
    fi
}

PLATFORM=""
TOOLS=""
if [[ -n "$SDK_HOME" ]]; then
    for p in "$SDK_HOME/platforms/android-37.0" "$SDK_HOME/platforms/android-37"; do
        if [[ -f "$p/android.jar" ]]; then PLATFORM="$p/android.jar"; break; fi
    done
    for t in "$SDK_HOME/build-tools/37.0.0" "$SDK_HOME/build-tools/36.0.0"; do
        if [[ -x "$t/aapt2" && -x "$t/zipalign" && -f "$t/lib/d8.jar" && -f "$t/lib/apksigner.jar" ]]; then
            TOOLS="$t"; break
        fi
    done
fi
if [[ -z "$PLATFORM" ]]; then
    download platform-37.0_r02.zip 840b23e827f96e64aea4c89a1194aac3dc5f6bad37edb231c5c795d890330e8d
    unzip -qo "$CACHE/platform-37.0_r02.zip" -d "$CACHE/platform"
    PLATFORM="$CACHE/platform/android-37.0/android.jar"
fi
if [[ -z "$TOOLS" ]]; then
    download build-tools_r37_linux.zip 01af179347cbcd9c208b7f8171f7b21f6dd1d2f85bcd15e88caa51d5d7b86060
    unzip -qo "$CACHE/build-tools_r37_linux.zip" -d "$CACHE/build-tools"
    TOOLS="$CACHE/build-tools/android-37.0"
fi

cd "$ROOT"
SRC=app/src/main
mkdir -p "$TMP"/{java,classes,dex}
sed 's/^<manifest /<manifest package="com.kinkywonder.wingman" /' "$SRC/AndroidManifest.xml" >"$TMP/AndroidManifest.xml"
"$TOOLS/aapt2" compile --dir "$SRC/res" -o "$TMP/res.zip"
"$TOOLS/aapt2" link -I "$PLATFORM" --manifest "$TMP/AndroidManifest.xml" \
    --min-sdk-version 26 --target-sdk-version 37 --version-code 2 --version-name 1.0.1 \
    --java "$TMP/java" -A ../assets -o "$TMP/resources.apk" "$TMP/res.zip"
mapfile -d '' SOURCES < <(find "$SRC/java" "$TMP/java" -name '*.java' -print0)
"$JAVAC" --release 17 -proc:none -cp "$PLATFORM" -d "$TMP/classes" "${SOURCES[@]}"
(cd "$TMP/classes"; zip -qr "$TMP/classes.jar" .)
"$JAVA" -cp "$TOOLS/lib/d8.jar" com.android.tools.r8.D8 --min-api 26 \
    --lib "$PLATFORM" --output "$TMP/dex" "$TMP/classes.jar"
(cd "$TMP/dex"; zip -q "$TMP/resources.apk" ./*.dex)
"$TOOLS/zipalign" -f -p 4 "$TMP/resources.apk" "$TMP/aligned.apk"

# Use your own existing Android debug keystore here if you need to install over
# a previous build signed with the same key. Never commit the keystore.
KEYSTORE="${KRISPY_DEBUG_KEYSTORE:-${WINGMAN_DEBUG_KEYSTORE:-$CACHE/debug.keystore}}"
if [[ ! -f "$KEYSTORE" ]]; then
    mkdir -p "$(dirname -- "$KEYSTORE")"
    "$KEYTOOL" -genkeypair -keystore "$KEYSTORE" -storepass android -alias androiddebugkey \
        -keypass android -dname "CN=Android Debug,O=Android,C=US" -keyalg RSA -keysize 2048 -validity 10000
    chmod 600 "$KEYSTORE"
fi
"$JAVA" -jar "$TOOLS/lib/apksigner.jar" sign --ks "$KEYSTORE" --ks-pass pass:android \
    --ks-key-alias androiddebugkey --key-pass pass:android --out "$OUTPUT" "$TMP/aligned.apk"
"$JAVA" -jar "$TOOLS/lib/apksigner.jar" verify --verbose "$OUTPUT"
printf 'APK: %s\n' "$OUTPUT"
