#!/bin/bash
# アプリターゲットのバージョンを引数の値にし、ビルド番号 CURRENT_PROJECT_VERSION も 1 増やす。
set -euo pipefail

cd "$(dirname "$0")/.."

new_version="${1:?usage: $0 <version (例: 0.3.0)>}"
if [[ ! "$new_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "error: バージョンは x.y.z の形式で指定する: $new_version" >&2
    exit 1
fi

pbxproj_path="DiagramEditor.xcodeproj/project.pbxproj"
app_target="DiagramEditor"

app_setting_values() {
    plutil -convert json -o - "$pbxproj_path" | jq -r --arg target "$app_target" --arg key "$1" '
        .objects as $objects
        | $objects[]
        | select(.isa == "PBXNativeTarget" and .name == $target)
        | $objects[.buildConfigurationList].buildConfigurations[]
        | $objects[.].buildSettings[$key] // empty
    '
}

single_app_setting_value() {
    local values
    values="$(app_setting_values "$1" | sort -u)"
    if [[ -z "$values" || "$values" == *$'\n'* ]]; then
        echo "error: アプリターゲットの $1 が構成ごとに異なるか、未設定である: $values" >&2
        exit 1
    fi
    echo "$values"
}

# テストターゲットも同じキーを持つ。値まで重なると、置換がテストターゲットまで書き換えるため、行数がアプリの構成数と一致するかを確かめる
verify_app_setting_line_count() {
    local key="$1" current="$2"
    local expected_count actual_count
    expected_count="$(app_setting_values "$key" | wc -l | tr -d ' ')"
    actual_count="$(grep -cF "$key = $current;" "$pbxproj_path" || true)"
    if [[ "$actual_count" != "$expected_count" ]]; then
        echo "error: '$key = $current;' が $actual_count 行あり、アプリの構成数 $expected_count と一致しない。テストターゲットと値が重なっている" >&2
        exit 1
    fi
}

replace_app_setting() {
    local key="$1" current="$2" new="$3"
    local escaped_current="${current//./\\.}"
    sed -i '' "s/$key = $escaped_current;/$key = $new;/" "$pbxproj_path"
}

current_version="$(single_app_setting_value MARKETING_VERSION)"
if [[ "$(printf '%s\n%s\n' "$current_version" "$new_version" | sort -V | tail -n 1)" != "$new_version" || "$new_version" == "$current_version" ]]; then
    echo "error: 新しいバージョン $new_version が現在の $current_version より大きくない" >&2
    exit 1
fi
current_build_number="$(single_app_setting_value CURRENT_PROJECT_VERSION)"
new_build_number=$((current_build_number + 1))

# 2 つ目の検査で失敗したとき、1 つ目だけ置換された状態を残さないため
verify_app_setting_line_count MARKETING_VERSION "$current_version"
verify_app_setting_line_count CURRENT_PROJECT_VERSION "$current_build_number"
replace_app_setting MARKETING_VERSION "$current_version" "$new_version"
replace_app_setting CURRENT_PROJECT_VERSION "$current_build_number" "$new_build_number"

echo "version: $current_version -> $new_version"
echo "build number: $current_build_number -> $new_build_number"
