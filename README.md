<div align="center">

# myDcMcpHub

**Operate and manage [Claude Code](https://code.claude.com/docs) sessions on Windows remotely through Discord**

[![License: MIT](https://img.shields.io/badge/License-MIT-2ea44f?style=for-the-badge)](LICENSE)
[![Status: experimental](https://img.shields.io/badge/Status-Experimental-f59e0b?style=for-the-badge)](#known-limitations)
[![Last commit](https://img.shields.io/github/last-commit/OuChiaYun/myDcMcpHub?style=for-the-badge&color=0066CC)](https://github.com/OuChiaYun/myDcMcpHub/commits/main)

![Claude Code](https://img.shields.io/badge/Claude_Code-D97757?style=flat-square&logo=claude&logoColor=white)
![MCP](https://img.shields.io/badge/MCP-000000?style=flat-square&logo=modelcontextprotocol&logoColor=white)
![Discord](https://img.shields.io/badge/Discord-5865F2?style=flat-square&logo=discord&logoColor=white)
![Windows](https://img.shields.io/badge/Windows_10_%7C_11-0078D4?style=flat-square)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square)
![Python](https://img.shields.io/badge/Python-3-3776AB?style=flat-square&logo=python&logoColor=white)
![Bun](https://img.shields.io/badge/Bun-14151A?style=flat-square&logo=bun&logoColor=white)

[Quick start](#quick-start) · [Architecture](#architecture) · [Configuration](#configuration) · [Security](#security)

</div>

---

myDcMcpHub builds on the [official Discord plugin](https://github.com/anthropics/claude-plugins-official) and adds management of multiple Claude Code sessions, isolated settings, skill synchronization and notifications. From Discord, you can assign work, answer permission requests and manage sessions.

## Features

- **Central management**: a dedicated butler session (the Manager) receives commands from Discord and starts, stops and restarts the other sessions.
- **Version updates**: after Claude Code is updated, open sessions are restarted one by one and continue their conversations.
- **Conversation continuity**: each project's conversation is restored on start, and the Discord connection is then verified.
- **Single settings file**: the names, project folders, channels and bot token of all sessions are kept in `sessions.json`.
- **Skill synchronization**: skills are updated from a Git repository without restarting open sessions.
- **Complete permission requests**: a direct message shows which session is asking, what for, and the content of the request.
- **Permissions and roles**: each session has one permission (what it may do) and any number of roles (how it works), so only the butler can manage other sessions.
- **Independent notifications**: messages, attachments and periodic progress reports are sent through a webhook, regardless of the state of the session.

## Architecture

```mermaid
flowchart LR
    D[Discord]
    F[(sessions.json)]
    subgraph S1[Butler]
        M1[MCP server] <--> B[session]
    end
    subgraph S2[Project A]
        M2[MCP server] <--> P1[session]
    end
    subgraph S3[Project B]
        M3[MCP server] <--> P2[session]
    end
    D <--> M1
    D <--> M2
    D <--> M3
    F -.-> S1
    F -.-> S2
    F -.-> S3
```

**All settings are kept in one file, `sessions.json`**. Each block in the file corresponds to one session:

- **Start**: `session.ps1 start` opens each session using the name, project folder and channels in its block.
- **Isolation**: each session runs its own MCP server, which handles only the channels listed in that session's block.
- **Butler**: the butler session has the same structure and also manages the life cycle of the other sessions.
- **Permissions and roles**: each block names the permission and the roles of the session; they are applied on start. See [Permissions and roles](#permissions-and-roles).

### Use cases

![Use case diagram](docs/use-cases/use_case_diagram.png)

| Actor | Responsibility |
| --- | --- |
| User | Assigns work and answers permission requests |
| Normal Session | Does the work of its own project |
| Manager (butler) | Does work on the computer itself and manages the other sessions |

For the basic and alternative flows of each use case, see [`docs/use-cases`](docs/use-cases/README.md).

### Session components

The following diagram shows the components of a single session and how they relate:

![Session architecture](docs/images/architecture.png)

| Component | Role | Description |
| --- | --- | --- |
| Claude Code | MCP client | Starts the MCP server, offers its tools to the model and runs the tool calls |
| `server.ts` | MCP server | Provided by the official plugin; connects to Discord and forwards messages in both directions |
| `access.json` | Access control | Defines the allowed users and channels |
| `notify_discord.py` | Notification script | Calls the Discord webhook directly, without MCP |

MCP (Model Context Protocol) is an open protocol for connecting models to external tools. Claude Code starts `server.ts` as a child process, and the two exchange JSON-RPC messages over stdin / stdout. Therefore **each session has exactly one Discord MCP server, which ends when the session ends**.

<details>
<summary><b>Class diagram</b></summary>

`server.ts` is written with functions and defines no classes, so the diagram marks it as `<<module>>`.

![Class diagram](docs/images/class_server.png)

</details>

<details>
<summary><b>Call flow: start and connect</b></summary>

![Start](docs/images/flow_start.png)

</details>

<details>
<summary><b>Call flow: receive a message</b></summary>

![Inbound message](docs/images/flow_inbound.png)

</details>

<details>
<summary><b>Call flow: send a reply</b></summary>

![Reply](docs/images/flow_reply.png)

</details>

<details>
<summary><b>Call flow: permission request</b></summary>

![Permission request](docs/images/flow_permission.png)

</details>

The source of these diagrams can be edited with [draw.io](https://www.drawio.com/): [`docs/class-diagrams.drawio`](docs/class-diagrams.drawio)

## Quick start

### Requirements

- Windows 10 / 11
- [Claude Code](https://code.claude.com/docs)
- [Bun](https://bun.sh/): runs the Discord plugin
- Python 3 and [Git for Windows](https://gitforwindows.org/): send notifications
- A Discord bot and its token

### Installation

1. Install the official Discord plugin in Claude Code:

   ```text
   /plugin install discord@claude-plugins-official
   ```

2. Get this project and create the settings file `sessions.json`. **Clone the project only once**; all sessions share the same copy:

   ```powershell
   git clone https://github.com/OuChiaYun/myDcMcpHub.git
   Set-Location myDcMcpHub
   Copy-Item sessions.example.json sessions.json
   notepad sessions.json
   ```

   In `sessions.json`, enter the bot token, your Discord user ID, and the project folder and channels of each session. The example file lists every available setting; delete the sessions and optional fields you do not need. The fields are described in [Configuration](#configuration).

3. Start all sessions:

   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass    # allow .ps1 files in this window only
   .\powershell\session.ps1 start
   ```

   On the first start, confirm in each window that you trust the project folder.

4. (Optional) To use notifications, save the webhook URL in `~/.claude/discord_webhooks/default.txt` (create the folder yourself).

## Usage

### Manage sessions

```powershell
.\powershell\session.ps1 status                 # show the status of all sessions
.\powershell\session.ps1 start                  # start every stopped session in sessions.json
.\powershell\session.ps1 start my-project       # start and continue the conversation; the first run creates a new one
.\powershell\session.ps1 stop my-project
.\powershell\session.ps1 restart my-project
```

By default, `stop` and `restart` do not interrupt a session that is working. Add `-Force` to do it anyway.

### The butler session

For the first use, start it on the computer and confirm that you trust the folder:

```powershell
.\powershell\session.ps1 start butler
```

You can then give commands in natural language in the butler's Discord channel, for example "show the current status", "restart my-project" or "update the skills". The available commands are defined in [`roles/manager/rules.md`](roles/manager/rules.md) and the limits in [`permissions/admin/rules.md`](permissions/admin/rules.md) (in Traditional Chinese). Add your own commands in `butler/CLAUDE.local.md`.

To keep the butler session running automatically after you sign in to Windows, install the scheduled task:

```powershell
.\powershell\keep-butler.ps1 -Install    # checks every 5 minutes; use -Remove to remove it
```

### Update Claude Code

```powershell
.\powershell\update-sessions.ps1 -Check    # list the sessions that use an old version
.\powershell\update-sessions.ps1           # update and restart
.\powershell\update-sessions.ps1 -Restart  # only restart the open sessions, including the butler
```

A session must be restarted to use a new version, and it cannot restart itself. The update is therefore done by a separate program: it updates Claude Code, restarts the sessions one by one (the butler last), and sends a notification when it is finished.

- A session that is working or has background commands is not interrupted; it is restarted when its work is done. If this takes longer than `-WaitMinutes` (60 minutes by default), the session keeps the old version and is listed in the notification.
- If the update fails, no session is restarted.

### Update skills

```powershell
.\powershell\update-skills.ps1 -Repo <URL or folder>    # first installation
.\powershell\update-skills.ps1 -Check                   # only list the changes
.\powershell\update-skills.ps1                          # update
```

Only one copy of each skill is kept, in the repository. `~/.claude/skills/` contains links to `skills/<name>/`, shared by all sessions. This project does not include any skills; for the folder structure and how to write one, see [`skills/README.md`](skills/README.md).

### Complete permission requests

```powershell
python python\permission_text.py          # apply; --check shows the state, --undo restores the original
```

The message then has the following format. Its labels are in Traditional Chinese and mean "asks for your approval", "purpose" and "content":

```text
[my-project] 要你同意：Bash
做什麼：Push the branch
內容：
command: git push origin feature/a
```

This changes only the text shown by the official plugin, not how permissions are confirmed. Apply it again after the official plugin is updated.

### Send notifications

Run in Git Bash:

```bash
bash/notify-discord.sh "Build finished"
bash/notify-discord.sh "Test report" report.pdf
```

Messages longer than Discord's limit are split automatically. To add your own content, such as a footer, create `~/.claude/notify_extra.py`; the available functions are described at the top of `notify_discord.py`.

### Report progress periodically

```bash
echo "3 / 10 done" > ~/.claude/progress/current.md
bash/progress-heartbeat.sh start    # sends every 20 minutes by default
bash/progress-heartbeat.sh stop
```

Before the first use, create the folder `~/.claude/progress/`. The interval can be changed with the environment variable `INTERVAL` (in seconds). To send the reports to another channel, save that channel's webhook URL in `~/.claude/discord_webhooks/_progress.txt`.

## Configuration

`sessions.json` is the only settings file. It is copied from [`sessions.example.json`](sessions.example.json) and stays on your computer:

```json
{
  "token": "<bot token>",
  "userId": "<Discord user ID>",
  "sessions": {
    "butler": {
      "permission": "admin",
      "roles": ["manager"],
      "folder": "butler",
      "channels": ["<channel ID>"]
    },
    "my-project": {
      "permission": "normal",
      "roles": ["developer"],
      "folder": "C:/path/to/project",
      "channels": ["<channel ID>"]
    }
  }
}
```

Each name in `sessions` is the name of a session. To add a session, add a block and run `session.ps1 start <name>`. After changing an existing session, restart only that session.

### Shared settings

| Field | Required | Description |
| --- | --- | --- |
| `token` | Yes | The bot token shared by all sessions |
| `userId` | Yes | The ID of the Discord user who may operate the sessions |
| `dataDir` | No | Where runtime data is kept; `~/.claude/channels/myMCP` by default (the project's former name) |

### Settings of each session

| Field | Required | Description |
| --- | --- | --- |
| `permission` | No | What the session may do: `normal` (default) or `admin`. The butler needs `admin` |
| `roles` | No | How the session works; several are allowed, none by default. The butler needs `["manager"]` |
| `folder` | Yes | The project folder; use `/` in paths. Relative paths start from this project |
| `channels` | Yes | The IDs of the channels to handle; more than one is allowed |
| `requireMention` | No | Whether a message must mention (@) the bot to be handled; `true` by default |
| `ackReaction` | No | The reaction added to a received message; 👀 by default. An empty string turns it off; custom emojis use the format `<:name:ID>` |

The official plugin requires a separate settings folder for each session, so these folders are generated in `dataDir` from `sessions.json` on start. They also hold received attachments and the conversation ID. The files are managed by the scripts and do not need to be edited.

### Permissions and roles

The **permission** decides what a session may do, and Claude Code enforces it. A **role** describes how the session works and is text only, so it can never allow anything. The rules in `common.md` apply to every session.

| Action | `normal` | `admin` |
| --- | --- | --- |
| Work on its own project, commit, reply, send notifications | Yes | Yes |
| Change another project that the user mentions | Yes | Yes |
| Delete files, `git push`, discard uncommitted changes | Asks first | Asks first |
| Show, start, stop, restart or update sessions; update skills | No | Yes |
| Change myDcMcpHub, including the permissions and roles | No | Yes |
| Read or change `sessions.json`, tokens and keys | No | No |

| Role | Workflow |
| --- | --- |
| `manager` | The butler: manages sessions with fixed commands |
| `developer` | Software development: cause, design for approval, branch, test, change, verify, report |
| `rd` | Research and experiments: question, plan for approval, trial run, full run, analysis, report |

- **One permission, any number of roles**: for example `"roles": ["developer", "rd"]`. A session without a role follows only its permission and the rules of its project.
- **Safe default**: a session without `permission` gets `normal`. An unknown permission or role stops the start with an error.
- **One folder each**: a new role is a folder `roles/<name>/` with `rules.md`. A new permission is a folder `permissions/<name>/` with `rules.md` and `settings.json` (settings of Claude Code; `{repo}` stands for the folder of this project).
- **Changes** take effect when the session is restarted.

A project's own `CLAUDE.md` still applies, but it cannot allow what the permission forbids.

### Multiple sessions

Assign each channel to one session only. Messages from channels that are not listed are ignored.

Keep the plugin's default settings location, `~/.claude/channels/discord`, empty. A session started without its own settings then has no token and cannot connect, so it cannot use another session's channels by mistake.

All sessions share one bot, so a direct message reaches every session that allows the user. Use channels for conversations and direct messages only for permission requests.

## Project structure

```text
myDcMcpHub/
├── powershell/                   PowerShell commands
│   ├── session.ps1               start, stop, restart and show the status
│   ├── settings.ps1              read and check sessions.json
│   ├── start-session.ps1         start a session in the current window
│   ├── check-session.ps1         verify the Discord connection
│   ├── update-sessions.ps1       update Claude Code and restart the sessions
│   ├── close-terminals.ps1       close idle terminal windows
│   ├── keep-butler.ps1           keep the butler session running
│   └── update-skills.ps1         install and update skills
├── bash/                         Git Bash commands
│   ├── notify-discord.sh         send a notification
│   └── progress-heartbeat.sh     report progress periodically
├── python/                       Python programs
│   ├── notify_discord.py         format, split and attach files to notifications
│   ├── permission_text.py        show complete permission requests
│   └── skill_emojis.py           keep Discord emojis in step with the skills
├── common.md                     rules of every session
├── permissions/                  what a session may do
│   ├── normal/                   rules.md, settings.json
│   └── admin/                    rules.md, settings.json
├── roles/                        how a session works
│   ├── manager/                  rules.md
│   ├── developer/                rules.md
│   └── rd/                       rules.md
├── butler/                       working folder of the butler session
├── skills/                       folder structure of skills and how to write them
├── sessions.example.json         example settings file with every available setting
├── docs/                         architecture diagrams and use cases
└── LICENSE
```

## Security

- **Access**: anyone who can send messages to the bot can operate the computer. Enter only your own ID in `userId`.
- **Butler permissions**: by default, the butler can operate the whole computer. It needs the user's approval before deleting anything or running `git push`, and it must not read passwords, tokens or keys. These rules are defined in `permissions/admin/`.
- **Limits of permissions**: permissions prevent mistakes and ordinary misuse. All sessions run under the same Windows account, so they are not a complete barrier against deliberate circumvention.
- **Channel allowlist**: the butler must not change the allowlist; the user adds channels on the computer.
- **Skill sources**: skills affect the behavior of all sessions. Use only repositories you trust.
- **Secrets**: the bot token and webhook URLs are secrets. If one is leaked, regenerate it in Discord immediately.
- **Version control**: `sessions.json` contains the bot token and is listed in `.gitignore`.

## Known limitations

- Only Windows is supported, and sessions can start only after you sign in to Windows.
- Messages sent while a session is stopped are not delivered later. After a restart, tell the session to read the message history.
- The connection is checked only on start, and the check may need changes when Claude Code is updated.

## Related resources

- [Model Context Protocol](https://modelcontextprotocol.io/)
- [Official Discord plugin](https://github.com/anthropics/claude-plugins-official)

## License

This project is released under the [MIT License](LICENSE). The official Discord plugin is not included and is subject to its own license.

This is a personal project and is not affiliated with Anthropic or Discord.
