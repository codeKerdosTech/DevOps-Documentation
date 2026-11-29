# Git: From First Commit to Confident Recovery

A beginner-friendly series that takes you from "what is Git?" to working with a team on GitHub and recovering lost work. You only need to be comfortable with a terminal, `cd` and `ls`.

Read the pages **in number order**. Each one builds on the last. To look something up quickly, use the **[cheat sheet](cheatsheet.md)**.

---

## How every page works

1. **A problem** you will actually meet.
2. **A simple picture** that explains the idea.
3. **Hands-on steps** with commands and their output.
4. **Common mistakes** and how to fix them.
5. **Words to remember, exercises and a quick recap.**

DevOps examples appear where they fit naturally.

---

## The path

**Follow the arrows.** Four stages, in order.

```mermaid
flowchart LR
    A["Foundations<br/>pages 01-04"] --> B["Daily work<br/>pages 05-07"]
    B --> C["Branches and teams<br/>pages 08-13"]
    C --> D["Intermediate<br/>pages 14-17"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A start
    class B,C proc
    class D ok
```

### Stage 1: Foundations

| # | Page | You learn |
|---|------|-----------|
| 01 | [What is Git](01-what-is-git.md) | Version control, commits, Git compared with GitHub |
| 02 | [Install and configure](02-install-and-configure.md) | Identity, config levels, aliases, line endings, Git Bash and WSL2 |
| 03 | [Your first repository](03-first-repository.md) | `init`, `status`, `add`, `commit`, good messages |
| 04 | [The three areas](04-three-areas.md) | Working tree, staging area, repository, `diff`, `add -p` |

### Stage 2: Daily work

| # | Page | You learn |
|---|------|-----------|
| 05 | [History and changes](05-history-and-changes.md) | `log`, `show`, `diff`, `blame` |
| 06 | [Ignoring and managing files](06-ignoring-and-managing-files.md) | `.gitignore`, `rm`, `mv`, accidental secrets |
| 07 | [Undoing things](07-undoing-things.md) | `restore`, `reset`, `revert`, `amend`, `clean` |

### Stage 3: Branches and teams

| # | Page | You learn |
|---|------|-----------|
| 08 | [Branches](08-branches.md) | `branch`, `switch`, `HEAD`, detached HEAD |
| 09 | [Merging](09-merging.md) | Fast-forward, merge commits, squash |
| 10 | [Merge conflicts](10-merge-conflicts.md) | Reading, resolving and aborting |
| 11 | [Remote repositories](11-remote-repositories.md) | `clone`, `fetch`, `pull`, `push` |
| 12 | [Authentication](12-authentication.md) | SSH keys, tokens, credential helpers |
| 13 | [Pull requests](13-pull-requests.md) | Reviews, forks, protected branches |

### Stage 4: Intermediate

| # | Page | You learn |
|---|------|-----------|
| 14 | [Rebase](14-rebase.md) | Rebase compared with merge, interactive rebase, safe force-push |
| 15 | [Stash and cherry-pick](15-stash-and-cherry-pick.md) | Pausing work, copying a fix |
| 16 | [Tags and releases](16-tags-and-releases.md) | Annotated tags, semantic versioning, `describe` |
| 17 | [Recovery and debugging](17-recovery-and-debugging.md) | `reflog`, `fsck`, `bisect` |

### Planned for later

Branching strategies, hooks, Git in CI/CD, leaked secrets, large repositories, a complete team project and how Git works inside.

---

## The running project: `deploy-app`

A small config file and deploy script, started on page 03. The same repository grows through the series: it gets history, branches, a conflict, a practice server, releases and recovery drills. Page 17 also uses a separate practice repository for `bisect`.

> **Follow the pages in order and run every step**, including the clean-up lines. If you skip some, your file contents and history will differ from the pages.

---

## Before you start

| Topic | Page |
|-------|------|
| Terminal, shell and bash | [Linux fundamentals 03](../linux/fundamentals/03-terminal-shell-bash.md) |
| Paths | [Linux fundamentals 05](../linux/fundamentals/05-paths.md) |
| Editing a file | [nano](../linux/editors/nano.md) or [vim](../linux/editors/vim.md) |

Use an **empty practice folder**, such as `~/practice`. Never practise in a repository that matters. In particular, `reset --hard`, `clean -f` and force-push can destroy work.

---

## Conventions

| You see | It means |
|---------|----------|
| **Input file** (`name`) | The contents a file must have at that point |
| **Command** | What you type |
| **Sample Output** | What you should see |
| An unlabelled command block | Setup or clean-up that prints nothing important, or a reference example |
| `devops`, `/home/devops/practice`, `Dev Student`, `Asha Ops` | Example names and paths. Yours will differ |

**Commit IDs, dates and SSH keys will differ on your machine.** Where a command on a page contains a commit ID, use **your** ID.

---

## How the examples were tested

- The local Git outputs come from real runs with **Git 2.34.1 on Ubuntu 22.04 under WSL2**, in a temporary sandbox with no network. Fixed commit times and example identities were used.
- **Local bare repositories** stood in for GitHub.
- Sandbox paths and file owner names were replaced with the example names above. Progress lines were left out. On page 17, one long output is shortened and says so.
- Some **Git Bash** behaviour (Git 2.56 for Windows) was checked as well: the missing executable bit and the `not a git repository` message.
- **Not run:** anything on the GitHub website, connections to GitHub, the `gh` commands, install commands, `ssh-agent`, GitHub Actions and Docker examples, and a few short reference commands shown inside tables or tips. Pages 12 and 13 say so near the top.

Newer Git versions can word some messages differently.

### Git Bash and WSL2

The series works in both. The main differences:

| Topic | Git Bash on Windows | WSL2 |
|-------|---------------------|------|
| Executable bit | Not recorded by `chmod +x`, use `git update-index --chmod=+x` | Recorded |
| Line endings | You may see `LF will be replaced by CRLF` warnings when `core.autocrlf` is `true` | No conversion by default |
| Settings | Separate from WSL2 | Separate from Git Bash |
| Paths | Look like `/c/Users/name/practice` | Look like `/home/name/practice` |

For output closest to these pages, use **WSL2**.
