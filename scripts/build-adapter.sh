#!/bin/zsh
# Собирает MediaRemoteAdapter.framework и тестовый клиент под arm64 без CMake.
# Использование: build-adapter.sh [папка вывода]
set -eu
root="${0:A:h}/.."
out="${1:-$root/build/adapter}"
mkdir -p "$out"
out="${out:A}"
cd "$root/Vendor/mediaremote-adapter"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

name=MediaRemoteAdapter
framework="$out/$name.framework"
version="$framework/Versions/A"
mkdir -p "$version/Resources"
flags=(-arch arm64 -mmacosx-version-min=14.0 -fobjc-arc -O2)

xcrun clang $flags -fvisibility=default -dynamiclib -Iinclude -Isrc \
  src/adapter/*.m src/private/*.m src/utility/*.m \
  -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -install_name "@rpath/$name.framework/Versions/A/$name" -o "$version/$name"

xcrun clang $flags -Wno-gnu-folding-constant -Isrc/test src/test/*.m \
  -framework Foundation -framework MediaPlayer -o "$out/${name}TestClient"

plutil -create xml1 "$version/Resources/Info.plist"
for pair in CFBundleIdentifier=com.vandenbe.$name CFBundleExecutable=$name \
  CFBundleName=$name CFBundlePackageType=FMWK CFBundleShortVersionString=0.9.1 CFBundleVersion=0.9.1; do
  plutil -insert "${pair%%=*}" -string "${pair#*=}" "$version/Resources/Info.plist"
done
ln -sfn A "$framework/Versions/Current"
ln -sfn "Versions/Current/$name" "$framework/$name"
ln -sfn Versions/Current/Resources "$framework/Resources"
codesign --force --sign "${CODE_SIGN_IDENTITY:--}" "$framework"
echo "$framework"
