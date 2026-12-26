# Skills

這個資料夾用來放 skill。**這裡目前沒有附上任何 skill**，請放入自己的，或從另一個 Git repository 安裝。

## 什麼是 skill

Skill 是一份寫給 Claude Code 的工作說明，例如「報告要怎麼寫」或「測試要怎麼跑」。寫好一次之後，每個 session 都會照著做，不需要重複說明。

啟動時只會載入每個 skill 的名稱與說明；需要用到時，才會讀取完整內容。

## 放在哪裡

每個 skill 一個資料夾，裡面必須有 `SKILL.md`：

```text
skills/
├── README.md
├── update-skills.ps1        安裝與更新
└── my-skill/                你的 skill
    ├── SKILL.md             必要：名稱、說明、步驟
    ├── references/          選用：需要時才讀的詳細規則
    ├── scripts/             選用：可重複使用的程式
    └── assets/              選用：範本、圖片
```

`SKILL.md` 的格式：

```markdown
---
name: my-skill
description: 做什麼，以及什麼時候要用。使用者說「…」時使用。
---

# 標題

1. 第一步
2. 第二步
```

`description` 決定 Claude Code 何時使用這個 skill，請寫出使用者平常會說的話。

## 安裝與更新

把 skill 放在任何一個 Git repository 的 `skills/` 之下（可以是自己 fork 的本專案，或另一個 private repository），再執行：

```powershell
.\skills\update-skills.ps1 -Repo <網址或資料夾>    # 第一次
.\skills\update-skills.ps1 -Check                    # 只列出改變
.\skills\update-skills.ps1                           # 更新
```

```text
~/.claude/skills/my-skill   ──連結──►   你的 repository/skills/my-skill
```

檔案只有一份，放在 repository；`~/.claude/skills` 裡是指向它的連結。`-Repo` 給網址時，會下載到 `myMCP` 旁邊；已經有下載好的，直接給資料夾路徑。

執行中的 session 會直接使用新的內容，不需重新啟動。在 repository 修改 skill 也會立刻生效，還沒 commit 的也一樣。其他來源的 skill 不會被修改；repository 中刪除的 skill，更新時會移除連結。

## 使用

- 照平常的方式說話，Claude Code 會依 `description` 判斷是否使用。
- 要確定有使用時，輸入 `/my-skill`，或直接說「使用 my-skill」。

## 在 Discord 打字時選 skill

每個 skill 可以有一個伺服器表情。在訊息的任何位置輸入 `:sk`，Discord 就會列出所有 skill，選了再繼續打字：

```powershell
python .\skills\skill-emojis.py --state ..\mcp\my-project --channel <頻道 ID>             # 新增 skill 後再執行一次
python .\skills\skill-emojis.py --state ..\mcp\my-project --channel <頻道 ID> --remove    # 全部移除
```

Session 收到的是 `<:skill_my_skill:ID>`，名稱在裡面，不需要修改外掛。表情上的字寫在 `SKILL.md` 開頭：

```yaml
metadata:
  label: 報告
```

需要 Python 套件 `Pillow`，bot 要有 `Create Expressions` 權限。

## 注意

- Skill 中的程式會在你的電腦上執行，只安裝信任的 repository。
- 含有工作內容的 skill 請放在 private repository。
- 不要把密碼或 token 寫進 skill。

更多說明：[Claude Code 官方文件](https://code.claude.com/docs/en/skills)
