# Undoing Things

> **Before this page:** you have finished page [06](06-ignoring-and-managing-files.md). The working tree is clean.
>
> **By the end of this page** you can choose the right undo for each situation, and you know which ones can lose work.

---

## 1. Start with a problem: "I need to take that back"

"Undo" can mean many things: discard an edit, unstage a file, fix a message, remove a commit. Git has a different tool for each. Picking the wrong one is how work gets lost.

---

## 2. The big idea: where is the mistake?

**Find your mistake** on the arrows, then read the command at the end.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    M{{"Where is the<br/>mistake?"}} -- "edited, not staged" --> A["git restore file<br/>edit is lost"]
    M -- "staged" --> B["git restore --staged file<br/>edit is kept"]
    M -- "committed, not pushed" --> C["git commit --amend<br/>or git reset"]
    M -- "already pushed" --> D["git revert<br/>adds a new commit"]
    classDef ask fill:#FCF3CF,stroke:#B7950B,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class M ask
    class A bad
    class B,D ok
    class C info
```

> **The golden rule:** do not rewrite commits that other people already have. "Pushed" means sent to a shared repository (page [11](11-remote-repositories.md)).

---

## 3. Discard an unstaged edit: `git restore`

You broke the config.

**Input file** (`app.conf`):
```text
PORT=1
```

**Command:**
```bash
git diff --stat
```
**Sample Output:**
```text
 app.conf | 4 +---
 1 file changed, 1 insertion(+), 3 deletions(-)
```

**Command:**
```bash
git restore app.conf
cat app.conf
```
**Sample Output:**
```text
APP_NAME=shop
PORT=9090
LOG_LEVEL=debug
```

> **Danger:** the discarded edit was never saved in Git, so **Git cannot bring it back**.

---

## 4. Unstage a file: `git restore --staged`

Add the line `# wip` to the end, and stage it.

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=9090
LOG_LEVEL=debug
# wip
```

**Command:**
```bash
git add app.conf
git restore --staged app.conf
git status --short
```
**Sample Output:**
```text
 M app.conf
```

The edit is **still in your file**. It is only removed from the staging area. This is safe. Now discard it with `git restore app.conf`.

---

## 5. Get an old version of one file: `--source`

**Command:**
```bash
git restore --source=HEAD~7 app.conf
cat app.conf
git status --short
```
**Sample Output:**
```text
APP_NAME=shop
PORT=9090
LOG_LEVEL=info
 M app.conf
```

The old content is now an ordinary unstaged change. History did not move. `HEAD~7` is right if you followed every step. Otherwise pick a commit ID from `git log --oneline`. Return to the latest version with `git restore app.conf`.

---

## 6. Fix the last commit: `--amend`

You commit with a typing mistake and forget a file. Add `TIMEOUT=30`:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=9090
LOG_LEVEL=debug
TIMEOUT=30
```

**Command:**
```bash
git add app.conf
git commit -m "Add timout"
```
**Sample Output:**
```text
[main b061fdf] Add timout
 1 file changed, 1 insertion(+)
```

Here is the forgotten file.

**Input file** (`health.sh`):
```bash
# health check
```

**Command:**
```bash
git add health.sh
git commit --amend -m "Add timeout and health check"
git log --oneline -3
```
**Sample Output:**
```text
[main 3d52b8e] Add timeout and health check
 Date: Tue Dec 1 00:53:20 2026 +0000
 2 files changed, 2 insertions(+)
 create mode 100644 health.sh
3d52b8e (HEAD -> main) Add timeout and health check
e59948d Remove old notes
0b99443 Rename deploy script
```

The ID changed from `b061fdf` to `3d52b8e`. **Amend does not edit a commit. It replaces it with a new one.** Use `git commit --amend --no-edit` to keep the message.

---

## 7. Move the branch back: `git reset`

`git reset` moves your branch to an earlier commit. The mode decides what happens to the changes.

| Mode | Commit removed from branch | Staging area | Working files |
|------|---------------------------|--------------|---------------|
| `--soft` | Yes | Changes stay staged | Untouched |
| `--mixed`, the default | Yes | Cleared | Untouched |
| `--hard` | Yes | Cleared | **Overwritten** |

**Compare the three:** each one moves the branch back. They differ in what happens to the changes.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    R["git reset<br/>one commit back"] -- "--soft" --> A["Changes stay<br/>staged"]
    R -- "--mixed, the default" --> B["Changes stay in files,<br/>not staged"]
    R -- "--hard" --> C["Changes to tracked<br/>files are discarded"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class R info
    class A,B ok
    class C bad
```

Make a commit to practise on.

**Input file** (`a.conf`):
```text
A=1
```

**Command:**
```bash
git add a.conf
git commit -qm "Add a.conf"
git reset --soft HEAD~1
git log --oneline -1
git status --short
```
**Sample Output:**
```text
3d52b8e (HEAD -> main) Add timeout and health check
A  a.conf
```

**`--soft`:** the commit is gone from the branch, and `a.conf` is still staged.

**Command:**
```bash
git commit -m "Add a.conf"
git reset HEAD~1
git status --short
```
**Sample Output:**
```text
[main fab4126] Add a.conf
 1 file changed, 1 insertion(+)
 create mode 100644 a.conf
?? a.conf
```

**`--mixed`:** the file remains, but it is no longer staged. It is new, so it shows as untracked.

**Command:**
```bash
git add a.conf
git commit -qm "Add a.conf"
git reset --hard HEAD~1
ls
git log --oneline -1
```
**Sample Output:**
```text
HEAD is now at 3d52b8e Add timeout and health check
app.conf
health.sh
run-deploy.sh
3d52b8e (HEAD -> main) Add timeout and health check
```

**`--hard`:** `a.conf` is gone.

> **Danger:** `--hard` also destroys **uncommitted** edits in tracked files, and those cannot be recovered. A **committed** change can usually be recovered with `reflog` (page [17](17-recovery-and-debugging.md)). Run `git status` before any `--hard`.

---

## 8. Undo safely on shared branches: `git revert`

`revert` makes a **new commit** that does the opposite of an earlier one. History is not rewritten, so it is safe after pushing.

Someone changes the port to `80`:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=80
LOG_LEVEL=debug
TIMEOUT=30
```

**Command:**
```bash
git commit -am "Change port to 80"
git revert --no-edit HEAD
git log --oneline -3
cat app.conf
```
**Sample Output:**
```text
[main 6330c4c] Change port to 80
 1 file changed, 1 insertion(+), 1 deletion(-)
[main ea12950] Revert "Change port to 80"
 Date: Tue Dec 1 03:43:20 2026 +0000
 1 file changed, 1 insertion(+), 1 deletion(-)
ea12950 (HEAD -> main) Revert "Change port to 80"
6330c4c Change port to 80
3d52b8e Add timeout and health check
APP_NAME=shop
PORT=9090
LOG_LEVEL=debug
TIMEOUT=30
```

Both commits remain, so everyone can see what happened. `--no-edit` keeps the automatic message. Without it, your editor opens.

**Command:**
```bash
git show --stat HEAD
```
**Sample Output:**
```text
commit ea1295047ca6632fc8eb4dd75a46721c84d2e38f (HEAD -> main)
Author: Dev Student <dev@example.com>
Date:   Tue Dec 1 03:43:20 2026 +0000

    Revert "Change port to 80"
    
    This reverts commit 6330c4c11ef1fdde482d3d94ae711c19ff980dac.

 app.conf | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)
```

To revert a **merge** commit you must also say which parent to keep, usually `git revert -m 1 <merge-id>`.

---

## 9. Delete untracked files: `git clean`

Make some leftovers.

**Command:**
```bash
mkdir build
```

**Input file** (`build/out.bin`):
```text
o
```
**Input file** (`scratch.txt`):
```text
s
```
**Input file** (`.env`), ignored by `.gitignore`:
```text
S=1
```

**Always preview first** with `-n`. `-d` includes folders.

**Command:**
```bash
git clean -n
git clean -nd
```
**Sample Output:**
```text
Would remove scratch.txt
Would remove build/
Would remove scratch.txt
```

The first command printed one line. The second printed two.

**Command:**
```bash
git clean -fd
ls -a
```
**Sample Output:**
```text
Removing build/
Removing scratch.txt
.
..
.env
.git
.gitignore
app.conf
health.sh
run-deploy.sh
```

`.env` survived, because ignored files are skipped.

| Option | Meaning |
|--------|---------|
| `-n` | Preview only |
| `-f` | Really delete |
| `-d` | Include untracked folders |
| `-x` | **Also** delete ignored files |
| `-X` | Delete **only** ignored files |

**Command:**
```bash
git clean -ndX
git clean
```
**Sample Output:**
```text
Would remove .env
fatal: clean.requireForce defaults to true and neither -i, -n, nor -f given; refusing to clean
```

> **Danger:** `git clean -fdx` deletes ignored files too, including `.env` files and local settings. Deleted files do **not** go to a recycle bin. Remove the practice file with `rm .env`.

---

## 10. Which undo do I need?

| Situation | Command | Can lose work |
|-----------|---------|---------------|
| Discard an edit | `git restore file` | **Yes** |
| Unstage | `git restore --staged file` | No |
| Fix the last unpushed commit | `git commit --amend` | No, but it rewrites |
| Redo unpushed commits | `git reset --soft HEAD~1` | No |
| Throw away unpushed commits | `git reset --hard HEAD~1` | **Yes** |
| Undo a pushed commit | `git revert <id>` | No |
| Remove untracked files | `git clean -n`, then `-f` | **Yes** |

---

## 11. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Used `reset --hard` to unstage | Your edits are gone | Use `restore --staged` |
| Amended a pushed commit | Your push is rejected, histories differ | Use `revert` for shared commits |
| Ran `git clean -f` without `-n` | Surprise deletions | Preview first |
| Expected `revert` to remove a secret | The secret stays in history | Rotate it |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Restore** | Put file content back |
| **Amend** | Replace the last commit |
| **Reset** | Move the branch to another commit |
| **Revert** | A new commit that cancels an old one |
| **Rewrite history** | Replace commits with different ones |

---

## 13. Try it yourself

Use a throwaway repository.

1. Make two commits. Combine them into one with `git reset --soft HEAD~1` and `git commit --amend`.
2. Revert your latest commit, then revert the revert.
3. You pushed a bad commit to the team's branch. Which command do you use, and why?

<details>
<summary>Answer for exercise 3</summary>

`git revert`. It adds a new commit and does not rewrite commits that teammates already have.
</details>

---

## 14. Quick recap

- `restore` is for files, `reset` moves branches, `revert` adds an opposite commit.
- `--hard`, `restore` and `clean -f` can **destroy work**.
- Rewrite only **unpushed** commits. Use `revert` for shared ones.

**Next page:** [08 Branches](08-branches.md)
