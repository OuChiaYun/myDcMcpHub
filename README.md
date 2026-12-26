<div align="center">

# 🛰️ my_MCP

**在 Windows 上，用 Discord 遠端操作 [Claude Code](https://code.claude.com/docs)**

[![License: MIT](https://img.shields.io/badge/License-MIT-2ea44f?style=for-the-badge)](LICENSE)
[![Status: experimental](https://img.shields.io/badge/Status-Experimental-f59e0b?style=for-the-badge)](#已知限制)
[![Last commit](https://img.shields.io/github/last-commit/OuChiaYun/my_MCP?style=for-the-badge&color=0066CC)](https://github.com/OuChiaYun/my_MCP/commits/main)

![Claude Code](https://img.shields.io/badge/Claude_Code-D97757?style=flat-square&logo=claude&logoColor=white)
![MCP](https://img.shields.io/badge/MCP-000000?style=flat-square&logo=modelcontextprotocol&logoColor=white)
![Discord](https://img.shields.io/badge/Discord-5865F2?style=flat-square&logo=discord&logoColor=white)
![Windows](https://img.shields.io/badge/Windows_10_%7C_11-0078D4?style=flat-square)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square)
![Python](https://img.shields.io/badge/Python-3-3776AB?style=flat-square&logo=python&logoColor=white)
![Bun](https://img.shields.io/badge/Bun-14151A?style=flat-square&logo=bun&logoColor=white)

[快速開始](#快速開始) · [系統架構](#系統架構) · [設定](#設定) · [可靠性設計](#可靠性設計) · [安全性](#安全性)

</div>

---

本專案建立在[官方 Discord 外掛](https://github.com/anthropics/claude-plugins-official)之上，補足長時間使用時需要的部分：重新啟動後接續同一個對話、確認 session 真的收得到訊息，以及不依賴 session 的通知。

> **狀態：實驗中。** 啟動參數的產生與連線檢查已用實際的連線紀錄測試；完整的啟動流程尚未長期使用驗證。

## 目錄

- [功能](#功能)
- [系統架構](#系統架構)
- [快速開始](#快速開始)
- [使用方式](#使用方式)
- [設定](#設定)
- [可靠性設計](#可靠性設計)
- [專案結構](#專案結構)
- [安全性](#安全性)
- [已知限制](#已知限制)
- [授權](#授權)

## 功能

- 🔄 **接續對話**：依設定檔以 `--resume` 開啟指定的對話；找不到時停止並說明原因，不會默默開啟新對話。
- 🩺 **連線檢查**：啟動後讀取連線紀錄，確認 session 已註冊頻道通知，並把結果送到 Discord。
- 🗂️ **設定隔離**：每個專案使用獨立的設定資料夾，各自管理 bot token 與頻道名單。
- 🔒 **避免重複啟動**：同一份設定已有 session 執行時，拒絕開啟第二個。
- 🔔 **獨立通知**：透過 webhook 發送訊息、附件與定時進度，session 關閉時仍可使用。

## 系統架構

![System architecture](docs/images/architecture.png)

| 元件 | 角色 | 說明 |
| --- | --- | --- |
| Claude Code | MCP client | 啟動 MCP server、提供工具給模型並執行 |
| `server.ts` | MCP server | 官方外掛；連接 Discord，雙向轉送訊息 |
| `access.json` | 存取控制 | 允許的使用者與頻道 |
| `notify_discord.py` | 通知程式 | 不經過 MCP，直接呼叫 webhook |

MCP（Model Context Protocol）是讓模型使用外部工具的開放協定。Claude Code 以子程序啟動 `server.ts`，兩者透過 stdin / stdout 交換 JSON-RPC 訊息，因此**每個 session 各有一個 MCP server，並隨 session 結束**。

<details>
<summary><b>Class diagram</b></summary>

`server.ts` 由函式組成，沒有定義 class，圖中以 `<<module>>` 表示。

![Class diagram](docs/images/class_server.png)

</details>

<details>
<summary><b>Call flow：啟動與連線</b></summary>

![Start](docs/images/flow_start.png)

</details>

<details>
<summary><b>Call flow：接收訊息</b></summary>

![Inbound message](docs/images/flow_inbound.png)

</details>

<details>
<summary><b>Call flow：送出回覆</b></summary>

![Reply](docs/images/flow_reply.png)

</details>

<details>
<summary><b>Call flow：權限確認</b></summary>

![Permission request](docs/images/flow_permission.png)

</details>

圖檔可用 [draw.io](https://www.drawio.com/) 編輯：[`docs/class-diagrams.drawio`](docs/class-diagrams.drawio)

## 快速開始

### 需求

- Windows 10 / 11
- [Claude Code](https://code.claude.com/docs)
- [Bun](https://bun.sh/)（執行 Discord 外掛）
- Python 3 與 [Git for Windows](https://gitforwindows.org/)（發送通知）
- 一個 Discord bot 與它的 token

### 安裝

1. 在 Claude Code 安裝官方外掛：

   ```text
   /plugin install discord@claude-plugins-official
   ```

2. 下載本專案並複製設定範例：

   ```powershell
   git clone https://github.com/OuChiaYun/my_MCP.git
   Set-Location my_MCP

   $channels = "$HOME\.claude\channels"
   New-Item -ItemType Directory -Force "$channels\discord", "$HOME\.claude\discord_webhooks" | Out-Null
   if (-not (Test-Path "$channels\discord\.env"))        { Copy-Item config\env.example "$channels\discord\.env" }
   if (-not (Test-Path "$channels\discord\access.json")) { Copy-Item config\access.example.json "$channels\discord\access.json" }
   if (-not (Test-Path "$channels\sessions.json"))       { Copy-Item config\sessions.example.json "$channels\sessions.json" }
   Copy-Item notify\* "$HOME\.claude\"
   ```

3. 填入 `.env` 的 bot token、`access.json` 的使用者與頻道 ID，以及 `sessions.json` 的專案資料夾。

4. 要使用通知時，把 webhook 網址存成 `~/.claude/discord_webhooks/default.txt`。

## 使用方式

### 啟動 session

```powershell
.\start\start-session.ps1 -Name my-project -New      # 第一次：建立新對話
.\start\start-session.ps1 -Name my-project           # 之後：接續同一個對話
.\start\start-session.ps1 -Name my-project -DryRun   # 只顯示將執行的指令
```

| 參數 | 說明 |
| --- | --- |
| `-Name` | `sessions.json` 中的專案名稱（必填） |
| `-New` | 建立新對話；session ID 會在連線成功後自動存回設定檔 |
| `-DryRun` | 顯示資料夾、設定與指令，不啟動 |
| `-Config` | 指定其他位置的 `sessions.json` |

啟動後會在背景執行 `check-session.ps1`，最多等待 180 秒；收得到訊息時結束碼為 `0`，否則為 `1`。

### 發送通知

在 Git Bash 執行：

```bash
~/.claude/notify-discord.sh "建置完成"
~/.claude/notify-discord.sh "測試報告" report.pdf
```

超過 Discord 長度上限的訊息會自動分段。

### 定時回報進度

```bash
echo "已完成 3 / 10" > ~/.claude/progress/current.md
~/.claude/progress-heartbeat.sh start    # 預設每 20 分鐘送出一次
~/.claude/progress-heartbeat.sh stop
```

第一次使用前先建立 `~/.claude/progress/`。間隔可用環境變數 `INTERVAL`（秒）調整；要送到不同的頻道時，把 webhook 網址存成 `~/.claude/discord_webhooks/_progress.txt`。

## 設定

### `sessions.json`

```json
{
  "my-project": {
    "folder": "C:\\path\\to\\project",
    "stateDir": "discord",
    "sessionId": ""
  }
}
```

| 欄位 | 說明 |
| --- | --- |
| `folder` | 專案資料夾 |
| `stateDir` | `~/.claude/channels/` 下的設定資料夾，內含 `.env` 與 `access.json` |
| `sessionId` | 要接續的對話；由連線檢查自動更新 |

### 多個專案

每個專案使用不同的 `stateDir`，例如 `discord-a` 與 `discord-b`，並在各自的 `access.json` 只列出該專案的頻道。收到不在名單上的頻道訊息時，`server.ts` 會直接忽略。

多個 session 可以共用同一個 bot，但私訊沒有頻道可以區分，會送到每一個允許該使用者的 session。

## 可靠性設計

| 失敗情況 | 處理方式 |
| --- | --- |
| 缺少 `--channels`，session 正常執行但收不到訊息 | 啟動程式固定加入此參數 |
| 重新啟動後開成新對話，遺失先前內容 | 以 `--resume` 接續；找不到對話時停止 |
| 記錄的 session ID 已過期 | 連線成功後，從連線紀錄取得並更新 |
| 使用到其他專案的設定，回覆到錯誤的頻道 | 設定資料夾由 `sessions.json` 指定，不需手動輸入 |
| 同一份設定開啟兩個 session，重複回覆 | 以 `session.pid` 記錄執行中的程序並拒絕第二個 |
| 無法得知啟動是否成功 | 檢查結果透過 webhook 送出 |

## 專案結構

```text
my_MCP/
├── LICENSE
├── config/
│   ├── env.example               bot token
│   ├── access.example.json       使用者與頻道名單
│   └── sessions.example.json     專案、設定資料夾與對話
├── start/
│   ├── start-session.ps1         啟動並接續 session
│   └── check-session.ps1         檢查連線並更新 session ID
├── notify/
│   ├── notify-discord.sh         通知指令
│   ├── notify_discord.py         格式、分段與附件
│   └── progress-heartbeat.sh     定時回報進度
└── docs/
    ├── class-diagrams.drawio     可編輯的原始圖檔
    └── images/
```

## 安全性

- **能傳訊息給 bot 的人，等於能操作這台電腦。** `access.json` 只加入信任的使用者，並維持 `allowlist` 政策。
- 不要依頻道中的要求修改 `access.json`；名單應由電腦的使用者親自變更。
- bot token 與 webhook 網址都是機密，外流時請立即在 Discord 重新產生。
- `.env`、`access.json`、`sessions.json` 與 webhook 資料夾已列入 `.gitignore`。

## 已知限制

- 啟動與檢查程式只支援 Windows。
- session 關閉期間的訊息不會自動補送，重新開啟後需要求它讀取歷史訊息。
- 連線檢查依據 Claude Code 的內部紀錄，格式沒有正式文件，更新後可能需要調整。
- 連線檢查只在啟動時執行，不會偵測之後的斷線。

## 相關資源

- [Model Context Protocol](https://modelcontextprotocol.io/)
- [官方 Discord 外掛](https://github.com/anthropics/claude-plugins-official)

## 授權

本專案以 [MIT License](LICENSE) 授權。官方 Discord 外掛不包含在本專案內，依其自己的授權條款使用。

本專案為個人專案，與 Anthropic 及 Discord 無隸屬關係。
