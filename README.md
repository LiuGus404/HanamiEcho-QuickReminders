# QuickReminders by HanamiEcho

一個輕量、永遠置頂嘅 macOS 原生 **Apple 提醒事項（Reminders）** 小工具。  
就算開緊 YouTube、Threads 或 Instagram，你嘅今日 Top 3 待辦依然浮喺螢幕右上角，每 1 分鐘仲會有手繪小動物跳出提你拉返上正軌。

## 直接下載（macOS Apple Silicon M1–M4）

👉 **[下載最新版 HanamiEcho-QuickReminders-Mac.zip](https://github.com/LiuGus404/HanamiEcho-QuickReminders/releases/latest/download/HanamiEcho-QuickReminders-Mac.zip)**

### 首次安裝與打開方法
1. 下載並雙擊解壓 `HanamiEcho-QuickReminders-Mac.zip`，將 **`QuickReminders.app`** 拖入 **「應用程式（Applications）」**。
2. 首次打開若 macOS 提示「無法驗證開發者」：
   - 去 **系統設定 → 隱私權與安全性**，拉到最底按 **「強制打開（Open Anyway）」**；
   - 或對住 `QuickReminders.app` **右鍵 →「打開」**。
3. 批准連接 **「提醒事項（Reminders）」** 權限，即可與你嘅 Mac / iPhone / iPad 原生即時雙向同步。

## 主要功能
- **原生連結 Apple Reminders**：零帳號註冊、零額外雲端，完全同步你原有 iCloud 提醒事項。
- **永遠置頂（Always on Top）＋ 全域快捷鍵 `⌘ + Shift + T`**：任何 App 畫面都一秒喚出，打字按 Enter 即存。
- **Top 3 專注模式 ＋ 優先級 (`!!!` / `!!` / `!`)**：一鍵切換優先級、手動上下調次序、點擊展開多行備註與負責人指派。
- **極簡山脊進度視覺 ＋ 雙人共用模式**：支援同朋友共用 Apple 提醒事項清單，兩隻手繪動物各自沿山脊爬向 100%。
- **每 1 分鐘防走神提醒**：小動物自動彈出跳動＋輕震＋提示音（可於清單選單切換 `1 / 5 / 15 / 30 分鐘` 或關閉）。
- **自由縮放與自訂頭像**：拖曳視窗四邊調整大小；點擊山脊動物可換內置手繪角色或自選相片。

## 自行從原始碼編譯
需要 macOS 14+ 及 Xcode Command Line Tools：
```bash
chmod +x build.sh
./build.sh
open QuickReminders.app
```

---
Made by [HanamiEcho](https://hanamiecho.com)
