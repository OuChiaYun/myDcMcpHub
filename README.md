<div align="center">

# myMCP

**透過 Discord 遠端操作與管理 Windows 上的 [Claude Code](https://code.claude.com/docs) session**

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

myMCP 以[官方 Discord 外掛](https://github.com/anthropics/claude-plugins-official)為基礎，提供多個 Claude Code session 的管理、設定隔離、skill 同步與通知功能。使用者可從 Discord 指派工作、回應權限請求並管理 session。

## 功能

- **集中管理**：由一個專責的管家 session（Manager）接收 Discord 指令，負責啟動、停止與重新啟動其他 session。
- **版本更新**：更新 Claude Code 後，依序重新啟動執行中的 session，並接續原有對話。
- **對話接續**：依設定檔還原各專案的對話，並於啟動後驗證 Discord 連線。
- **設定隔離**：每個 session 使用獨立的設定資料夾，分別管理 bot token 與頻道允許清單。
- **Skill 同步**：從 Git repository 更新 skill，執行中的 session 無須重新啟動。
- **完整的權限請求**：於私訊中直接顯示提出請求的 session、操作目的與完整內容。
- **獨立通知**：透過 webhook 發送訊息、附件與定期進度，不依賴 session 的執行狀態。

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

**每個 session 皆具備獨立的 MCP 環境**，由下列兩部分組成：

- **MCP server**：程式碼由官方外掛統一提供，每個 session 啟動時各自執行一個獨立的程序。
- **設定資料夾**：位於 `mcp/<名稱>`，包含 bot token、頻道允許清單與接收的附件。

每個 MCP server 只讀取所屬 session 的設定，因此各 session 僅處理其允許清單中的頻道。管家 session 採用相同的架構，並額外負責管理其他 session 的生命週期。

所有設定集中於本專案的 [`mcp`](mcp/README.md) 資料夾，由 [`setup.ps1`](#安裝) 依 `.env` 自動建立。其中包含 bot token 等機密資訊，因此各 session 的設定僅存放於本機，不納入版本控制：

```text
myMCP/
├── .env                 統一的初始化設定（僅存放於本機）
├── mcp/                 所有 session 的 MCP 設定
│   ├── sessions.json    session 清單（僅存放於本機）
│   ├── butler/          管家的 bot token、允許清單與附件（僅存放於本機）
│   ├── project-a/       （僅存放於本機）
│   └── project-b/       （僅存放於本機）
└── powershell/、bash/、python/     session 管理、更新與通知工具
```

### 使用案例

![Use case diagram](docs/use-cases/use_case_diagram.png)

| 角色 | 職責 |
| --- | --- |
| User | 指派工作並回應權限請求 |
| Normal Session | 執行所屬專案的工作 |
| Manager（管家） | 執行電腦層級的工作，並管理其他 session |

各使用案例的主要流程與替代流程請參閱 [`docs/use-cases`](docs/use-cases/README.md)。

### Session 元件

下圖說明單一 session 的內部元件及其關係：

![Session architecture](docs/images/architecture.png)

| 元件 | 角色 | 說明 |
| --- | --- | --- |
| Claude Code | MCP client | 啟動 MCP server，向模型提供工具並執行工具呼叫 |
| `server.ts` | MCP server | 由官方外掛提供；連接 Discord 並雙向轉送訊息 |
| `access.json` | 存取控制 | 定義允許的使用者與頻道 |
| `notify_discord.py` | 通知程式 | 不經由 MCP，直接呼叫 Discord webhook |

MCP（Model Context Protocol）是模型與外部工具整合的開放協定。Claude Code 以子程序形式啟動 `server.ts`，雙方透過 stdin / stdout 交換 JSON-RPC 訊息，因此 **MCP server 與 session 為一對一關係，並隨 session 結束而終止**。

<details>
<summary><b>Class diagram</b></summary>

`server.ts` 以函式實作，未定義 class，圖中以 `<<module>>` 表示。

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

上述圖表的原始檔可使用 [draw.io](https://www.drawio.com/) 編輯：[`docs/class-diagrams.drawio`](docs/class-diagrams.drawio)

## 快速開始

### 系統需求

- Windows 10 / 11
- [Claude Code](https://code.claude.com/docs)
- [Bun](https://bun.sh/)：執行 Discord 外掛
- Python 3 與 [Git for Windows](https://gitforwindows.org/)：發送通知
- Discord bot 及其 token

### 安裝

1. 於 Claude Code 安裝官方 Discord 外掛：

   ```text
   /plugin install discord@claude-plugins-official
   ```

2. 取得本專案並建立 `.env`。**本專案只需 clone 一次**，所有 session 共用同一份程式：

   ```powershell
   git clone https://github.com/OuChiaYun/myMCP.git
   Set-Location myMCP
   Copy-Item .env.example .env
   notepad .env
   ```

   於 `.env` 填入 bot token、Discord 使用者 ID，以及各 session 的頻道與專案資料夾：

   ```ini
   DISCORD_BOT_TOKEN=<bot token>
   DISCORD_USER_ID=<使用者 ID>
   SESSION_butler=<頻道 ID>
   SESSION_my-project=<頻道 ID>;C:\path\to\project
   ```

3. 執行初始化：

   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass    # 僅於目前視窗允許執行 .ps1
   .\powershell\setup.ps1
   ```

   `setup.ps1` 會依 `.env` 在 `mcp` 資料夾中建立所有 session 的設定。日後新增專案或更換 token 時，修改 `.env` 並重新執行即可；其他既有設定不會被變更。

4. （選用）如需使用通知功能，請將 webhook 網址儲存於 `~/.claude/discord_webhooks/default.txt`（資料夾需自行建立）。

## 使用方式

### 管理 session

```powershell
.\powershell\session.ps1 status                 # 列出所有 session 的狀態
.\powershell\session.ps1 start my-project       # 啟動並接續對話；首次執行時建立新對話
.\powershell\session.ps1 stop my-project
.\powershell\session.ps1 restart my-project
.\powershell\session.ps1 move my-project        # 將 bot 設定移至 mcp\my-project 並重新啟動
```

`stop` 與 `restart` 預設不會中斷執行中的工作；如需強制執行，請加上 `-Force`。

### 管家 session

首次使用時，請於本機啟動並確認信任該資料夾：

```powershell
.\powershell\session.ps1 start butler
```

啟動後，即可於管家的 Discord 頻道以自然語言下達指令，例如「現在狀態」、「重啟 my-project」或「更新 skill」。可用的指令與行為規則定義於 [`butler/CLAUDE.md`](butler/CLAUDE.md)，個人化指令可新增於 `butler/CLAUDE.local.md`。

如需於登入 Windows 後自動維持管家 session 執行，可安裝排程工作：

```powershell
.\powershell\keep-butler.ps1 -Install    # 每 5 分鐘檢查一次；使用 -Remove 移除
```

### 更新 Claude Code

```powershell
.\powershell\update-sessions.ps1 -Check    # 列出使用舊版的 session
.\powershell\update-sessions.ps1           # 更新並重新啟動
.\powershell\update-sessions.ps1 -Restart  # 僅重新啟動執行中的 session，包含管家
```

Session 必須重新啟動才能套用新版本，且無法自行重新啟動，因此更新程序由獨立的程式執行：先更新 Claude Code，再逐一重新啟動 session（管家排在最後），完成後發送通知。

- 執行中或具有背景指令的 session 不會被中斷，待工作完成後才重新啟動。若等待時間超過 `-WaitMinutes`（預設 60 分鐘），該 session 將維持舊版本，並於通知中列出。
- 若更新失敗，則不會重新啟動任何 session。

### 更新 skill

```powershell
.\powershell\update-skills.ps1 -Repo <網址或資料夾>    # 首次安裝
.\powershell\update-skills.ps1 -Check             # 僅列出變更
.\powershell\update-skills.ps1                    # 更新
```

Skill 檔案僅保留 repository 中的單一副本，`~/.claude/skills/` 以連結指向 `skills/<名稱>/`，供所有 session 共用。本專案不包含 skill，目錄結構與撰寫方式請參閱 [`skills/README.md`](skills/README.md)。

### 完整的權限請求

```powershell
python python\permission_text.py          # 套用；--check 檢查狀態，--undo 還原
```

套用後的訊息格式如下：

```text
[my-project] 要你同意：Bash
做什麼：Push the branch
內容：
command: git push origin feature/a
```

此修改僅調整官方外掛的顯示文字，不影響權限確認流程。官方外掛更新後需重新套用。

### 發送通知

於 Git Bash 執行：

```bash
bash/notify-discord.sh "建置完成"
bash/notify-discord.sh "測試報告" report.pdf
```

超過 Discord 長度上限的訊息會自動分段。如需附加自訂內容（例如頁尾），可建立 `~/.claude/notify_extra.py`；可用的函式請參閱 `notify_discord.py` 開頭的說明。

### 定期回報進度

```bash
echo "已完成 3 / 10" > ~/.claude/progress/current.md
bash/progress-heartbeat.sh start    # 預設每 20 分鐘發送一次
bash/progress-heartbeat.sh stop
```

首次使用前，請先建立 `~/.claude/progress/` 資料夾。發送間隔可透過環境變數 `INTERVAL`（單位為秒）調整；如需發送至其他頻道，請將該頻道的 webhook 網址儲存於 `~/.claude/discord_webhooks/_progress.txt`。

## 設定

所有 session 的 MCP 設定集中於 `mcp` 資料夾，由 `setup.ps1` 依 `.env` 建立，並可於建立後手動調整：

```text
mcp/
├── sessions.json        各 session 的專案資料夾、設定資料夾與對話 ID
├── butler/
│   ├── .env             bot token
│   ├── access.json      允許的使用者與頻道
│   └── inbox/           接收的附件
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
| `folder` | 專案資料夾的路徑 |
| `stateDir` | `mcp` 下的設定資料夾，包含 `.env` 與 `access.json`；亦可指定完整路徑 |
| `sessionId` | 要接續的對話 ID，由連線檢查自動更新 |

### 已讀回應表情

Session 收到訊息時，bot 可自動加上表情符號作為已讀回應。各專案可於 `.claude/settings.local.json`（或共用的 `.claude/settings.json`）個別設定：

```json
{
  "env": {
    "DISCORD_ACK_REACTION": "👍"
  }
}
```

設定於透過 `session.ps1` 啟動或重新啟動 session 時生效：

- 空字串：停用已讀回應。
- 未設定：沿用 `access.json` 的 `ackReaction`。
- 自訂表情：使用 `<:名稱:ID>` 格式。

### 多個 session

每個 session 應使用不同的 `stateDir`，並於各自的 `access.json` 中僅列出所屬頻道。來自允許清單以外頻道的訊息將被忽略。`setup.ps1` 建立的頻道預設須提及（@）bot 才會處理訊息；如不需提及，請將 `requireMention` 改為 `false`。

建議將外掛的預設設定位置 `~/.claude/channels/discord` 保持空白。如此一來，未指定設定的 session 會因缺少 token 而無法連線，可避免誤用其他 session 的頻道。

`.env` 中的 bot 由所有 session 共用。如需為特定 session 指定不同的 bot，請將 `mcp/<名稱>/.env` 的內容改為 `DISCORD_BOT_TOKEN=<token>`（移除首行註解），`setup.ps1` 即不會覆寫該設定。

多個 session 共用同一個 bot 時，私訊會傳送至所有允許該使用者的 session。因此建議以頻道進行對話，私訊僅用於權限請求。

## 專案結構

```text
myMCP/
├── mcp/                          所有 session 的 MCP 設定
│   ├── README.md                 資料夾結構說明
│   └── access.example.json       頻道允許清單的範本
├── powershell/                   PowerShell 指令
│   ├── setup.ps1                 依 .env 建立所有 session 的設定
│   ├── session.ps1               啟動、停止、重新啟動、查詢狀態與移動設定
│   ├── start-session.ps1         於目前的視窗啟動 session
│   ├── check-session.ps1         驗證 Discord 連線
│   ├── update-sessions.ps1       更新 Claude Code 並重新啟動 session
│   ├── close-terminals.ps1       關閉閒置的終端機視窗
│   ├── keep-butler.ps1           維持管家 session 執行
│   └── update-skills.ps1         安裝與更新 skill
├── bash/                         Git Bash 指令
│   ├── notify-discord.sh         發送通知
│   └── progress-heartbeat.sh     定期回報進度
├── python/                       Python 程式
│   ├── notify_discord.py         處理通知的格式、分段與附件
│   ├── permission_text.py        顯示完整的權限請求
│   └── skill_emojis.py           同步 Discord 表情與 skill
├── butler/
│   ├── CLAUDE.md                 管家的指令與行為規則
│   └── .claude/settings.json     管家的權限設定
├── skills/                       skill 的目錄結構與撰寫說明
├── .env.example                  初始化設定的範本
├── docs/                         架構圖與使用案例
└── LICENSE
```

## 安全性

- **存取權限**：能傳送訊息給 bot 的使用者，即具備操作該電腦的能力。`access.json` 應僅加入受信任的使用者，並維持 `allowlist` 政策。
- **管家權限**：管家預設可操作整台電腦。執行刪除與 `git push` 前須經使用者核准，並禁止讀取密碼、token 與金鑰。相關規則定義於 `butler/CLAUDE.md` 與 `butler/.claude/settings.json`。
- **頻道允許清單**：管家不得修改允許清單，新增頻道須由使用者於本機完成。
- **Skill 來源**：Skill 會影響所有 session 的行為，請僅使用受信任的 repository。
- **機密資訊**：bot token 與 webhook 網址皆屬機密，如有外洩，請立即於 Discord 重新產生。
- **版本控制**：`.env`、`access.json`、`sessions.json` 與 `mcp` 中各 session 的資料夾已列入 `.gitignore`。

## 已知限制

- 僅支援 Windows，且須登入 Windows 後才能啟動 session。
- Session 停止期間的訊息不會自動補送，重新啟動後須指示其讀取歷史訊息。
- 連線檢查僅於啟動時執行，且可能需隨 Claude Code 版本更新而調整。

## 相關資源

- [Model Context Protocol](https://modelcontextprotocol.io/)
- [官方 Discord 外掛](https://github.com/anthropics/claude-plugins-official)

## 授權

本專案以 [MIT License](LICENSE) 授權。官方 Discord 外掛不包含於本專案，其使用依該外掛的授權條款規範。

本專案為個人專案，與 Anthropic 及 Discord 無任何隸屬關係。
