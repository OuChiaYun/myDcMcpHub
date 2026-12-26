<div align="center">

# myMCP

**在 Windows 上，用 Discord 遠端操作 [Claude Code](https://code.claude.com/docs)**

[![License: MIT](https://img.shields.io/badge/License-MIT-2ea44f?style=for-the-badge)](LICENSE)
[![Status: experimental](https://img.shields.io/badge/Status-Experimental-f59e0b?style=for-the-badge)](#已知限制)
[![Last commit](https://img.shields.io/github/last-commit/OuChiaYun/myMCP?style=for-the-badge&color=0066CC)](https://github.com/OuChiaYun/myMCP/commits/main)

![Claude Code](https://img.shields.io/badge/Claude_Code-D97757?style=flat-square&logo=claude&logoColor=white)
![MCP](https://img.shields.io/badge/MCP-000000?style=flat-square&logo=modelcontextprotocol&logoColor=white)
![Discord](https://img.shields.io/badge/Discord-5865F2?style=flat-square&logo=discord&logoColor=white)
![Windows](https://img.shields.io/badge/Windows_10_%7C_11-0078D4?style=flat-square)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square)
![Python](https://img.shields.io/badge/Python-3-3776AB?style=flat-square&logo=python&logoColor=white)
![Bun](https://img.shields.io/badge/Bun-14151A?style=flat-square&logo=bun&logoColor=white)

[快速開始](#快速開始) · [系統架構](#系統架構) · [設定](#設定) · [安全性](#安全性)

</div>

---

本專案建立在[官方 Discord 外掛](https://github.com/anthropics/claude-plugins-official)之上，提供 session 管理、skill 同步與通知的工具。

## 功能

- **管家 session**：保持開啟的 session，從 Discord 開啟、關閉、重啟其他 session。
- **一次更新**：更新 Claude Code，並重新啟動所有開著的 session，接回原本的對話。
- **接續對話**：依設定檔接續每個專案原本的對話，啟動後確認收得到訊息。
- **設定隔離**：每個 session 使用獨立的設定資料夾，各自管理 bot token 與頻道名單。
- **Skill 同步**：從 Git repository 更新 skill，執行中的 session 不需重新啟動。
- **完整的權限詢問**：私訊直接顯示哪個 session 要做什麼，不需另外展開。
- **獨立通知**：透過 webhook 發送訊息、附件與定時進度，session 關閉時仍可使用。

## 系統架構

```mermaid
flowchart LR
    D[Discord]
    subgraph S1[管家]
        M1[MCP server] <--> B[session]
        M1 -.->|讀取設定| F1[(mcp/butler)]
    end
    subgraph S2[專案 A]
        M2[MCP server] <--> P1[session]
        M2 -.->|讀取設定| F2[(mcp/project-a)]
    end
    subgraph S3[專案 B]
        M3[MCP server] <--> P2[session]
        M3 -.->|讀取設定| F3[(mcp/project-b)]
    end
    D <--> M1
    D <--> M2
    D <--> M3
```

**每個 session 都有自己的一套 MCP**：自己的 MCP server，加上 `mcp` 資料夾裡自己的設定（bot token、頻道名單、收到的附件）。MCP server 的程式只有一份，由官方外掛提供；開啟 session 時各自執行一個，並讀取自己的設定，所以每個 session 只處理自己名單上的頻道。管家另外負責開啟、關閉和重啟其他 session。

`mcp` 放在 `myMCP` 的外面，因為裡面有 token，不能推上 GitHub：

```text
<你的資料夾>/
├── mcp/                 每個 session 的設定，只留在自己的電腦
│   ├── sessions.json    總表：有哪些 session、各用哪個設定
│   ├── butler/          管家的 token、名單、附件
│   ├── project-a/
│   └── project-b/
└── myMCP/               本專案：開關 session、更新、通知的程式
```

### 每個角色能做什麼

![Use case diagram](docs/use-cases/use_case_diagram.png)

使用者交代工作；一般的 session 做專案的工作，管家（Manager）做電腦上的工作並管理其他 session。每個 use case 的步驟和例外情況：[`docs/use-cases`](docs/use-cases/README.md)

### Session 的組成

每個 session 內部的組成：

![Session architecture](docs/images/architecture.png)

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
   git clone https://github.com/OuChiaYun/myMCP.git
   Set-Location myMCP

   $mcp = "..\mcp"        # 所有 session 的 MCP 資料，放在 myMCP 旁邊，不在 repository 裡
   New-Item -ItemType Directory -Force "$mcp\butler", "$mcp\my-project", "$HOME\.claude\discord_webhooks" | Out-Null
   foreach ($d in "butler", "my-project") {
       if (-not (Test-Path "$mcp\$d\.env"))        { Copy-Item config\env.example "$mcp\$d\.env" }
       if (-not (Test-Path "$mcp\$d\access.json")) { Copy-Item config\access.example.json "$mcp\$d\access.json" }
   }
   if (-not (Test-Path "$mcp\sessions.json")) { Copy-Item config\sessions.example.json "$mcp\sessions.json" }
   ```

3. 填入每個設定資料夾的 `.env`（bot token）與 `access.json`（使用者與頻道 ID），以及 `sessions.json` 的資料夾。

4. 要使用通知時，把 webhook 網址存成 `~/.claude/discord_webhooks/default.txt`。

## 使用方式

### 管理 session

```powershell
.\powershell\session.ps1 status                 # 列出所有 session：關閉、閒置或工作中
.\powershell\session.ps1 start my-project       # 開啟並接續對話；第一次會建立新對話
.\powershell\session.ps1 stop my-project
.\powershell\session.ps1 restart my-project
.\powershell\session.ps1 move my-project        # 把 bot 設定移到 mcp\my-project，再重新開啟
```

`stop` 與 `restart` 不會關閉正在工作的 session，除非加上 `-Force`。

### 管家

第一次在電腦上開啟，並確認信任該資料夾：

```powershell
.\powershell\session.ps1 start butler
```

之後在管家的 Discord 頻道用一般的文字下指令，例如「現在狀態」、「重啟 my-project」、「更新 skill」。可執行的指令與規則定義在 [`butler/CLAUDE.md`](butler/CLAUDE.md)；自己的指令可寫在 `butler/CLAUDE.local.md`。

讓管家在登入 Windows 後保持開啟：

```powershell
.\powershell\keep-butler.ps1 -Install    # 每 5 分鐘檢查一次；-Remove 可移除
```

### 更新 Claude Code

```powershell
.\powershell\update-sessions.ps1 -Check    # 列出還在用舊版的 session
.\powershell\update-sessions.ps1           # 更新並重新啟動
.\powershell\update-sessions.ps1 -Restart  # 不更新，只重新啟動所有開著的 session，包含管家
```

Session 要重新啟動才會使用新版，但不能重啟自己，所以由一個獨立的程式執行：先更新，再逐一重啟，管家排在最後，完成後發送通知。

- 正在工作或有背景指令的 session 不會被中斷，等它做完才重啟；超過 `-WaitMinutes`（預設 60 分鐘）就保留舊版，並寫在通知裡。
- 更新失敗時，不會重啟任何 session。

### 更新 skill

```powershell
.\powershell\update-skills.ps1 -Repo <網址或資料夾>    # 第一次
.\powershell\update-skills.ps1 -Check             # 只列出改變
.\powershell\update-skills.ps1                    # 更新
```

檔案只有 repository 那一份；`~/.claude/skills/` 裡是指向 `skills/<名稱>/` 的連結，所有 session 共用。本專案不附 skill；放置位置與寫法請見 [`skills/README.md`](skills/README.md)。

### 完整的權限詢問

```powershell
python python\permission_text.py          # 套用；--check 檢查，--undo 還原
```

```text
[my-project] 要你同意：Bash
做什麼：Push the branch
內容：
command: git push origin feature/a
```

只改變官方外掛顯示的文字，不改變同意的流程。外掛更新後需重新套用。

### 發送通知

在 Git Bash 執行：

```bash
bash/notify-discord.sh "建置完成"
bash/notify-discord.sh "測試報告" report.pdf
```

超過 Discord 長度上限的訊息會自動分段。要加上自己的內容（例如頁尾）時，寫一個 `~/.claude/notify_extra.py`，可用的函式請見 `notify_discord.py` 開頭的說明。

### 定時回報進度

```bash
echo "已完成 3 / 10" > ~/.claude/progress/current.md
bash/progress-heartbeat.sh start    # 預設每 20 分鐘送出一次
bash/progress-heartbeat.sh stop
```

第一次使用前先建立 `~/.claude/progress/`。間隔可用環境變數 `INTERVAL`（秒）調整；要送到不同的頻道時，把 webhook 網址存成 `~/.claude/discord_webhooks/_progress.txt`。

## 設定

所有 session 的 MCP 資料集中在 `myMCP` 旁邊的 `mcp` 資料夾：

```text
mcp/
├── sessions.json        總表：每個 session 的專案、設定資料夾與對話
├── butler/
│   ├── .env             bot token
│   ├── access.json      允許的使用者與頻道
│   └── inbox/           收到的附件
└── my-project/
```

### `sessions.json`

```json
{
  "butler": {
    "folder": "C:\\path\\to\\myMCP\\butler",
    "stateDir": "butler",
    "sessionId": ""
  },
  "my-project": {
    "folder": "C:\\path\\to\\project",
    "stateDir": "my-project",
    "sessionId": ""
  }
}
```

| 欄位 | 說明 |
| --- | --- |
| `folder` | 專案資料夾 |
| `stateDir` | `mcp` 下的設定資料夾，內含 `.env` 與 `access.json`；也可以寫完整路徑 |
| `sessionId` | 要接續的對話；由連線檢查自動更新 |

### 已讀的表情

Session 收到訊息時，bot 可以先加上一個表情，表示已經看到。每個專案寫在自己的 `.claude/settings.local.json`（或共用的 `.claude/settings.json`）：

```json
{
  "env": {
    "DISCORD_ACK_REACTION": "👍"
  }
}
```

用 `session.ps1` 開啟或重啟時生效。空字串表示關閉；沒有寫就保留 `access.json` 原本的 `ackReaction`；自訂表情寫成 `<:名稱:ID>`。

### 多個 session

每個 session 使用不同的 `stateDir`，並在各自的 `access.json` 只列出自己的頻道；不在名單上的頻道訊息會被忽略。

建議讓外掛預設的位置 `~/.claude/channels/discord` 保持空白。未指定設定的 session 會因為沒有 token 而無法連線，不會誤用其他 session 的頻道。

多個 session 可以共用同一個 bot，但私訊會送到每一個允許該使用者的 session，因此建議只在頻道對話，私訊用於權限詢問。

## 專案結構

```text
myMCP/
├── powershell/                   在 Windows 執行的指令
│   ├── session.ps1               開啟、關閉、重啟、狀態、搬移設定
│   ├── start-session.ps1         在目前的視窗啟動
│   ├── check-session.ps1         確認收得到訊息
│   ├── update-sessions.ps1       更新 Claude Code，並重啟所有 session
│   ├── close-terminals.ps1       關閉沒有程式在跑的 terminal
│   ├── keep-butler.ps1           讓管家保持開啟
│   └── update-skills.ps1         安裝與更新 skill
├── bash/                         在 Git Bash 執行的指令
│   ├── notify-discord.sh         發送通知
│   └── progress-heartbeat.sh     定時回報進度
├── python/
│   ├── notify_discord.py         通知的格式、分段與附件
│   ├── permission_text.py        完整的權限詢問
│   └── skill_emojis.py           讓 Discord 表情和 skill 一致
├── butler/
│   ├── CLAUDE.md                 管家的指令與規則
│   └── .claude/settings.json     管家的權限
├── skills/                       放 skill 的位置與寫法
├── config/                       設定範例
├── docs/                         圖檔與 use case
└── LICENSE
```

## 安全性

- **能傳訊息給 bot 的人，等於能操作這台電腦。** `access.json` 只加入信任的使用者，並維持 `allowlist` 政策。
- 管家預設可以操作整台電腦。刪除、`git push` 會先請使用者按允許；密碼、token 與金鑰不能讀取。規則在 `butler/CLAUDE.md` 與 `butler/.claude/settings.json`。
- 管家不能修改頻道名單；新增頻道需由使用者在電腦上完成。
- Skill 會影響每個 session 的行為，只使用信任的 repository。
- bot token 與 webhook 網址都是機密，外流時請立即在 Discord 重新產生。
- `.env`、`access.json`、`sessions.json` 與 webhook 資料夾已列入 `.gitignore`。

## 已知限制

- 只支援 Windows，且需登入 Windows 才能開啟 session。
- session 關閉期間的訊息不會自動補送，重新開啟後需要求它讀取歷史訊息。
- 連線檢查只在啟動時執行；Claude Code 更新後可能需要調整。

## 相關資源

- [Model Context Protocol](https://modelcontextprotocol.io/)
- [官方 Discord 外掛](https://github.com/anthropics/claude-plugins-official)

## 授權

本專案以 [MIT License](LICENSE) 授權。官方 Discord 外掛不包含在本專案內，依其自己的授權條款使用。

本專案為個人專案，與 Anthropic 及 Discord 無隸屬關係。
