# Hi Voice Tools · 錄音工牌管理器

這是獨立開發的 USB 錄音工牌設定工具。適用於 macOS 14 或以上版本。通用安裝包支援 Apple 晶片與 Intel，無須自行編譯。Intel 版本尚未在實機測試。

~~~sh
brew install --cask zouchengli/tap/hi-voice-tools
open -a "Hi Voice Tools"
~~~

已使用 Cask 安裝時，請先等裝置寫入完成並結束應用程式，再更新並核對版本。

~~~sh
brew update
brew upgrade --cask zouchengli/tap/hi-voice-tools
hi-voice-tools --version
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

網路名稱欄顯示工牌儲存的 SSID。多選時若名稱不同，會提示「各台不同」。單選工牌後，按密碼欄右側的眼睛圖示，密碼會直接顯示在原欄位內。密碼太長時，可用欄位內的左右箭頭分段查看。再按眼睛即可隱藏，按明文可回到隱藏輸入模式。輸入新密碼後只會顯示新值。30 秒後或切換視窗、工牌或分頁時自動隱藏。查看不會更改草稿或剪貼簿。

上傳位址欄右側的眼睛可顯示完整位址。按遮蔽的位址可取代，顯示後再按位址可編輯原值。停止編輯 30 秒後會自動隱藏。複製按鈕會複製完整位址，若有草稿則複製待寫入的值。選取多台且位址不同時可逐台核對。

1.1.0 版可在裝置資訊中核對 SN 或另行確認變更卷名。可展開完整上傳位址，四種快速設定保留網路欄位。選取一台裝置後，可依日期、檔名或大小排序。只有點選試聽時才會讀取該錄音內容，檔案不會上傳。裝置可能將密碼明文儲存於 SET.txt，並在連網後上傳既有錄音。請先確認授權與目的地。請勿分享設定、金鑰或備份。[原始碼與授權](../README.md)

「收音比較」僅更新增益、降噪與 AGC。依此順序，六組為 A（3/1/0）、B（2/1/0）、C（4/1/0）、D（3/0/0）、E（3/2/0）、F（3/1/1）。不會更改上傳設定。先備份原設定，保持佩戴位置、距離與音量一致，逐組錄下同一段對話。
