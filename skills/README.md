# Skills

This folder is for skills. **No skills are included**; add your own, or install them from another Git repository.

## What a skill is

A skill is a set of work instructions for Claude Code, such as "how to write a report" or "how to run the tests". Once it is written, every session follows it, and you do not need to repeat the explanation.

On start, only the name and description of each skill are loaded. The full content is read when it is needed.

## Where to put it

Each skill has its own folder, which must contain `SKILL.md`:

```text
skills/
├── README.md
└── my-skill/                your skill
    ├── SKILL.md             required: name, description, steps
    ├── references/          optional: detailed rules, read only when needed
    ├── scripts/             optional: reusable programs
    └── assets/              optional: templates, images
```

The format of `SKILL.md`:

```markdown
---
name: my-skill
description: What it does and when to use it. Use it when the user says "...".
---

# Title

1. First step
2. Second step
```

Claude Code uses `description` to decide when to use the skill, so include the words that users normally say.

## Install and update

Put your skills under `skills/` in any Git repository (your own fork of this project, or a separate private repository), then run:

```powershell
.\powershell\update-skills.ps1 -Repo <URL or folder>    # first time
.\powershell\update-skills.ps1 -Check                   # only list the changes
.\powershell\update-skills.ps1                          # update
```

```text
~/.claude/skills/my-skill   ──link──►   your repository/skills/my-skill
```

There is only one copy of the files, in the repository; `~/.claude/skills` contains links to it. When `-Repo` is a URL, the repository is cloned next to the `myDcMcpHub` folder. If you already have a clone, give its folder path instead.

Open sessions use the new content directly, without a restart. Changes made to a skill in the repository also take effect immediately, even before they are committed. Skills from other sources are not changed. When a skill is deleted from the repository, the update removes its link.

## Use

- Talk as usual; Claude Code decides from `description` whether to use the skill.
- To make sure it is used, type `/my-skill` or say "use my-skill".

## Choose a skill while typing in Discord

Each skill can have a server emoji. Type `:sk` anywhere in a message and Discord lists all skills; choose one and continue typing:

```powershell
python .\python\skill_emojis.py             # add, redraw and remove emojis to match the skills
python .\python\skill_emojis.py --remove    # remove all of them
```

This runs automatically with `update-skills.ps1` and whenever a session is opened, so new skills need no extra setup.

The session receives `<:skill_my_skill:ID>`, which contains the name, so the plugin does not need to be changed. The text on the emoji is set at the top of `SKILL.md`:

```yaml
metadata:
  label: RPT
```

This requires the Python package `Pillow`, and the bot needs the `Create Expressions` permission.

## Notes

- Programs in a skill run on your computer. Install only from repositories you trust.
- Keep skills that contain work-related content in a private repository.
- Do not write passwords or tokens in a skill.

More information: [Claude Code documentation](https://code.claude.com/docs/en/skills)
