# Merging

> **Before this page:** you have `main` and `feature/health-check` from page [08](08-branches.md), and you are on `main`.
>
> **By the end of this page** you can bring branches together and understand the shape of the history that results.

---

## 1. Start with a problem: the finished feature is stuck on its branch

The health check works. `main` does not have it yet. **Merging** brings the commits of another branch into the one you are on.

> **Direction matters.** First `switch` to the branch that should **receive** the work, then run `git merge other-branch`.

---

## 2. Fast-forward: just move the pointer

**Command:**
```bash
git log --oneline --graph --all -4
```
**Sample Output:**
```text
* d27eb13 (feature/health-check) Write health check
* ea12950 (HEAD -> main) Revert "Change port to 80"
* 6330c4c Change port to 80
* 3d52b8e Add timeout and health check
```

`main` has no new commits since the branch started. Git only needs to slide `main` forward.

**Command:**
```bash
git merge feature/health-check
git log --oneline --graph --all -3
```
**Sample Output:**
```text
Updating ea12950..d27eb13
Fast-forward
 health.sh | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)
* d27eb13 (HEAD -> main, feature/health-check) Write health check
* ea12950 Revert "Change port to 80"
* 6330c4c Change port to 80
```

No new commit was made. The branch has done its job, so delete it.

**Command:**
```bash
git branch -d feature/health-check
```
**Sample Output:**
```text
Deleted branch feature/health-check (was d27eb13).
```

---

## 3. Three-way merge: both sides moved

Now create work on **both** branches. First the feature.

**Command:**
```bash
git switch -qc feature/logging
```

**Input file** (`logging.conf`):
```text
LOG_FILE=/var/log/shop.log
```

**Command:**
```bash
git add logging.conf
git commit -qm "Add logging config"
git switch -q main
```

Meanwhile `main` also gets a commit.

**Input file** (`README.md`):
```text
# deploy-app
```

**Command:**
```bash
git add README.md
git commit -qm "Add README"
git log --oneline --graph --all -4
git branch --no-merged
```
**Sample Output:**
```text
* 8cd0363 (HEAD -> main) Add README
| * 3231e8e (feature/logging) Add logging config
|/  
* d27eb13 Write health check
* ea12950 Revert "Change port to 80"
  feature/logging
```

The history has **forked**. `--no-merged` lists branches whose work is not yet in the current branch.

Git compares three points: the **common ancestor** and the tip of each branch. That is why it is called a **three-way merge**. It then creates a **merge commit**.

**Follow the arrows:** the two lines of work come from one commit and join in the merge commit.

```mermaid
flowchart LR
    A["Common ancestor"] --> B["Add README<br/>on main"]
    A --> C["Add logging<br/>on feature"]
    B --> M["Merge commit"]
    C --> M
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A start
    class B,C proc
    class M ok
```

**Command:**
```bash
git merge --no-edit feature/logging
git log --oneline --graph -5
```
**Sample Output:**
```text
Merge made by the 'ort' strategy.
 logging.conf | 1 +
 1 file changed, 1 insertion(+)
 create mode 100644 logging.conf
*   859bd70 (HEAD -> main) Merge branch 'feature/logging'
|\  
| * 3231e8e (feature/logging) Add logging config
* | 8cd0363 Add README
|/  
* d27eb13 Write health check
```

`ort` is the name of Git's current default merge method. Older Git versions print `recursive`. Without `--no-edit`, your editor opens so you can write the merge message.

A merge commit has **two parents**. Look inside it:

**Command:**
```bash
git cat-file -p HEAD
```
**Sample Output:**
```text
tree afd9c361090265c2bf0bbf7d5a902e4412f9fff4
parent 8cd036364590687b900e1edafdded1e1a9bff0ff
parent 3231e8e88ae98371476b471413ecb8b51844de7a
author Dev Student <dev@example.com> 1796130800 +0000
committer Dev Student <dev@example.com> 1796130800 +0000

Merge branch 'feature/logging'
```

The first parent is where you were (`main`). The second is the branch you merged.

**Command:**
```bash
git branch --merged
git merge feature/logging
```
**Sample Output:**
```text
  feature/logging
* main
Already up to date.
```

Merging again does nothing. Delete the branch with `git branch -qd feature/logging`.

---

## 4. `--no-ff`: keep the branch visible

Even when a fast-forward is possible, `--no-ff` creates a merge commit, so history shows that a group of commits belonged to one feature.

**Command:**
```bash
git switch -qc feature/banner
```

**Input file** (`banner.sh`):
```bash
echo "== shop =="
```

**Command:**
```bash
git add banner.sh
git commit -qm "Add banner"
git switch -q main
git merge --no-ff -m "Merge feature/banner" feature/banner
git log --oneline --graph -4
```
**Sample Output:**
```text
Merge made by the 'ort' strategy.
 banner.sh | 1 +
 1 file changed, 1 insertion(+)
*   44c7568 (HEAD -> main) Merge feature/banner
|\  
| * 7ebccf3 (feature/banner) Add banner
|/  
*   859bd70 Merge branch 'feature/logging'
|\  
| * 3231e8e Add logging config
```

Delete it with `git branch -qd feature/banner`.

---

## 5. `--squash`: many messy commits, one clean commit

**Command:**
```bash
git switch -qc feature/docs
```

Add `## Setup` to `README.md` and commit, then add one more line and commit again.

**Input file** (`README.md`, first commit):
```text
# deploy-app
## Setup
```

**Command:**
```bash
git commit -qam "wip"
```

**Input file** (`README.md`, second commit):
```text
# deploy-app
## Setup
Run run-deploy.sh
```

**Command:**
```bash
git commit -qam "wip again"
git switch -q main
git merge --squash feature/docs
git status --short
```
**Sample Output:**
```text
Updating 44c7568..6f0148d
Fast-forward
Squash commit -- not updating HEAD
 README.md | 2 ++
 1 file changed, 2 insertions(+)
M  README.md
```

`--squash` **stages** the combined result but does not commit. You write one good commit.

**Command:**
```bash
git commit -m "Document setup"
git log --oneline -3
git branch -d feature/docs
```
**Sample Output:**
```text
[main 24e54b2] Document setup
 1 file changed, 2 insertions(+)
24e54b2 (HEAD -> main) Document setup
44c7568 Merge feature/banner
7ebccf3 Add banner
error: The branch 'feature/docs' is not fully merged.
If you are sure you want to delete it, run 'git branch -D feature/docs'.
```

Git does not know the squashed commit came from that branch. After checking that `main` has the content, force delete it.

**Command:**
```bash
git branch -D feature/docs
```
**Sample Output:**
```text
Deleted branch feature/docs (was 6f0148d).
```

---

## 6. Compare the three styles

| Style | New commit | Keeps each branch commit | Shows the fork |
|-------|-----------|--------------------------|----------------|
| Fast-forward | None | Yes | No |
| `--no-ff` or three-way | A merge commit | Yes | Yes |
| `--squash` | One ordinary commit | **No** | No |

### `--ff-only`: refuse surprises

Use it when you want to update only if no merge commit is needed. If both sides have new commits, it stops and changes nothing:

```text
fatal: Not possible to fast-forward, aborting.
```

---

## 7. DevOps use cases

| Situation | Choice |
|-----------|--------|
| A release branch must show which features went in | `git merge --no-ff` |
| A pull request has many "fix typo" commits | **Squash and merge** on GitHub (page [13](13-pull-requests.md)) |
| A deploy server must only follow the remote, never create commits | `git pull --ff-only` (page [11](11-remote-repositories.md)) |

---

## 8. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Merged while on the wrong branch | The wrong branch received the work | If not pushed, `git reset --hard ORIG_HEAD`. First check `git status` is clean |
| Merged with uncommitted edits | Git may refuse, or the merge gets confusing | Commit or stash first |
| Kept using a branch after squashing it | The same changes come back and may conflict | Delete it and start a new one |
| Saw "Already up to date" | You expected changes | Check that you named the right branch |

`ORIG_HEAD` is where your branch was before the last merge or reset.

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Merge** | Bring another branch's work into this one |
| **Fast-forward** | Move the pointer, no new commit |
| **Merge commit** | A commit with two parents |
| **Common ancestor** | The last commit both branches share |
| **Squash** | Combine many commits into one |

---

## 10. Try it yourself

1. In a practice repo, produce a fast-forward merge, then a merge commit.
2. Predict the result of `git merge --ff-only` when both branches have new commits, then test it.
3. Which style would you use for a branch with ten "wip" commits? Why?

---

## 11. Quick recap

- Switch to the **receiving** branch, then merge.
- Fast-forward moves a pointer. A three-way merge creates a merge commit.
- `--no-ff` keeps the shape, `--squash` flattens it.

**Next page:** [10 Merge conflicts](10-merge-conflicts.md)
