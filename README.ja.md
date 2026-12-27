<a id="readme-top"></a>

<h1 align="center">TunnelBar</h1>
<p align="center">Macで動く自作ツールを外から呼べるようにする OpenAI のトンネルを、メニューバーから管理するアプリ。</p>

<div align="center">

[English](README.md) · 日本語

[リリース v0.1.0][release] · [不具合・提案][issues] · [Apache 2.0](LICENSE)

</div>

<details>
<summary>目次</summary>

- [このプロジェクトについて](#about)
- [はじめに](#getting-started)
- [使い方](#usage)
- [今後の構想](#roadmap)
- [コントリビュート](#contributing)
- [ライセンス](#license)
- [連絡先・謝辞](#credits)

</details>

<a id="about"></a>

## このプロジェクトについて

Macで動かしている自作ツールを、外出先でもChatGPTから使いたかった。でもそのためだけに、手元のMCPサーバー（ChatGPTがツールを呼び出す窓口）をインターネットに直接公開したくはなかった。

そこで試したのが [OpenAI公式の `tunnel-client`][upstream]。Macからトンネルを張っておけば、ChatGPTから手元のツールを呼び出せる。実際に、Mac版ChatGPTを起動していない状態でも、iPhoneからテスト用のツールを呼び出せた。

次に気になったのは、接続状態を見るたびにターミナルを開くこと。公式クライアントには手を入れず、接続・再接続・ログイン時の起動をメニューバーにまとめた。それがTunnelBar。

![緑のドットとReadyが表示されたTunnelBarのメニュー](docs/images/tunnelbar-ready.png)

TunnelBarはOpenAI非公式のアプリです。利用状況の収集や独自のアカウント登録はありません。

### 使用技術

Swift / SwiftUI（メニューバーUI）、macOS Keychain（キーの保管）、OpenAI公式の `tunnel-client` v0.0.23（通信）。外部のSwiftライブラリには依存していません。

<a id="getting-started"></a>

## はじめに

> **v0.1.0はApple Silicon向けのソース配布です。** ビルド済みのアプリは提供していません。手元でビルドしてください。

### 動作環境と準備

- Apple Silicon搭載のMac、macOS 14以降。実際に検証した環境は [VALIDATION.md](VALIDATION.md) を参照してください。
- XcodeまたはSwiftツールチェーン。
- [公式 tunnel-client v0.0.23（darwin-arm64）](https://github.com/openai/tunnel-client/releases/tag/v0.0.23) を展開したフォルダ。必要に応じて、未改変の公式クライアントと付属の `cloudflared` をローカルビルドに同梱します。
- OpenAIアカウントで作成済みのトンネルIDと、**TunnelsのRead・Use権限に絞った実行用APIキー**。

### ローカルでビルドする

ソースのルートディレクトリで実行します。`TUNNEL_CLIENT_DIR` は公式クライアントを展開した実際のパスに置き換えてください。

```bash
export TUNNEL_CLIENT_DIR="/path/to/tunnel-client-v0.0.23-darwin-arm64"
./script/test.sh
./script/build_and_run.sh --build-only
```

生成されるのは `dist/TunnelBar.app` です。`--build-only` はアプリを起動しません。

ビルド時は [固定のSHA-256](Vendor/tunnel-client/SHA256SUMS) と一致しないバイナリの同梱を拒否し、同梱クライアントの起動前にも整合性を確認します。`TUNNEL_CLIENT_DIR` を指定しない場合はクライアント非同梱でビルドされるため、プロファイルごとに外部の実行ファイルを指定してください。

一部のmacOS 27／Xcode環境では、`swift test` が起動するarm64eのランナーでarm64のテストバンドルを読み込めません。`script/test.sh` は同じバンドルをarm64の `xctest` で実行します。

手元で配布物を作る場合は、`./script/package_release.sh` でアプリのZIPとSHA-256を、`./script/package_source.sh [出力先]` でコミット済みのソースアーカイブとSHA-256を生成できます。前者には `TUNNEL_CLIENT_DIR`、後者には変更のないGit作業ツリーが必要です。どちらもアップロードは行いません。

<a id="usage"></a>

## 使い方

### インストールと接続

1. ビルドした `TunnelBar.app` を開き、メニューバーのTunnieアイコンから **Settings…** を選びます。Dockにはアイコンが出ません。**Launch at login** を使う場合は、先にアプリを `/Applications` に移動してください。
2. **Tunnel ID** と実行用APIキーを入力します。キーはプロファイルごとにmacOSのKeychainに保存されます。クライアントには環境変数で渡し、コマンド引数・UserDefaults・ログには保存しません。
3. 同梱した公式版を使う場合は **Official client** をオンにします。手元の別のクライアントを使う場合はオフにして実行ファイルを指定します。
4. まず **Embedded test**（組み込みのテスト用MCP）を選んで **Save** し、メニューから **Connect**。**Ready** になったら、ChatGPT側から実際にMCPツールを呼び出して疎通を確認します。
5. 自分のMCPサーバーにつなぐ場合は **HTTP server** を選び、Streamable HTTPのURL（HTTPS、またはループバックのHTTP）を入力します。保存後、**Disconnect → Connect** でつなぎ直します。OAuthが必要な場合は、MCPサーバーとコネクタ側で設定します。

必要に応じて、ログイン時の起動（**Launch at login**）、アプリ起動時の接続（**Connect on app launch**）、自動再接続（**Auto reconnect**）、Cloudflare companion、通信量のカウンターを設定できます。ログイン時の起動はmacOSの「ログイン項目」で承認が必要な場合があります。

アプリはアドホック署名で、Developer ID署名・Appleの公証はありません。署名の異なるビルドに入れ替えると、Keychainへのアクセス確認が再度表示されることがあります。

ターミナルなどで同名のクライアントがすでに動いている場合、TunnelBarは接続を見送ります。自分が起動していないクライアントを取り込んだり、変更・停止したりしません。

### メニューの表示

| 表示 | 意味 |
| --- | --- |
| **Ready** | Mac内の `/healthz` と `/readyz` がHTTP 200を返した状態。外部からのMCP呼び出しが成功したことまでは示しません。 |
| **Ready for** | 途切れずにReadyと判定されている時間。 |
| **Local probe** | Mac内で `/healthz` の応答を受け取るまでの時間。トンネルの往復遅延ではありません。 |
| **MCP observation** | `/health/mcp` が返す観測結果。表示のたびに外部から疎通を試すわけではありません。 |
| **Traffic** | 選択した `/metrics` のバイトカウンターから求めた通信速度。未取得・初回・カウンターのリセット時は「—」。 |
| **Tunnie** | 灰＝未接続、黄＝接続中、緑＝Ready、赤＝エラー。接続中だけ顔がゆっくり明滅し、macOSの「視差効果を減らす」がオンなら静止します。 |
| **Auto reconnect** | 2、4、8、16、32秒と間隔を延ばして最大5回再試行。Readyが60秒続くと回数をリセットし、起動失敗やクライアントの重複検出時は再試行を止めます。 |
| **Logs** | 接続やヘルスチェックのイベントを重要度付きでメモリ内に表示します。クライアントの生出力は表示・保存しません。 |

### アンインストール

1. 設定や保存済みキーも消す場合は、アプリを閉じる前に **Disconnect** し、**Settings…** で **Launch at login** をオフにしてから各プロファイルを削除します。プロファイルの削除で対応するKeychain項目も消えます。
2. **Quit TunnelBar** を選び、アプリ本体を削除します。

残った設定やKeychain項目を手動で消すコマンドは、[英語版のアンインストール手順](README.md#uninstall)にあります。**完全に削除するときだけ**使ってください。アップデートや動作確認には不要です。実行時の一時ファイルは接続ごとの一時ディレクトリに置き、終了時に削除します。

### セキュリティと対象外

通信を担うのはOpenAIの公式バイナリです。TunnelBar自体はVPN、E2EE、トンネルプロトコルを実装しません。検証済みの同梱クライアント、または利用者が明示的に選んだ実行ファイルだけを起動します。環境変数は十分な権限を持つローカルプロセスから見えることがあるため、信頼できるMacで使用してください。

ヘルスチェックはループバック以外のURLやリダイレクトを拒否します。終了・切断時は、自分が起動したプロセスだけに `SIGTERM` を送り、強制終了はしません。停止できなかった場合はアプリの終了を中止します。

外部設定のインポート、トンネルの新規登録、OAuthの実装、stdio MCP、公証、Intel Mac向けビルドは対象外です。

検証済み・未検証の項目は [VALIDATION.md](VALIDATION.md) を参照してください。

<a id="roadmap"></a>

## 今後の構想

次に試したいのは、人と複数のAIエージェントが同じ部屋で話し、必要なときに手元のツールも使える仕組み。TunnelBarは会議室そのものではなく、手元のツールへつなぐ部分を普段使いできる形にしたものです。この構想はv0.1.0には含まれません。

<a id="contributing"></a>

## コントリビュート

不具合や改善案は [GitHub Issues][issues] へ。再現手順と macOS・TunnelBar のバージョンがあると助かります。APIキーや非公開の接続先は貼らないでください。コードの提案は Pull Request でどうぞ。

<a id="license"></a>

## ライセンス

本体は [Apache License 2.0](LICENSE)。上流・第三者のライセンスと著作権表示は [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) と [Vendor/tunnel-client](Vendor/tunnel-client/) に収録しています。このリリースに上流の実行ファイルは含まれません。

<a id="credits"></a>

## 連絡先・謝辞

連絡は [GitHub Issues][issues] へ。トンネル基盤は [OpenAIの tunnel-client][upstream]、READMEの構成は [Best-README-Template][template] がベースです。

### 参考資料

- [tunnel-client v0.0.23](https://github.com/openai/tunnel-client/releases/tag/v0.0.23)
- [設定リファレンス](https://github.com/openai/tunnel-client/blob/v0.0.23/docs/configuration.md)
- [ヘルスチェック](https://github.com/openai/tunnel-client/blob/v0.0.23/docs/health.md)
- [Cloudflare companion](https://github.com/openai/tunnel-client/blob/v0.0.23/docs/deployment/cloudflared.md)

[上に戻る](#readme-top)

[release]: https://github.com/getsal/TunnelBar/releases/tag/v0.1.0
[issues]: https://github.com/getsal/TunnelBar/issues
[upstream]: https://github.com/openai/tunnel-client/releases/tag/v0.0.23
[template]: https://github.com/othneildrew/Best-README-Template
