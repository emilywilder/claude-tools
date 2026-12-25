# claude-inventory

List every Claude Code instruction and config file on this machine, with a content hash so identical copies sort together.

**Platforms:** Linux, macOS. **Needs:** zsh, git. jq is optional: without it, the projects recorded in `~/.claude.json` are skipped, with a warning.

## Usage

```zsh
claude-inventory                              # your own files, recorded projects, and ~/src
claude-inventory ~/code ~/work                # search these folders instead of ~/src
claude-inventory > "claude-$(hostname -s).tsv"  # save it, to compare machines
```

Output is tab-separated and sorted by hash, so duplicates are next to each other:

```
01058d844a	/home/me/.claude/rules/general.md	/home/me/src/dotfiles/claude/.claude/rules/general.md
01058d844a	/home/me/src/dotfiles/claude/.claude/rules/general.md
45b983be36	/home/me/src/api/CLAUDE.md
45b983be36	/home/me/src/web/CLAUDE.md
```

| Column | Meaning |
|--------|---------|
| hash | First 10 characters of the file's git blob hash. `-` if it can't be read, such as a broken symlink |
| path | Where Claude Code finds the file |
| target | The real file, only when the path goes through a symlink. Those are links, not copies to clean up |

It's read-only and prints paths and hashes, never contents.

## What it lists

- `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md` and `.mcp.json`, at any depth in a project
- In every `.claude` folder: those Markdown files, `settings*.json`, `rules/`, `output-styles/`, `agents/`, `commands/` and each skill's `SKILL.md`, including ones that are symlinked in
- The same from `~/.claude`, or `$CLAUDE_CONFIG_DIR` when it's set
- `CLAUDE.md`, `CLAUDE.local.md` and `AGENTS.md` directly in your home folder

It doesn't list managed (organization) settings, plugins, auto memory, or files pulled in by an `@import`.
It skips `node_modules`, `.git` and worktrees in `.claude/worktrees`, unless the worktree is recorded as a project.

To see what one session loads, run `/context all` in Claude Code.
