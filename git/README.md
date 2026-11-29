# Git: From First Commit to Confident Recovery

A beginner-friendly series that takes you from "what is Git?" to working with a team on GitHub, recovering lost work and using Git in DevOps. You only need to be comfortable with a terminal, `cd` and `ls`.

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

**The core path:** start here. Each box says what you can do after those pages.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Pages 01-04<br/>save your work"] --> B["Pages 05-07<br/>read and undo"]
    B --> C["Pages 08-13<br/>work as a team"]
    C --> D["Pages 14-17<br/>release and recover"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class A,B,C,D info
```

**The DevOps path:** continue here after page 17.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    E["Pages 18-19<br/>team rules and checks"] --> F["Pages 20-22<br/>pipelines, secrets, size"]
    F --> G["Pages 23-24<br/>practise and look inside"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class E,F,G info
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

### Stage 5: Git for DevOps

| # | Page | You learn |
|---|------|-----------|
| 18 | [Branching strategies](18-branching-strategies.md) | GitHub Flow, trunk-based development, GitFlow |
| 19 | [Hooks](19-hooks.md) | Automatic checks on your computer and on a server |
| 20 | [Git in CI/CD](20-git-in-ci-cd.md) | Versions, changed files, shallow clones, ten pipeline examples |
| 21 | [Leaked secrets](21-leaked-secrets.md) | Rotate first, find every copy, clean history, prevent |
| 22 | [Large repositories](22-large-repositories.md) | Large files, worktrees, sparse checkout, submodules, LFS |

### Stage 6: Practice and deeper understanding

| # | Page | You learn |
|---|------|-----------|
| 23 | [Team project](23-team-project.md) | Feature, conflict, review, release and hotfix, with a script that checks your result |
| 24 | [How Git works inside](24-how-git-works-inside.md) | Optional: blobs, trees, commits and references |

---

## The running project: `deploy-app`

A small config file and deploy script, started on page 03. The same repository grows through the series: it gets history, branches, a conflict, a practice server, releases and recovery drills. Page 17 also uses a separate practice repository for `bisect`. **Pages 18 to 24 each create their own small practice projects**, so use a new empty folder for each page.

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
- **Pages 18 to 24** were built by a script that ran their practice steps in page order in a fresh sandbox and inserted the output. Blocks that are only for reference were not run. These pages were not run in Git Bash.
- **Also not run on pages 18 to 24:** `git filter-repo`, Git LFS and partial clone.

Newer Git versions can word some messages differently.

### Git Bash and WSL2

Pages 01 to 17 are written to work in both, though only some behaviour was checked in Git Bash. The main differences:

| Topic | Git Bash on Windows | WSL2 |
|-------|---------------------|------|
| Executable bit | Not recorded by `chmod +x`, use `git update-index --chmod=+x` | Recorded |
| Line endings | You may see `LF will be replaced by CRLF` warnings when `core.autocrlf` is `true` | No conversion by default |
| Settings | Separate from WSL2 | Separate from Git Bash |
| Paths | Look like `/c/Users/name/practice` | Look like `/home/name/practice` |

For output closest to these pages, use **WSL2**.
