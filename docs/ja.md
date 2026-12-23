# Hi Voice Tools · 録音バッジ管理

macOS 14 以降で使える非公式の USB 録音バッジ設定ツールです。Apple シリコンと Intel に対応したユニバーサル版をインストールできます。コンパイルは不要です。Intel Mac の実機では未検証です。

~~~sh
brew install --cask zouchengli/tap/hi-voice-tools
open -a "Hi Voice Tools"
~~~

「アプリケーション」または Spotlight で **Hi Voice Tools** を検索してください。アプリはアドホック署名済みで、Apple の公証は受けていません。初回起動時に警告が出た場合は配布元を確認し、[Apple の案内](https://support.apple.com/ja-jp/102445)を参照してください。

旧 Formula 版（1.0.0 または 1.0.1）から移行する場合は、書き込みの終了を待ってアプリを終了し、以下を実行します。プリセットとバックアップは保持されます。

~~~sh
brew uninstall --formula hi-voice-tools
brew install --cask zouchengli/tap/hi-voice-tools
~~~

更新には `brew upgrade --cask hi-voice-tools`、削除には `brew uninstall --cask hi-voice-tools` を使います。

地球アイコンから「日本語」を選べます。「デモを開始」で仮想機器を 2 台選び、「試し録音」を読み込んで変更を確認してください。仮想ディスクに書き込んだ後、1 台を選んで復元も試せます。デモでは架空の認証情報を使用してください。

実機では録音と送信を停止し、USB データケーブルで接続してください。対応形式の SET.txt と SN.txt、RECORD フォルダがある外部ディスクが対象です。まず 1 台をバックアップし、変更内容を確認します。空欄は元の値を保ちます。復元時は全設定が上書きされます。Finder で取り出してから取り外し、再接続して試し録音を行ってください。

アプリは録音内容を読み取りません。機器が SET.txt にパスワードを平文で保存したり、接続時に過去の録音を送信したりする場合があります。送信先と許可を確認し、設定や鍵、バックアップを公開しないでください。[ソースとライセンス](../README.md)
