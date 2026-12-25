#!/bin/zsh
# Готовая версия Nook в архиве build/package/Nook-<версия>.zip.
#   scripts/package.sh            для других: без сертификата, в котором видна ваша почта
#   scripts/package.sh --signed   для себя: с сертификатом, разрешения переживут обновление
set -eu
cd "${0:A:h}/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

suffix=""
signing=()
case "${1:-}" in
  "") signing=(CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=) ;;
  --signed) suffix="-signed" ;;
  *) echo "Неизвестный параметр: $1" >&2; exit 2 ;;
esac

fail() { echo "FAIL  $1" >&2; exit 1; }

out=build/package
# Папки с окончанием .noindex Spotlight пропускает, иначе он показывал бы каждую сборку Nook.
derived=build/DerivedData.noindex
stage=build/stage.noindex/Nook
log=build/logs/package.log
rm -rf $stage
mkdir -p $stage $out build/logs

# Без отладочного разрешения get-task-allow и без путей этого Mac внутри программы.
xcodebuild -project Nook.xcodeproj -scheme Nook -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath $derived \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO DEPLOYMENT_POSTPROCESSING=YES STRIP_STYLE=all \
  $signing build >$log 2>&1 || { grep 'error:' $log | head -20; fail "сборка ($log)"; }
echo "OK    сборка"

app=$stage/Nook.app
ditto $derived/Build/Products/Release/Nook.app $app

codesign --verify --deep --strict $app || fail "подпись"
for file in $app $app/Contents/Helpers/*; do
  codesign -dv $file 2>&1 | grep -q 'flags=.*runtime' || fail "нет hardened runtime: $file"
done
[[ -n $suffix ]] || codesign -dvv $app 2>&1 | grep -q '^Signature=adhoc' || fail "в подписи остался сертификат"
codesign -d --entitlements - $app 2>/dev/null | grep -q get-task-allow && fail "осталось get-task-allow"
echo "OK    подпись"

minimum=$(plutil -extract LSMinimumSystemVersion raw $app/Contents/Info.plist)
for file in $app/Contents/MacOS/Nook $app/Contents/Helpers/* $app/Contents/Frameworks/*/MediaRemoteAdapter; do
  [[ " $(lipo -archs $file) " == *" arm64 "* ]] || fail "нет arm64: $file"
  # Xcode 27.3 собирает `>=` и `<=` для Date так, что на macOS до 27.3 они падают.
  xcrun dyld_info -fixups $file | grep -qE '10Foundation4DateV2(ge|le)oi' && fail "сравнение дат >= или <=: $file"
  strings -a $file | grep -q "$HOME" && fail "внутри путь к вашей папке: $file"
done
echo "OK    arm64, macOS $minimum и новее"

cp docs/first-launch.txt "$stage/Как запустить.txt"
version=$(plutil -extract CFBundleShortVersionString raw $app/Contents/Info.plist)
zip=$out/Nook-$version$suffix.zip
rm -f $zip
ditto -c -k --keepParent $stage $zip
echo "OK    $zip, $(du -h $zip | cut -f1 | tr -d ' ')"
