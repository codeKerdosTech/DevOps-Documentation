# Stash and Cherry-pick

> **Before this page:** you have finished page [14](14-rebase.md). You are on `main` in `deploy-app` with a clean working tree.
>
> **By the end of this page** you can pause unfinished work, and copy one commit to another branch.

---

## 1. Start with a problem: interrupted

You are halfway through a change when an urgent fix arrives. The work is not ready to commit, but you need a clean folder. Later, the fix must also reach an **older release**.

- **Stash** puts unfinished work on a shelf.
- **Cherry-pick** copies a chosen commit to another branch.

---

## 2. Stash: the shelf

**Follow the arrows:** `push` puts changes on the shelf, `pop` takes the newest one back.

```mermaid
flowchart LR
    A["Uncommitted work"] -- "git stash push" --> B["Stash shelf<br/>newest is number 0"]
    B -- "git stash pop" --> C["Work restored"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A start
    class B proc
    class C ok
```

Make two kinds of unfinished work. Add `DEBUG=1` to the end of `app.conf`, and create a new file.

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=3000
LOG_LEVEL=debug
TIMEOUT=60
REPLICAS=2
DEBUG=1
```
**Input file** (`draft.txt`):
```text
draft
```

**Command:**
```bash
git status --short
git stash push -m "debug experiment"
git status --short
git stash list
```
**Sample Output:**
```text
 M app.conf
?? draft.txt
Saved working directory and index state On main: debug experiment
?? draft.txt
stash@{0}: On main: debug experiment
```

The new file stayed. By default, stash takes **tracked** files only. `-u` includes untracked ones.

**Command:**
```bash
git stash push -u -m "draft file"
git status --short
git stash list
```
**Sample Output:**
```text
Saved working directory and index state On main: draft file
stash@{0}: On main: draft file
stash@{1}: On main: debug experiment
```

The newest entry is always `stash@{0}`. Look inside one without applying it:

**Command:**
```bash
git stash show -p stash@{1}
```
**Sample Output:**
```text
diff --git a/app.conf b/app.conf
index 7b2e959..09e8f01 100644
--- a/app.conf
+++ b/app.conf
@@ -3,3 +3,4 @@ PORT=3000
 LOG_LEVEL=debug
 TIMEOUT=60
 REPLICAS=2
+DEBUG=1
```

> In PowerShell, put quotes around the name: `"stash@{1}"`. Git Bash and Linux do not need them here.

### `pop` and `apply`

| Command | Restores | Removes from the shelf |
|---------|----------|------------------------|
| `git stash pop` | Yes | Yes, if it applied without conflict |
| `git stash apply` | Yes | No |
| `git stash drop` | No | Yes |
| `git stash clear` | No | **All entries** |

**Command:**
```bash
git stash pop
git status --short
git stash list
```
**Sample Output:**
```text
Already up to date.
On branch main
Your branch is up to date with 'origin/main'.

Untracked files:
  (use "git add <file>..." to include in what will be committed)
	draft.txt

nothing added to commit but untracked files present (use "git add" to track)
Dropped refs/stash@{0} (54e686217d15ff1ef6685294d3ebd189edfe7765)
?? draft.txt
stash@{0}: On main: debug experiment
```

**Command:**
```bash
git stash apply stash@{0}
git status --short
git stash list
```
**Sample Output:**
```text
On branch main
Your branch is up to date with 'origin/main'.

Changes not staged for commit:
  (use "git add <file>..." to update what will be committed)
  (use "git restore <file>..." to discard changes in working directory)
	modified:   app.conf

Untracked files:
  (use "git add <file>..." to include in what will be committed)
	draft.txt

no changes added to commit (use "git add" and/or "git commit -a")
 M app.conf
?? draft.txt
stash@{0}: On main: debug experiment
```

`apply` kept the entry. Drop it, then throw away the practice changes (this is permanent):

**Command:**
```bash
git stash drop stash@{0}
git restore app.conf
rm draft.txt
git stash pop
```
**Sample Output:**
```text
Dropped stash@{0} (17101a6bb285b88fde73c4e697aa021466467ea8)
No stash entries found.
```

---

## 3. When a stash conflicts

Add `RETRY=1` as a new last line of `app.conf`, and stash it:

```bash
git stash push -q -m retry
```

Then, while it is on the shelf, change the same part of the file and commit:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=3001
LOG_LEVEL=debug
TIMEOUT=60
REPLICAS=2
RETRY=5
```

**Command:**
```bash
git commit -qam "Add retry"
git stash pop
```
**Sample Output:**
```text
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
On branch main
Your branch is ahead of 'origin/main' by 1 commit.
  (use "git push" to publish your local commits)

Unmerged paths:
  (use "git restore --staged <file>..." to unstage)
  (use "git add <file>..." to mark resolution)
	both modified:   app.conf

no changes added to commit (use "git add" and/or "git commit -a")
The stash entry is kept in case you need it again.
```

**Command:**
```bash
git status --short
git stash list
```
**Sample Output:**
```text
UU app.conf
stash@{0}: On main: retry
```

You can resolve it like any conflict, then `git add` the file and `git stash drop`. Or give up on this attempt and open the stash on its **own branch**, starting from the commit where you made it, so it applies cleanly.

> `git reset --hard` below discards the conflicted files. The stash itself is still safe.

**Command:**
```bash
git reset -q --hard
git stash branch from-stash
git status --short
```
**Sample Output:**
```text
Switched to a new branch 'from-stash'
On branch from-stash
Changes not staged for commit:
  (use "git add <file>..." to update what will be committed)
  (use "git restore <file>..." to discard changes in working directory)
	modified:   app.conf

no changes added to commit (use "git add" and/or "git commit -a")
Dropped refs/stash@{0} (5d428341a2e62e399490cbd5fd4553f0c47d0f04)
 M app.conf
```

Clean up the experiment:

```bash
git reset -q --hard
git switch -q main
git branch -qD from-stash
```

> A stash is local. It is **not** pushed. For anything you want to keep for more than a short time, commit it on a branch.

---

## 4. Cherry-pick: copy one commit

**Follow the arrows:** only the chosen fix is copied to the release branch. The new feature stays behind.

```mermaid
flowchart LR
    A["main<br/>fix commit"] -- cherry-pick --> C["release branch<br/>copy of the fix"]
    B["main<br/>new feature"] --> X["Stays on main"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    class A start
    class C ok
    class B,X proc
```

Create a release branch that does **not** include the latest commit:

```bash
git switch -qc release/1.0 HEAD~1
git push -q -u origin release/1.0
git switch -q main
```

On `main`, fix the health check so it cannot hang:

**Input file** (`health.sh`):
```bash
#!/bin/bash
curl -fsS --max-time 5 http://localhost:9090/health
```
```bash
git commit -qam "Fix health check hang"
```

Then start a new feature:

**Input file** (`new-feature.conf`):
```text
NEW=1
```

**Command:**
```bash
git add new-feature.conf
git commit -qm "Start new feature"
git log --oneline -2
```
**Sample Output:**
```text
6760736 (HEAD -> main) Start new feature
523b2be Fix health check hang
```

Copy **only the fix**. Use **your** ID for the fix. `-x` records where it came from.

**Command:**
```bash
git switch release/1.0
git cherry-pick -x 523b2be
git log -1
```
**Sample Output:**
```text
Switched to branch 'release/1.0'
Your branch is up to date with 'origin/release/1.0'.
[release/1.0 663c04f] Fix health check hang
 Date: Wed Dec 2 21:23:20 2026 +0000
 1 file changed, 1 insertion(+), 1 deletion(-)
commit 663c04fdea928c305882c2f85136018e29b42a64 (HEAD -> release/1.0)
Author: Dev Student <dev@example.com>
Date:   Wed Dec 2 21:23:20 2026 +0000

    Fix health check hang
    
    (cherry picked from commit 523b2be666a459927ca19949b79d2c88629ea655)
```

The copy is a **new commit** with a new ID. Check the result:

**Command:**
```bash
ls
cat health.sh
```
**Sample Output:**
```text
CHANGELOG.md
README.md
alerts.conf
app.conf
backup.conf
health.sh
logging.conf
region.conf
run-deploy.sh
#!/bin/bash
curl -fsS --max-time 5 http://localhost:9090/health
```

The fix is there, `new-feature.conf` is not.

### Which commits are already copied?

**Command:**
```bash
git cherry release/1.0 main
```
**Sample Output:**
```text
+ aed129047b0c36f8a0f41a980a3808f990a8ec0e
- 523b2be666a459927ca19949b79d2c88629ea655
+ 67607368a944e72c3566b9775d3d1ab3ad65489b
```

`-` means an equivalent change is **already** on `release/1.0`. `+` means it is missing.

---

## 5. A cherry-pick conflict

Change the timeout on both branches:

```bash
git switch -q main
sed -i 's/TIMEOUT=.*/TIMEOUT=90/' app.conf
git commit -qam "Timeout 90"
git switch -q release/1.0
sed -i 's/TIMEOUT=.*/TIMEOUT=20/' app.conf
git commit -qam "Timeout 20"
```

Find the ID of "Timeout 90" with `git log --oneline -1 main`.

**Command:**
```bash
git cherry-pick 3dde702
```
**Sample Output:**
```text
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
error: could not apply 3dde702... Timeout 90
hint: After resolving the conflicts, mark them with
hint: "git add/rm <pathspec>", then run
hint: "git cherry-pick --continue".
hint: You can instead skip this commit with "git cherry-pick --skip".
hint: To abort and get back to the state before "git cherry-pick",
hint: run "git cherry-pick --abort".
```

To finish: edit the file, `git add`, then `git cherry-pick --continue`. To cancel:

**Command:**
```bash
git cherry-pick --abort
git switch -q main
```

---

## 6. DevOps use cases

| Situation | Approach |
|-----------|----------|
| A production fix must reach a supported old release | Fix on `main` first, then `git cherry-pick -x` onto `release/x` |
| Audit which fixes are backported | `git cherry release/x main`, and search messages for `cherry picked from` |
| Need a clean tree to reproduce a bug | `git stash push -u -m "wip"`, then `git stash pop` |
| Work on two branches at once | Consider `git worktree add ../hotfix release/1.0` instead of stashing |

> Cherry-picking many commits between long-lived branches creates duplicates that are hard to track. For whole branches, **merge**.

---

## 7. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Expected stash to include new files | They stay in the folder | Use `-u` |
| Kept many unnamed stashes | Nobody remembers what they are | Use `-m`, clean up often |
| Ran `stash clear` | All entries are removed | Check `git stash list` first |
| Used `pop` on the wrong branch | Changes land in the wrong place | Check `git branch --show-current` |
| Cherry-picked without `-x` on a release | No record of the source | Add `-x` |
| Picked a commit that depends on an earlier one | Conflicts or broken code | Pick the needed commits in order, and test |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Stash** | A local shelf for unfinished changes |
| **Pop** | Restore and remove |
| **Cherry-pick** | Copy one commit |
| **Backport** | Bring a fix to an older release |

---

## 9. Try it yourself

1. Stash a change, switch branch, switch back and restore it.
2. Which option makes stash include untracked files?
3. Backport one commit to a practice release branch with `-x` and read the message.

---

## 10. Quick recap

- `stash push -m`, `list`, `show -p`, `pop`, `apply`, `drop`.
- Stash is **temporary and local**.
- `cherry-pick -x` copies a commit and records its source.

**Next page:** [16 Tags and releases](16-tags-and-releases.md)
