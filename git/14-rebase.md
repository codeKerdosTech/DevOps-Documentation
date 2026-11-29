# Rebase

> **Before this page:** pages [09](09-merging.md) to [11](11-remote-repositories.md). You are in `deploy-app`, and `origin` points to your practice server.
>
> **By the end of this page** you can rebase a branch, tidy your commits, and force-push without destroying a teammate's work.

Start from the latest shared `main`:

```bash
git switch -q main
git fetch -q
git reset -q --hard origin/main
```

> `reset --hard` discards local commits and edits on this branch. Run `git status` first.

---

## 1. Start with a problem: a tangled history

Your feature branch started yesterday. `main` has moved since. You can merge `main` into your branch, but after many of these the history fills with merge commits. **Rebase** offers another way.

---

## 2. The big idea: replay your work on a new base

Rebase takes your commits, sets them aside, moves your branch to the new starting point, and **applies them again one by one**.

**Before the rebase:** `main` and your branch both grew from the old base.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Old base"] --> M["New commit<br/>on main"]
    A --> F["Your commit<br/>on your branch"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ask fill:#FCF3CF,stroke:#B7950B,color:#000
    class A,M info
    class F ask
```

**After the rebase:** your change sits on top of the newest `main` commit, as a commit with a **new ID**.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Old base"] --> M["New commit<br/>on main"]
    M --> F["Your change<br/>new commit ID"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,M info
    class F ok
```

The replayed commits are **new commits with new IDs**, even though the changes are the same. That fact explains every rule on this page.

---

## 3. A first rebase

**Command:**
```bash
git switch -c feature/alerts
```
**Sample Output:**
```text
Switched to a new branch 'feature/alerts'
```

**Input file** (`alerts.conf`):
```text
ALERT_EMAIL=ops@example.com
```

**Command:**
```bash
git add alerts.conf
git commit -qm "Add alert email"
git switch -q main
```

Meanwhile `main` moves:

**Input file** (`CHANGELOG.md`):
```text
CHANGELOG
```

**Command:**
```bash
git add CHANGELOG.md
git commit -qm "Add changelog"
git log --oneline --graph --all -3
```
**Sample Output:**
```text
* 6943270 (HEAD -> main) Add changelog
| * 93e75ef (feature/alerts) Add alert email
|/  
* 45dbe6c (origin/main) Add support channel
```

Rebase the feature onto `main`:

**Command:**
```bash
git switch feature/alerts
git rebase main
git log --oneline --graph --all -3
```
**Sample Output:**
```text
Switched to branch 'feature/alerts'
Successfully rebased and updated refs/heads/feature/alerts.
* 2fec203 (HEAD -> feature/alerts) Add alert email
* 6943270 (main) Add changelog
* 45dbe6c (origin/main) Add support channel
```

A straight line. Notice the ID changed from `93e75ef` to `2fec203`. Now `main` can fast-forward:

**Command:**
```bash
git switch main
git merge feature/alerts
```
**Sample Output:**
```text
Switched to branch 'main'
Your branch is ahead of 'origin/main' by 1 commit.
  (use "git push" to publish your local commits)
Updating 6943270..2fec203
Fast-forward
 alerts.conf | 1 +
 1 file changed, 1 insertion(+)
 create mode 100644 alerts.conf
```

Delete the branch: `git branch -qd feature/alerts`.

### Rebase or merge?

| | **Merge** | **Rebase** |
|--|-----------|------------|
| History | Shows what really happened | Straight and tidy |
| Existing commits | Unchanged | Replaced by new ones |
| Safe on shared branches | Yes | **No** |

> **The golden rule of rebase:** do not rebase commits that other people are building on.

---

## 4. Interactive rebase: tidy your commits

Before opening a pull request, you can clean up "wip" commits.

**Command:**
```bash
git switch -c feature/backup
```
**Sample Output:**
```text
Switched to a new branch 'feature/backup'
```

Make three commits. The file grows one line at a time.

**Input file** (`backup.conf`, first version):
```text
BACKUP=daily
```
```bash
git add backup.conf
git commit -qm "Add backup config"
```
**Input file** (`backup.conf`, second version):
```text
BACKUP=daily
KEEP=7
```
```bash
git commit -qam "wip"
```
**Input file** (`backup.conf`, third version):
```text
BACKUP=daily
KEEP=7
TARGET=/var/backups
```
```bash
git commit -qam "typo fix"
git log --oneline -3
```
**Sample Output:**
```text
32ebdf8 (HEAD -> feature/backup) typo fix
433af8b wip
7bce329 Add backup config
```

**Command:**
```bash
git rebase -i HEAD~3
```

Your editor opens a **todo list**, oldest commit **first**. It looks like this (the comment lines below it are left out):

```text
pick 7bce329 Add backup config
pick 433af8b wip
pick 32ebdf8 typo fix
```

Change the words at the start of the lines to this, then save and close:

```text
pick 7bce329 Add backup config
squash 433af8b wip
fixup 32ebdf8 typo fix
```

| Word | What happens |
|------|--------------|
| `pick` | Keep the commit |
| `reword` | Keep it, change the message |
| `edit` | Stop here so you can change it |
| `squash` | Join it to the commit **above**, keep both messages |
| `fixup` | Join it to the commit above, **drop** its message |
| `drop` | Remove the commit. Deleting the line does the same |

Because of `squash`, the editor opens again for the message. In this test the combined message was accepted unchanged.

**Command:**
```bash
git log --oneline -3
git log -1 --format=%B
git show --stat --oneline HEAD
```
**Sample Output:**
```text
48fdd8a (HEAD -> feature/backup) Add backup config
2fec203 (main) Add alert email
6943270 Add changelog
Add backup config

wip

48fdd8a (HEAD -> feature/backup) Add backup config
 backup.conf | 3 +++
 1 file changed, 3 insertions(+)
```

Three commits became one. `squash` kept the "wip" text. `fixup` dropped "typo fix". In a real project you would also delete the "wip" line in the message editor.

> **Tip:** `git commit --fixup <id>` followed by `git rebase -i --autosquash <base>` arranges fixups for you.

Merge it:

```bash
git switch -q main
git merge -q feature/backup
git branch -qd feature/backup
```

---

## 5. Conflicts during a rebase

Set up two different timeouts.

**Command:**
```bash
git switch -qc feature/timeout
sed -i 's/TIMEOUT=30/TIMEOUT=60/' app.conf
git commit -qam "Timeout 60"
git switch -q main
sed -i 's/TIMEOUT=30/TIMEOUT=45/' app.conf
git commit -qam "Timeout 45"
git switch -q feature/timeout
git rebase main
```
**Sample Output:**
```text
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
error: could not apply a1e091b... Timeout 60
hint: Resolve all conflicts manually, mark them as resolved with
hint: "git add/rm <conflicted_files>", then run "git rebase --continue".
hint: You can instead skip this commit: run "git rebase --skip".
hint: To abort and get back to the state before "git rebase", run "git rebase --abort".
Could not apply a1e091b... Timeout 60
```

**Command:**
```bash
git status
cat app.conf
```
**Sample Output:**
```text
interactive rebase in progress; onto 87fadbe
Last command done (1 command done):
   pick a1e091b Timeout 60
No commands remaining.
You are currently rebasing branch 'feature/timeout' on '87fadbe'.
  (fix conflicts and then run "git rebase --continue")
  (use "git rebase --skip" to skip this patch)
  (use "git rebase --abort" to check out the original branch)

Unmerged paths:
  (use "git restore --staged <file>..." to unstage)
  (use "git add <file>..." to mark resolution)
	both modified:   app.conf

no changes added to commit (use "git add" and/or "git commit -a")
APP_NAME=shop
PORT=3000
LOG_LEVEL=debug
<<<<<<< HEAD
TIMEOUT=45
=======
TIMEOUT=60
>>>>>>> a1e091b (Timeout 60)
REPLICAS=2
```

> **Careful: the sides are swapped compared with a merge.** During a rebase, `HEAD` (ours) is the branch you are rebasing **onto**, here `main` with `45`. "Theirs" is **your own commit** with `60`.

You can always get out:

**Command:**
```bash
git rebase --abort
git log --oneline -2
```
**Sample Output:**
```text
a1e091b (HEAD -> feature/timeout) Timeout 60
48fdd8a Add backup config
```

Run `git rebase main` again. This time resolve it, keeping `60`:

**Input file** (`app.conf`, resolved):
```text
APP_NAME=shop
PORT=3000
LOG_LEVEL=debug
TIMEOUT=60
REPLICAS=2
```

**Command** (your editor may open for the message. Save and close it):
```bash
git add app.conf
git rebase --continue
git log --oneline -3
```
**Sample Output:**
```text
[detached HEAD e9c670f] Timeout 60
 1 file changed, 1 insertion(+), 1 deletion(-)
Successfully rebased and updated refs/heads/feature/timeout.
e9c670f (HEAD -> feature/timeout) Timeout 60
87fadbe (main) Timeout 45
48fdd8a Add backup config
```

With several commits, a conflict can happen at **each** one. Merge and push:

```bash
git switch -q main
git merge -q feature/timeout
git branch -qd feature/timeout
git push -q
```

---

## 6. Force-pushing safely

After a rebase or amend, your branch no longer matches the server's, so a normal push is rejected.

### Case A: only you use the branch

```bash
git switch -qc feature/solo
```
**Input file** (`solo.txt`):
```text
a
```
```bash
git add solo.txt
git commit -qm "Add solo file"
git push -q -u origin feature/solo
```

**Command:**
```bash
git commit --amend -m "Add the solo file"
git push --force-with-lease
```
**Sample Output** (your IDs and date will differ):
```text
[feature/solo f5516a5] Add the solo file
 Date: Thu Dec 3 10:53:20 2026 +0000
 1 file changed, 1 insertion(+)
 create mode 100644 solo.txt
To ../server.git
 + 758077a...f5516a5 feature/solo -> feature/solo (forced update)
```

Clean up: `git switch -q main`, then `git push -q origin --delete feature/solo` and `git branch -qD feature/solo`.

### Case B: a teammate pushed to your branch

You create a shared branch:

```bash
git switch -qc feature/shared
```
**Input file** (`shared.txt`):
```text
one
```
```bash
git add shared.txt
git commit -qm "Shared step one"
git push -q -u origin feature/shared
```

Asha adds a second line and pushes:

```bash
cd ../asha
git fetch -q
git switch -q feature/shared
```
**Input file** (`shared.txt` in `asha`):
```text
one
two
```
```bash
git commit -qam "Asha adds step two"
git push -q
cd ../deploy-app
```

You do not know that yet, and you rewrite your commit:

**Command:**
```bash
git commit --amend -m "Shared step 1"
git push --force-with-lease
```
**Sample Output:**
```text
[feature/shared c3eace1] Shared step 1
 Date: Wed Dec 2 16:03:20 2026 +0000
 1 file changed, 1 insertion(+)
 create mode 100644 shared.txt
To ../server.git
 ! [rejected]        feature/shared -> feature/shared (stale info)
error: failed to push some refs to '../server.git'
```

**`stale info` just saved Asha's work.** `--force-with-lease` means "force **only if** the server still has what I last saw". A plain `--force` would have deleted Asha's commit from the branch.

Bring in her work:

**Command:**
```bash
git pull --rebase
git log --oneline -3
cat shared.txt
```
**Sample Output:**
```text
From ../server
   52b7556..72e036c  feature/shared -> origin/feature/shared
warning: skipped previously applied commit c3eace1
hint: use --reapply-cherry-picks to include skipped commits
hint: Disable this message with "git config advice.skippedCherryPicks false"
Successfully rebased and updated refs/heads/feature/shared.
72e036c (HEAD -> feature/shared, origin/feature/shared) Asha adds step two
52b7556 Shared step one
e9c670f (origin/main, main) Timeout 60
one
two
```

Read the warning. Your reworded commit had the **same file change** as one already on the server, so Git skipped it, and your **new message was dropped**. You now match the server. This is exactly why you avoid rewriting commits that others build on.

> **Warning:** `--force-with-lease` compares with your `origin/...` bookmark. If you (or an editor that fetches in the background) run `git fetch` and then force **without looking**, the check passes and the other work is lost. Git 2.30 and later offers `--force-if-includes` as an extra check. And **never force-push `main`**.

Return to `main` with `git switch -q main`.

---

## 7. Move a branch to a different base: `--onto`

If you started a branch from another feature by mistake:

```bash
git rebase --onto main feature/old-base my-branch
```

It means: take the commits in `my-branch` that are **not** in `feature/old-base`, and replay them on `main`.

---

## 8. DevOps use cases

| Situation | Approach |
|-----------|----------|
| Update a feature branch before review | `git fetch` then `git rebase origin/main` |
| Remove noisy commits before a PR | `git rebase -i origin/main` |
| Keep deploy history straight | Team policy: rebase or squash, chosen once |
| Protect shared branches | Block force pushes on GitHub (page [13](13-pull-requests.md)) |

---

## 9. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Rebased a shared branch | Teammates see duplicate or missing commits | Merge instead, or coordinate first |
| Used `--force` | Others' commits disappear from the branch | Use `--force-with-lease`, after looking |
| Mixed up ours and theirs | You keep the wrong side | In a rebase, `HEAD` is the **new base** |
| Ran `git commit` mid-rebase out of habit | Extra or confusing commits | Use `git add` then `git rebase --continue` |
| Regret the result | History looks wrong | Recover with `reflog` (page [17](17-recovery-and-debugging.md)) |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Rebase** | Replay commits on a new starting point |
| **Interactive rebase** | Edit the list of commits |
| **Squash / fixup** | Combine commits |
| **Force-with-lease** | Force only if the remote is as you last saw it |

---

## 11. Try it yourself

1. Create three small commits and squash them into one.
2. Create a rebase conflict, resolve it, and say which side `HEAD` was.
3. Why is `--force-with-lease` safer than `--force`, and when can it still fail to protect?

---

## 12. Quick recap

- Rebase makes **new** commits on a new base.
- Tidy your **own** unshared commits with `rebase -i`.
- `--abort` gets you out, `--continue` moves on.
- Never force `main`. Look before you force anything.

**Next page:** [15 Stash and cherry-pick](15-stash-and-cherry-pick.md)
