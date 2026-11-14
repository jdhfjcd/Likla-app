# Likla

学食の待ち時間表示アプリ（Flutter）。

## セットアップ

### API キー

Google の API キーは用途ごとに3本に分けて使います。どれも git 管理外のファイルに置きます。

| 用途 | 置き場所 | 見本 |
|---|---|---|
| 地図表示（Android） | `android/local.properties` の `google_maps_api_key=` | — |
| 地図表示（iOS） | `ios/Flutter/Secrets.xcconfig` | `ios/Flutter/Secrets.xcconfig.example` |
| 店舗検索・詳細・写真（Places API） | `.env` の `PLACES_API_KEY=` | `.env.example` |

> **注意:** アプリに入れたキーは、リリース版の APK/IPA から誰でも取り出せます
> （`.env` もアプリに同梱されます）。ファイルを隠すことではなく、
> 下記の **キーの制限** で悪用を防いでいます。キーの制限は必ず設定してください。

### キーの制限（Google Cloud コンソール → API とサービス → 認証情報）

**1. Android 地図用キー**
- アプリケーションの制限: Android アプリ
  - パッケージ名: `com.example.likla`
  - SHA-1: 開発用は `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android` で確認。リリース用の署名鍵を作ったら、その SHA-1 も追加する
- API の制限: Maps SDK for Android のみ

**2. iOS 地図用キー**
- アプリケーションの制限: iOS アプリ
  - バンドル ID: `com.example.likla`
- API の制限: Maps SDK for iOS のみ

**3. Places API 用キー**
- アプリケーションの制限: なし（旧版 Places API はアプリ制限に非対応）
- API の制限: Places API のみ
- 1日の上限: 「API とサービス → Places API → 割り当て」で、リクエスト数の上限を低めに設定する
- 「お支払い → 予算とアラート」で予算アラートも設定しておく

キーが漏れたときは、新しいキーを作って差し替えてから古いキーを削除してください。
