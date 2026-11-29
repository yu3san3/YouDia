#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

project_name="DiagramEditor"
app_name="YouDia"

output_dir="${1:?usage: $0 <output-dir> <expected-version>}"
expected_version="${2:?usage: $0 <output-dir> <expected-version>}"
if [[ -e "$output_dir" ]]; then
    echo "error: 出力先 $output_dir がすでに存在する。削除してから実行する" >&2
    exit 1
fi

# リポジトリが iCloud Drive 上にあると、システムがアプリに Finder 情報の拡張属性を付け、codesign の検証が失敗するため、作業ファイルを一時ディレクトリに置く
work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

archive_path="$work_dir/$project_name.xcarchive"
xcodebuild archive \
    -project "$project_name.xcodeproj" \
    -scheme "$project_name" \
    -configuration Release \
    -destination 'generic/platform=macOS' \
    -archivePath "$archive_path" \
    -derivedDataPath "$work_dir/DerivedData" \
    CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY=- \
    DEVELOPMENT_TEAM= >&2

app_path="$archive_path/Products/Applications/$app_name.app"
version="$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app_path/Contents/Info.plist")"
if [[ "$version" != "$expected_version" ]]; then
    echo "error: アプリのバージョン $version が期待する $expected_version と一致しない" >&2
    exit 1
fi

staging_dir="$work_dir/dmg"
mkdir -p "$staging_dir"
ditto "$app_path" "$staging_dir/$app_name.app"
codesign --verify --deep --strict "$staging_dir/$app_name.app"
ln -s /Applications "$staging_dir/Applications"

mkdir -p "$output_dir"
diskutil image create from \
    --format UDZO \
    --volumeName "$app_name $version" \
    "$staging_dir" \
    "$output_dir/$app_name-$version.dmg" >&2

echo "$output_dir/$app_name-$version.dmg"
