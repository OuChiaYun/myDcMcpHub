# mcp

所有 session 的 MCP 設定。每個 session 各有一個資料夾，由 `powershell/setup.ps1` 依 `.env` 自動建立：

```text
mcp/
├── sessions.json          各 session 的專案資料夾、設定資料夾與對話 ID
├── butler/
│   ├── .env               bot token
│   ├── access.json        允許的使用者與頻道
│   └── inbox/             接收的附件
└── <專案名稱>/            結構相同
```

上述檔案包含機密資訊，僅存放於本機，已由 `.gitignore` 排除。Repository 中只有本說明與範本 `access.example.json`。
