# my_MCP

用 Discord 和 Claude Code 對話的架構說明，加上讓它穩定運作的小程式：啟動 session、檢查收不收得到訊息、發送通知。

MCP（Model Context Protocol）是讓 AI 使用外部工具的共同規格。這裡用的 Discord MCP server 是 [官方外掛](https://github.com/anthropics/claude-plugins-official)，這個 repo 沒有複製它的程式，只說明它怎麼運作。

## 架構

![architecture](docs/images/architecture.png)

- **Claude Code** 是 MCP client：啟動 server、把工具列給模型、執行模型要的工具。
- **server.ts** 是 MCP server：連上 Discord，把訊息轉給 Claude Code，也把回覆送出去。
- **notify_discord.py** 不是 MCP：用 webhook 發通知，session 沒有開也能送。

## Class diagram

server.ts 由函式組成，沒有定義 class，所以標成 `<<module>>`。

![class diagram](docs/images/class_server.png)

## Call flow

| 流程 | 圖 |
| --- | --- |
| 啟動和連線 | [flow_start](docs/images/flow_start.png) |
| 收到訊息 | [flow_inbound](docs/images/flow_inbound.png) |
| 送出回覆 | [flow_reply](docs/images/flow_reply.png) |
| 詢問同意 | [flow_permission](docs/images/flow_permission.png) |

可以編輯的原檔：[docs/class-diagrams.drawio](docs/class-diagrams.drawio)

## 檔案

```
my_MCP/
├── README.md
├── config/
│   ├── env.example               bot token 放哪裡
│   ├── access.example.json       誰可以傳訊息、開放哪些頻道
│   └── sessions.example.json     每個專案的資料夾、bot、對話
├── start/
│   ├── start-session.ps1         打開 session，接續同一個對話
│   └── check-session.ps1         檢查收不收得到訊息，結果發到 Discord
├── notify/
│   ├── notify-discord.sh         發通知的指令
│   ├── notify_discord.py         分段、加標題、送到 webhook
│   └── progress-heartbeat.sh     定時送出進度
└── docs/
    ├── class-diagrams.drawio
    └── images/
```

## 安裝（Windows）

需要：Claude Code、Bun、Python 3、Git for Windows。

1. 在 Claude Code 安裝 Discord 外掛：`/plugin install discord@claude-plugins-official`
2. 把 `config/env.example` 複製成 `~/.claude/channels/discord/.env`，填入 bot token。
3. 把 `config/sessions.example.json` 複製成 `~/.claude/channels/sessions.json`，填入專案資料夾。
4. 把 `notify/` 的檔案複製到 `~/.claude/`；webhook 網址放在 `~/.claude/discord_webhooks/default.txt`。

## 使用

```powershell
.\start\start-session.ps1 -Name my-project -New      # 第一次
.\start\start-session.ps1 -Name my-project           # 之後，接續同一個對話
.\start\start-session.ps1 -Name my-project -DryRun   # 只看會執行什麼
```

## 重新啟動時怎麼避免出錯

| 容易出錯的地方 | 處理方式 |
| --- | --- |
| 少了 `--channels`：看起來正常，但收不到訊息 | 啟動程式固定加上 |
| 沒有接續舊對話，開成新的 | 用 `--resume`；找不到舊對話時停下來，不會自己開新的 |
| 記錄的 session ID 是舊的 | 每次連線成功後，從連線紀錄讀出來更新 |
| 兩個 session 用同一個 bot，回答到對方的頻道 | 同一個 bot 已經有 session 時，不讓第二個開啟 |
| 不知道有沒有成功 | 檢查連線紀錄，把結果發到 Discord |

session 關閉時傳的訊息不會自動補送，重開後要請它讀回歷史訊息。

## 注意

- token、webhook 網址、`access.json`、`sessions.json` 都在 `.gitignore`，不要放進 repo。
- `check-session.ps1` 讀的是 Claude Code 的連線紀錄，格式沒有正式文件，Claude Code 更新後可能要調整。
