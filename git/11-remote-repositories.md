# Remote Repositories

> **Before this page:** you have finished page [10](10-merge-conflicts.md). You are in `deploy-app` on `main`.
>
> **By the end of this page** you can share work: add a remote, push, clone, fetch and pull.

---

## 1. Start with a problem: it only exists on your laptop

All your history is on one disk. Your teammate cannot see it, and if the laptop breaks it is gone. A **remote** is another copy of the repository that you exchange commits with.

> **You can practise with no account.** On this page a folder on your own machine plays the role of the server. The commands are the same with GitHub: only the address changes. Pages [12](12-authentication.md) and [13](13-pull-requests.md) cover GitHub.

---

## 2. The big idea: your copy, the shared copy, and a bookmark

**Getting work** takes two steps: `fetch` downloads it, then `merge` adds it to your branch.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    R["Server<br/>main"] -- "1. git fetch" --> T["origin/main<br/>on your computer"]
    T -- "2. git merge" --> L["main<br/>your branch"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class R,T info
    class L ok
```

**Sending work** takes one step. Nothing moves between your computer and the server without a command.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    L["main<br/>your new commits"] -- "git push" --> R["Server<br/>main"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class L info
    class R ok
```

| Name | What it is |
|------|------------|
| `origin` | The usual **nickname** for your main remote. It is only a convention |
| `main` | Your local branch |
| `origin/main` | Your **memory** of where `main` was on the remote, the last time you talked to it |
| **`git pull`** | `fetch` **followed by** merge (or rebase) |

---

## 3. Create a practice server and push

A **bare** repository has history but no working files. Servers use this kind.

**Command:**
```bash
git init --bare ../server.git
git remote add origin ../server.git
git remote -v
```
**Sample Output:**
```text
Initialized empty Git repository in /home/devops/practice/server.git/
origin	../server.git (fetch)
origin	../server.git (push)
```

**Command:**
```bash
git push -u origin main
```
**Sample Output:**
```text
To ../server.git
 * [new branch]      main -> main
Branch 'main' set up to track remote branch 'main' from 'origin'.
```

`-u` links your `main` to `origin/main`. After this, plain `git push` and `git pull` know where to go. Progress lines such as "Writing objects" appear in a real terminal and are left out on this page. The wording of the "set up to track" line varies between Git versions.

**Command:**
```bash
git branch -vv
```
**Sample Output:**
```text
* main 1d7e89b [origin/main] Merge branch 'feature/cleanup'
```

`[origin/main]` is the **upstream** branch.

---

## 4. A teammate joins: `git clone`

`clone` copies a whole repository, sets up `origin` and checks out the default branch. We make a second folder to play "Asha".

**Command:**
```bash
cd ..
git clone server.git asha
cd asha
git remote -v
git log --oneline -3
git branch -a
```
**Sample Output:**
```text
Cloning into 'asha'...
done.
origin	/home/devops/practice/server.git (fetch)
origin	/home/devops/practice/server.git (push)
1d7e89b (HEAD -> main, origin/main, origin/HEAD) Merge branch 'feature/cleanup'
251a3c7 Update banner
03f220a Remove banner
* main
  remotes/origin/HEAD -> origin/main
  remotes/origin/main
```

Give this copy its own identity (local level, page [02](02-install-and-configure.md)):

```bash
git config user.name "Asha Ops"
git config user.email "asha@example.com"
```

Asha adds a setting. Append `REPLICAS=2`:

**Input file** (`app.conf` in `asha`):
```text
APP_NAME=shop
PORT=3000
LOG_LEVEL=debug
TIMEOUT=30
REPLICAS=2
```

**Command:**
```bash
git commit -am "Add replicas setting"
git push
```
**Sample Output:**
```text
[main d279d2a] Add replicas setting
 1 file changed, 1 insertion(+)
To /home/devops/practice/server.git
   1d7e89b..d279d2a  main -> main
```

---

## 5. `fetch`: look before you take

Go back to your copy.

**Command:**
```bash
cd ../deploy-app
git status
```
**Sample Output:**
```text
On branch main
Your branch is up to date with 'origin/main'.

nothing to commit, working tree clean
```

"Up to date" is **only as fresh as your last fetch**. Git did not contact the server.

**Command:**
```bash
git fetch
git status
```
**Sample Output:**
```text
From ../server
   1d7e89b..d279d2a  main       -> origin/main
On branch main
Your branch is behind 'origin/main' by 1 commit, and can be fast-forwarded.
  (use "git pull" to update your local branch)

nothing to commit, working tree clean
```

`fetch` updated `origin/main` but **did not touch your files**. It is always safe. Now inspect what is coming.

**Command:**
```bash
git log --oneline main..origin/main
git diff main origin/main
```
**Sample Output:**
```text
d279d2a (origin/main) Add replicas setting
diff --git a/app.conf b/app.conf
index 5e1ff95..a3caf0b 100644
--- a/app.conf
+++ b/app.conf
@@ -2,3 +2,4 @@ APP_NAME=shop
 PORT=3000
 LOG_LEVEL=debug
 TIMEOUT=30
+REPLICAS=2
```

`A..B` means "commits in B that are not in A".

---

## 6. `pull`: take the changes

**Command:**
```bash
git pull --ff-only
git pull
```
**Sample Output:**
```text
Updating 1d7e89b..d279d2a
Fast-forward
 app.conf | 1 +
 1 file changed, 1 insertion(+)
Already up to date.
```

---

## 7. Rejected push and divergent branches

Asha pushes again.

**Command:**
```bash
cd ../asha
```

**Input file** (`region.conf` in `asha`):
```text
REGION=ap-south-1
```

**Command:**
```bash
git add region.conf
git commit -qm "Add region"
git push -q
cd ../deploy-app
```

Meanwhile you add a line `Owner: platform team` to the end of `README.md`:

**Input file** (`README.md`):
```text
# deploy-app
## Setup
Run run-deploy.sh
Owner: platform team
```

**Command:**
```bash
git commit -am "Add owner to README"
git push
```
**Sample Output:**
```text
[main f218967] Add owner to README
 1 file changed, 1 insertion(+)
To ../server.git
 ! [rejected]        main -> main (fetch first)
error: failed to push some refs to '../server.git'
hint: Updates were rejected because the remote contains work that you do
hint: not have locally. This is usually caused by another repository pushing
hint: to the same ref. You may want to first integrate the remote changes
hint: (e.g., 'git pull ...') before pushing again.
hint: See the 'Note about fast-forwards' in 'git push --help' for details.
```

Nothing is broken. The server refuses to lose Asha's commit. **Do not force.** Pull first:

**Command:**
```bash
git pull
```
**Sample Output:**
```text
From ../server
   d279d2a..989b57f  main       -> origin/main
hint: You have divergent branches and need to specify how to reconcile them.
hint: You can do so by running one of the following commands sometime before
hint: your next pull:
hint: 
hint:   git config pull.rebase false  # merge (the default strategy)
hint:   git config pull.rebase true   # rebase
hint:   git config pull.ff only       # fast-forward only
hint: 
hint: You can replace "git config" with "git config --global" to set a default
hint: preference for all repositories. You can also pass --rebase, --no-rebase,
hint: or --ff-only on the command line to override the configured default per
hint: invocation.
fatal: Need to specify how to reconcile divergent branches.
```

Both sides have new commits, so Git asks how to combine them. Some Git versions only warn and then merge.

### Choice A: merge

**Command:**
```bash
git pull --no-rebase --no-edit
git log --oneline --graph -4
git push
```
**Sample Output:**
```text
Merge made by the 'ort' strategy.
 region.conf | 1 +
 1 file changed, 1 insertion(+)
 create mode 100644 region.conf
*   d0d13e9 (HEAD -> main) Merge branch 'main' of ../server
|\  
| * 989b57f (origin/main) Add region
* | f218967 Add owner to README
|/  
* d279d2a Add replicas setting
To ../server.git
   989b57f..d0d13e9  main -> main
```

### Choice B: rebase

Rebase replays your commits **on top of** theirs, with no merge commit. First create the situation again.

**Command:**
```bash
cd ../asha
git pull -q --no-rebase
```

**Input file** (`region.conf` in `asha`):
```text
REGION=ap-south-1
ZONE=a
```

**Command:**
```bash
git commit -qam "Add zone"
git push -q
cd ../deploy-app
```

Add `Support: #ops channel` to the end of your `README.md`:

**Input file** (`README.md`):
```text
# deploy-app
## Setup
Run run-deploy.sh
Owner: platform team
Support: #ops channel
```

**Command:**
```bash
git commit -qam "Add support channel"
git pull --rebase
git log --oneline --graph -3
git push
```
**Sample Output:**
```text
From ../server
   d0d13e9..8057ea2  main       -> origin/main
Successfully rebased and updated refs/heads/main.
* 45dbe6c (HEAD -> main) Add support channel
* 8057ea2 (origin/main) Add zone
*   d0d13e9 Merge branch 'main' of ../server
|\  
To ../server.git
   8057ea2..45dbe6c  main -> main
```

The new history is straight. Page [14](14-rebase.md) explains rebase fully. To choose a default: `git config --global pull.rebase true`, or `pull.ff only`.

---

## 8. Branches on the remote

**Command:**
```bash
git switch -c feature/metrics
```
**Sample Output:**
```text
Switched to a new branch 'feature/metrics'
```

**Input file** (`metrics.conf`):
```text
METRICS=on
```

**Command:**
```bash
git add metrics.conf
git commit -qm "Add metrics"
git push
```
**Sample Output:**
```text
fatal: The current branch feature/metrics has no upstream branch.
To push the current branch and set the remote as upstream, use

    git push --set-upstream origin feature/metrics

```

A new branch has no upstream yet. Set it with `-u`:

**Command:**
```bash
git push -u origin feature/metrics
git branch -r
git ls-remote --heads origin
```
**Sample Output:**
```text
To ../server.git
 * [new branch]      feature/metrics -> feature/metrics
Branch 'feature/metrics' set up to track remote branch 'feature/metrics' from 'origin'.
  origin/feature/metrics
  origin/main
85d69a1d8b846ab83ff6c4238d9127c9f55e350d	refs/heads/feature/metrics
45dbe6ce9948e8f0987ded3192ca2b8bcc122dd9	refs/heads/main
```

`branch -r` shows your **bookmarks**. `ls-remote` asks the **server** itself. (Git 2.37 and later can set the upstream automatically with `push.autoSetupRemote`.)

Asha picks up the branch:

**Command:**
```bash
cd ../asha
git fetch
git switch feature/metrics
```
**Sample Output:**
```text
From /home/devops/practice/server
   8057ea2..45dbe6c  main            -> origin/main
 * [new branch]      feature/metrics -> origin/feature/metrics
Switched to a new branch 'feature/metrics'
Branch 'feature/metrics' set up to track remote branch 'feature/metrics' from 'origin'.
```

### Delete a remote branch, and prune old bookmarks

**Command:**
```bash
git switch -q main
cd ../deploy-app
git switch -q main
git push origin --delete feature/metrics
cd ../asha
git branch -r
git fetch --prune
git branch -r
```
**Sample Output:**
```text
To ../server.git
 - [deleted]         feature/metrics
  origin/HEAD -> origin/main
  origin/feature/metrics
  origin/main
From /home/devops/practice/server
 - [deleted]         (none)     -> origin/feature/metrics
  origin/HEAD -> origin/main
  origin/main
```

Asha's bookmark stayed until `--prune` removed it. Asha's **local** branch is not deleted.

**Command:**
```bash
git remote show origin
```
**Sample Output:**
```text
* remote origin
  Fetch URL: /home/devops/practice/server.git
  Push  URL: /home/devops/practice/server.git
  HEAD branch: main
  Remote branch:
    main tracked
  Local branches configured for 'git pull':
    feature/metrics merges with remote feature/metrics
    main            merges with remote main
  Local ref configured for 'git push':
    main pushes to main (local out of date)
```

---

## 9. Manage remote names and addresses

The first command below takes you back to your copy. Once there, you can also delete the local branch you no longer need: `git branch -qD feature/metrics`.

**Command:**
```bash
cd ../deploy-app
git remote rename origin upstream
git remote -v
```
**Sample Output:**
```text
upstream	../server.git (fetch)
upstream	../server.git (push)
```

Rename it back, then read one address:

**Command:**
```bash
git remote rename upstream origin
git remote get-url origin
```
**Sample Output:**
```text
../server.git
```

| Command | Use |
|---------|-----|
| `git remote add name url` | Add a remote |
| `git remote set-url name url` | Change its address |
| `git remote remove name` | Forget it |

---

## 10. DevOps use cases

| Situation | Command |
|-----------|---------|
| A deploy server must only follow the remote | `git pull --ff-only` |
| A script needs to know whether new commits exist | `git fetch -q` then `git rev-list --count HEAD..origin/main` |
| Check the latest commit **without cloning** | `git ls-remote <url> refs/heads/main` |
| Clean up stale bookmarks on a long-lived runner | `git fetch --prune` |

> `git pull` on a server with local edits can stop with a conflict halfway through a deploy. Servers should have **no** local changes.

---

## 11. Common mistakes at a glance

**Command:**
```bash
git remote add origin ../x.git
git push nowhere main
```
**Sample Output:**
```text
error: remote origin already exists.
fatal: 'nowhere' does not appear to be a git repository
fatal: Could not read from remote repository.

Please make sure you have the correct access rights
and the repository exists.
```

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Forced a push after a rejection | A teammate's commits are removed from the branch | Pull first. See page [14](14-rebase.md) |
| Trusted "up to date" without fetching | The information is old | `git fetch` |
| Expected `push` to send every branch | Only the current one goes | Push each branch you mean to share |
| Expected `push` to include uncommitted work | It sends commits only | Commit first |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Remote** | Another copy you exchange commits with |
| **`origin`** | The usual name of the main remote |
| **Remote-tracking branch** | A bookmark such as `origin/main` |
| **Upstream** | The remote branch yours is linked to |
| **Bare repository** | History only, no working files |

---

## 13. Try it yourself

1. Make a bare repo and two clones. Create a rejected push, then fix it.
2. Explain the difference between `fetch` and `pull` in one sentence.
3. Delete a branch on the server and prune it from the other clone.

---

## 14. Quick recap

- `clone` copies, `push` sends, `fetch` downloads, `pull` downloads and integrates.
- `origin/main` is as fresh as your last fetch.
- A rejected push means: **integrate first**, do not force.

**Next page:** [12 Authentication](12-authentication.md)
