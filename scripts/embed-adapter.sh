#!/bin/zsh
# Фаза сборки Xcode: собирает адаптер MediaRemote и кладёт его внутрь приложения.
set -eu
contents="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH"
built="$DERIVED_FILE_DIR/adapter"
source="$SRCROOT/Vendor/mediaremote-adapter"
export CODE_SIGN_IDENTITY="${EXPANDED_CODE_SIGN_IDENTITY:--}"

"$SRCROOT/scripts/build-adapter.sh" "$built"
codesign --force --options runtime --sign "$CODE_SIGN_IDENTITY" "$built/MediaRemoteAdapterTestClient"

mkdir -p "$contents/Frameworks" "$contents/Helpers" "$contents/Resources"
ditto "$built/MediaRemoteAdapter.framework" "$contents/Frameworks/MediaRemoteAdapter.framework"
ditto "$built/MediaRemoteAdapterTestClient" "$contents/Helpers/MediaRemoteAdapterTestClient"
ditto "$source/bin/mediaremote-adapter.pl" "$contents/Resources/mediaremote-adapter.pl"
ditto "$source/LICENSE" "$contents/Resources/mediaremote-adapter-LICENSE.txt"
