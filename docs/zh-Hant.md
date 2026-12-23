# Hi Voice Tools · 錄音工牌管理器

這是獨立開發的 USB 錄音工牌設定工具。適用於 macOS 14 或以上版本。通用安裝包支援 Apple 晶片與 Intel，無須自行編譯。Intel 版本尚未在實機測試。

~~~sh
brew install --cask zouchengli/tap/hi-voice-tools
open -a "Hi Voice Tools"
~~~

可從「應用程式」或 Spotlight 搜尋 **Hi Voice Tools**。應用程式採用本機簽署，尚未經 Apple 公證。首次開啟時如有警示，請核對來源並參閱 [Apple 說明](https://support.apple.com/zh-tw/102445)。

若已安裝 1.0.0 或 1.0.1 的 Formula，請等寫入完成並結束應用程式，再執行以下指令。本機範本與備份會保留。

~~~sh
brew uninstall --formula hi-voice-tools
brew install --cask zouchengli/tap/hi-voice-tools
~~~

使用 `brew upgrade --cask hi-voice-tools` 更新，或以 `brew uninstall --cask hi-voice-tools` 移除。

從地球圖示選擇「繁體中文」。首頁按「開始演練」，選取兩台虛擬工牌，載入「本機試錄」，預覽、確認寫入，再選一台還原備份。演練請使用虛構帳密。

實機請先停止錄音和上傳，用 USB 傳輸線連接。只支援有相容 SET.txt、SN.txt 與 RECORD 目錄的本機外接磁碟。先備份一台，確認變更後寫入。空白欄位保留原值，完整還原會覆蓋所有欄位。請從 Finder 退出磁碟後再拔線，重新連接並試錄。

本程式不讀取錄音內容。裝置可能將密碼明文儲存於 SET.txt，並在連網後上傳既有錄音。請先確認授權與目的地。請勿分享設定、金鑰或備份。[原始碼與授權](../README.md)
