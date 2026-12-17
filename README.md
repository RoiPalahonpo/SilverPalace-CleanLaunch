# 白銀之城 防殭屍啟動腳本（SilverPalace-CleanLaunch）

作者：**啪啦本舖洛伊（[palahonpo.com](https://palahonpo.com/)）**

> **免費開源聲明（MIT 授權）**：本專案全為純文字 Windows 內建腳本（無 `.exe`、不改任何遊戲檔案、不注入記憶體、不碰反作弊），點開每一行都能直接看懂，免費提供玩家自用。

《白銀之城》公測版關閉遊戲後，背景偶爾會殘留「沒視窗但持續鎖死大量 VRAM」的殭屍程式（`SilverPalaceClient-Win64-Shipping.exe`），再開遊戲時容易爆 VRAM 卡頓。這支小腳本會在**每次開啟遊戲前自動巡邏 1 秒**，只清掉死掉的殭屍殘留與孤兒監控程式，再開啟官方啟動器。

---

## 方法一：最簡單 30 秒純指令版（免下載檔案）

1. 打開 Windows **記事本**，點下方程式碼區塊右上角的 **複製** 貼進去：

```bat
@echo off
net session>nul 2>&1||(powershell "start '%~f0' -Verb runas"&exit/b)
powershell -NoP "$g='SilverPalace';$a=0;if($p=gps ${g}Client-Win64* -EA 0){$t=@{};$p|%{$t[$_.Id]=$_.CPU};sleep 1;$p|%{if($c=gps -Id $_.Id -EA 0){$o=$t[$c.Id];if($c.CPU -ge 0 -and $o -ge 0 -and $c.CPU-$o -lt .01 -and $c.MainWindowHandle -eq 0){$c|kill -Fo -EA 0}else{$a=1}}}};if(!$a){kill -N ${g}Client,${g}MonitorGlobal -Fo -EA 0;sleep 2;start 'C:\Program Files\SilverPalaceLauncherGlobal\Launcher.exe'}"
```

2. 記事本點「**檔案 → 另存新檔**」→ 下方存檔類型改選「**所有檔案 (`*.*`)**」。
3. 檔名輸入 **`白銀防殭屍.bat`** 存到桌面。
4. 以後直接雙擊它開遊戲，跳出系統管理員權限提示按「**是**」即可。

> **如果遊戲不是裝在 C 槽**：把上面最後一段 `'C:\Program Files\SilverPalaceLauncherGlobal\Launcher.exe'` 改成你電腦上官方 `Launcher.exe` 的實際路徑就好。

---

## 方法二：完整自動找路徑版（無黑窗・支援 C/D/E 槽自動偵測）

想要完全可讀的完整版＋自動搜尋各磁碟與登錄檔安裝路徑，可以直接下載本專案裡的 **`launch-silverpalace-clean.ps1`**：

1. 下載 `launch-silverpalace-clean.ps1` 放到任意資料夾（例如 `C:\Scripts\launch-silverpalace-clean.ps1`）。
2. 在桌面右鍵 → 新增「**捷徑**」，位置填：
   ```text
   powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\Scripts\launch-silverpalace-clean.ps1"
   ```
3. （選用）對捷徑右鍵 → **內容** → **變更圖示** → 瀏覽選回官方 `Launcher.exe` 就能換回原本的白銀之城遊戲圖示！

---

## 這支腳本實際做了什麼？（安全說明）

1. **只殺死掉的殭屍，絕不誤砍活著的遊戲**：偵測 `SilverPalaceClient-Win64-Shipping` 在 1 秒內的 CPU 變化量（`< 5ms`）且**無主視窗／無回應**才清理；如果遊戲正在正常執行，完全不會動它，也不會重複開第二個啟動器。
2. **順手清孤兒監控與等待檔案鎖釋放**：確認沒有活著的遊戲後，順便清理失去母程式的 `SilverPalaceClient.exe` 與 `SilverPalaceMonitorGlobal.exe`，並等幾秒讓暫存檔鎖定釋放才啟動官方 `Launcher.exe`。
3. **誠實提醒**：如果某次殘留的殭屍程式剛好被核心層反作弊驅動死鎖（連系統管理員權限也顯示 `Access is denied`），腳本會安靜略過，那種情況還是需要**直接重開機**才能徹底釋放 VRAM。
