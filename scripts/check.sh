#!/bin/zsh
# Тесты NookCore и сборка приложения. Идут параллельно, ошибка в одном не прячет другое.
set -u
cd "${0:A:h}/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p build/logs

swift test --package-path NookCore >build/logs/test.log 2>&1 &
test_pid=$!
# Папки с окончанием .noindex Spotlight пропускает, иначе он показывал бы каждую сборку Nook.
xcodebuild -project Nook.xcodeproj -scheme Nook -configuration Debug \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/DerivedData.noindex \
  build >build/logs/build.log 2>&1 &
build_pid=$!

failed=0
report() {
  if wait $2; then echo "OK    $1"; else
    failed=1
    echo "FAIL  $1 (build/logs/$3)"
    grep -E 'error:|✘|failed' "build/logs/$3" | head -20
  fi
}
report "тесты" $test_pid test.log
report "сборка" $build_pid build.log
exit $failed
