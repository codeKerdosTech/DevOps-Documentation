# Git Cheat Sheet

Find your task, then follow the link to learn why it works. Words in `<angle brackets>` are yours to replace.

⚠️ marks a command that can **lose work** or affect other people. Run `git status` first.

Back to the [series index](README.md).

---

## Setup ([page 02](02-install-and-configure.md))

| Task | Command |
|------|---------|
| Set your name | `git config --global user.name "<name>"` |
| Set your email | `git config --global user.email "<email>"` |
| Default branch name | `git config --global init.defaultBranch main` |
| Where does a setting come from | `git config --list --show-origin` |

## Start ([pages 03](03-first-repository.md) and [11](11-remote-repositories.md))

| Task | Command |
|------|---------|
| New repository | `git init` |
| Copy an existing one | `git clone <url>` |

## Save work ([page 04](04-three-areas.md))

| Task | Command |
|------|---------|
| What is going on | `git status` or `git status --short` |
| Stage a file | `git add <file>` |
| Stage chosen pieces | `git add -p` |
| See unstaged changes | `git diff` |
| See staged changes | `git diff --staged` |
| Commit | `git commit -m "<message>"` |
| Stage tracked files and commit | `git commit -am "<message>"` |

## Look at history ([page 05](05-history-and-changes.md))

| Task | Command |
|------|---------|
| Short log | `git log --oneline` |
| All branches as a graph | `git log --oneline --graph --all` |
| Changes in each commit | `git log -p` |
| Commits touching a file | `git log --oneline -- <file>` |
| When text appeared or vanished | `git log -S "<text>"` |
| One commit | `git show <id>` |
| An old version of a file | `git show <id>:<file>` |
| Who last changed each line | `git blame <file>` |

## Files ([page 06](06-ignoring-and-managing-files.md))

| Task | Command |
|------|---------|
| Why is this ignored | `git check-ignore -v <file>` |
| Stop tracking, keep the file | `git rm --cached <file>` |
| Rename | `git mv <old> <new>` |
| Delete | `git rm <file>` |

## Branches and merging ([pages 08](08-branches.md) to [10](10-merge-conflicts.md))

| Task | Command |
|------|---------|
| List | `git branch` |
| Create and switch | `git switch -c <name>` |
| Switch | `git switch <name>` |
| Delete a merged branch | `git branch -d <name>` |
| ⚠️ Force delete | `git branch -D <name>` |
| Merge into the current branch | `git merge <name>` |
| Cancel a conflicted merge | `git merge --abort` |
| List conflicted files | `git diff --name-only --diff-filter=U` |
| Mark resolved | `git add <file>` then `git commit` |

## Remotes ([page 11](11-remote-repositories.md))

| Task | Command |
|------|---------|
| Show remotes | `git remote -v` |
| Add a remote | `git remote add origin <url>` |
| Download without changing files | `git fetch` |
| What is new on the server | `git log --oneline HEAD..origin/main` |
| Update, only if no merge is needed | `git pull --ff-only` |
| Update by rebasing your commits | `git pull --rebase` |
| First push of a branch | `git push -u origin <branch>` |
| ⚠️ Delete a remote branch | `git push origin --delete <branch>` |
| Remove stale bookmarks | `git fetch --prune` |

## Rebase, stash, cherry-pick ([pages 14](14-rebase.md) and [15](15-stash-and-cherry-pick.md))

| Task | Command |
|------|---------|
| Rebase onto main | `git rebase main` |
| Tidy the last 3 commits | `git rebase -i HEAD~3` |
| Continue or cancel | `git rebase --continue`, `git rebase --abort` |
| ⚠️ Push a rewritten branch of your own | `git push --force-with-lease` |
| Shelve work, including new files | `git stash push -u -m "<note>"` |
| List and restore | `git stash list`, `git stash pop` |
| Copy a commit | `git cherry-pick -x <id>` |

## Tags ([page 16](16-tags-and-releases.md))

| Task | Command |
|------|---------|
| Create a release tag | `git tag -a v1.0.0 -m "<message>"` |
| Push one tag | `git push origin v1.0.0` |
| Version name for a build | `git describe --tags --always` |
| Sort versions | `git tag --sort=v:refname` |

## Hooks ([page 19](19-hooks.md))

| Task | Command |
|------|---------|
| Make a hook runnable | `chmod +x .git/hooks/<hook-name>` |
| Use hooks kept in the repository, read them first | `git config core.hooksPath .githooks` |
| ⚠️ Skip commit checks | `git commit --no-verify` |

## Pipelines ([page 20](20-git-in-ci-cd.md))

| Task | Command |
|------|---------|
| Full commit ID | `git rev-parse HEAD` |
| Files a branch changed | `git diff --name-only origin/main...HEAD` |
| Is the working tree clean, empty output means yes | `git status --porcelain` |
| Is a commit part of main | `git merge-base --is-ancestor <commit> origin/main` |
| Does a tag exist on the server | `git ls-remote --exit-code --tags origin refs/tags/<tag>` |
| Is this a shallow clone | `git rev-parse --is-shallow-repository` |
| Get the missing history of a shallow clone | `git fetch --unshallow --tags` |
| Commits on each side of two branches | `git rev-list --left-right --count main...<branch>` |

## Large repositories ([page 22](22-large-repositories.md))

| Task | Command |
|------|---------|
| Repository size | `git count-objects -vH` |
| Second folder with a new branch | `git worktree add -b <branch> <folder> main` |
| Remove that folder | `git worktree remove <folder>` |
| Show only some folders | `git sparse-checkout init --cone`, then `git sparse-checkout set <folder>` |
| Set up submodules after a clone | `git submodule update --init --recursive` |

## Look inside ([page 24](24-how-git-works-inside.md))

| Task | Command |
|------|---------|
| Type of an object | `git cat-file -t <id>` |
| Content of an object | `git cat-file -p <id>` |

## Find and recover ([page 17](17-recovery-and-debugging.md))

| Task | Command |
|------|---------|
| Where have I been | `git reflog` |
| Bring back a lost commit | `git branch rescued <id>` |
| Find the commit that broke something | `git bisect start`, then `bad` and `good` |
| Which tags contain a commit | `git tag --contains <id>` |

---

## Fix common problems

### I want to discard my edits to a file
⚠️ Cannot be recovered.
```bash
git restore <file>
```

### I staged something by mistake
Your edits stay in the file.
```bash
git restore --staged <file>
```

### I need to fix my last commit message
Only if **not pushed**.
```bash
git commit --amend -m "<better message>"
```

### I forgot a file in my last commit
Only if **not pushed**.
```bash
git add <file>
git commit --amend --no-edit
```

### I want to undo my last commit but keep the changes
Only if **not pushed**.
```bash
git reset --soft HEAD~1
```

### I need to undo a commit that is already pushed
```bash
git revert <id>
```
For a merge commit, usually `git revert -m 1 <id>`.

### I committed to the wrong branch
These steps assume the commit is the **latest** one, **not pushed**, and `git status` is **clean**.

**It belongs on a new branch** (you are on `main`):
```bash
git branch feature/x
git reset --hard HEAD~1      # ⚠️ moves main back
git switch feature/x
```

**It belongs on an existing branch** (you are on `main`):
```bash
git switch <correct-branch>
git cherry-pick main
git switch main
git reset --hard HEAD~1      # ⚠️ only after the cherry-pick succeeded
```

### I deleted a branch or reset too far
```bash
git reflog
git branch rescued <id>
```

### My push was rejected
Someone else pushed first. Integrate, then push. Do **not** force.
```bash
git pull --rebase
git push
```
If the rejected branch is one you deliberately rewrote, read [safe force-pushing](14-rebase.md#6-force-pushing-safely) first.

### I am in a mess in the middle of something
| In the middle of | Get out with |
|------------------|--------------|
| A merge | `git merge --abort` |
| A rebase | `git rebase --abort` |
| A cherry-pick | `git cherry-pick --abort` |
| A revert | `git revert --abort` |
| A bisect | `git bisect reset` |

### I am in detached HEAD and want to keep my work
```bash
git switch -c <new-branch>
```

### I committed a password or key
1. **Rotate it now.** Assume it has leaked, especially if it was pushed.
2. Remove it from the files and add them to `.gitignore` ([page 06](06-ignoring-and-managing-files.md)).
3. Find every copy and decide about history: follow [page 21](21-leaked-secrets.md). Cleaning it out of history is a separate, coordinated job. A new commit that deletes the file does **not** remove it from history. See [GitHub's guide to removing sensitive data](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository).

---

## Before any risky command

| Command | Check first |
|---------|-------------|
| ⚠️ `git reset --hard` | `git status`. Uncommitted edits are destroyed |
| ⚠️ `git clean -fd` | Run `git clean -nd` and read the list |
| ⚠️ `git push --force` | Prefer `--force-with-lease`, look at the remote commits, never on `main` |
| ⚠️ `git stash clear` | `git stash list` |
