# YouDia

OuDia 形式 (`.oud`) の鉄道ダイヤグラムを扱う、macOS・iOS 向けのアプリです。

<img width="1024" alt="ダイヤグラムで選んだ列車が、時刻表でも選ばれる" src="docs/images/diagram-selection.png" />
<img width="1024" alt="時刻表で選んだ列車が、ダイヤグラムでも選ばれる" src="docs/images/timetable-selection.png" />

## インストール (macOS)

[Releases](../../releases) から dmg をダウンロードし、`YouDia.app` を「アプリケーション」フォルダへコピーしてください。

dmg は、2026年11月現在 Apple の公証を受けていません。初回は次のどちらかの手順で起動を許可してください。

- アプリを開こうとして警告が出たら、システム設定 > プライバシーとセキュリティ の「このまま開く」を押す。
- ターミナルで `xattr -dr com.apple.quarantine /Applications/YouDia.app` を実行する。
