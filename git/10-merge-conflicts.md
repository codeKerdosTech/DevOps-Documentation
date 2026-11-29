# Merge Conflicts

> **Before this page:** you have finished page [09](09-merging.md). You are on `main` with a clean working tree.
>
> **By the end of this page** you can read a conflict calmly, resolve it, or back out.

---

## 1. Start with a problem: two people, one line

Two teammates change **the same line** in different ways. Git cannot guess which one is right, so it stops and asks you. That is a **merge conflict**. It is a normal part of teamwork, not an error in your repository.

**Follow the arrows:** a conflict ends in one of two ways, finish it or cancel it.

```mermaid
flowchart TD
    A["git merge"] --> B{"Same lines<br/>changed both sides?"}
    B -- No --> C["Merged automatically"]
    B -- Yes --> D["Conflict<br/>Git stops"]
    D --> E["Edit, git add,<br/>git commit"]
    D --> F["git merge --abort"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef dec fill:#FFC312,stroke:#E1A100,stroke-width:2px,color:#222
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    classDef bad fill:#E74C3C,stroke:#A93226,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    class A start
    class B dec
    class C,E ok
    class D bad
    class F proc
```

---

## 2. Make a conflict on purpose

**Input file** (`app.conf`, the starting point):
```text
APP_NAME=shop
PORT=9090
LOG_LEVEL=debug
TIMEOUT=30
```

On a feature branch, change the port to `3000`.

**Command:**
```bash
git switch -c feature/new-port
sed -i 's/PORT=9090/PORT=3000/' app.conf
git commit -am "Use port 3000"
git switch main
sed -i 's/PORT=9090/PORT=8443/' app.conf
git commit -am "Use port 8443"
git merge feature/new-port
```
**Sample Output:**
```text
Switched to a new branch 'feature/new-port'
[feature/new-port bbf9a2e] Use port 3000
 1 file changed, 1 insertion(+), 1 deletion(-)
Switched to branch 'main'
[main 3e16505] Use port 8443
 1 file changed, 1 insertion(+), 1 deletion(-)
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
Automatic merge failed; fix conflicts and then commit the result.
```

[`sed`](../linux/text-processing/sed.md) just replaces the text in place. You can use an editor instead.

---

## 3. Ask Git where you are

**Command:**
```bash
git status
```
**Sample Output:**
```text
On branch main
You have unmerged paths.
  (fix conflicts and run "git commit")
  (use "git merge --abort" to abort the merge)

Unmerged paths:
  (use "git add <file>..." to mark resolution)
	both modified:   app.conf

no changes added to commit (use "git add" and/or "git commit -a")
```

Git wrote **both versions** into the file.

**Command:**
```bash
cat app.conf
```
**Sample Output:**
```text
APP_NAME=shop
<<<<<<< HEAD
PORT=8443
=======
PORT=3000
>>>>>>> feature/new-port
LOG_LEVEL=debug
TIMEOUT=30
```

| Marker | Meaning |
|--------|---------|
| `<<<<<<< HEAD` | Start of **your current branch's** version |
| `=======` | The divider |
| `>>>>>>> feature/new-port` | End of the **incoming** version |

Lines outside the markers merged without trouble.

For a list of conflicted files only:

**Command:**
```bash
git diff --name-only --diff-filter=U
```
**Sample Output:**
```text
app.conf
```

`git diff` shows a combined view, with one column of `+` or `-` for each side:

**Command:**
```bash
git diff
```
**Sample Output:**
```text
diff --cc app.conf
index 501e8c7,5e1ff95..0000000
--- a/app.conf
+++ b/app.conf
@@@ -1,4 -1,4 +1,8 @@@
  APP_NAME=shop
++<<<<<<< HEAD
 +PORT=8443
++=======
+ PORT=3000
++>>>>>>> feature/new-port
  LOG_LEVEL=debug
  TIMEOUT=30
```

You cannot commit while the conflict is open.

**Command:**
```bash
git commit -m x
```
**Sample Output:**
```text
error: Committing is not possible because you have unmerged files.
hint: Fix them up in the work tree, and then use 'git add/rm <file>'
hint: as appropriate to mark resolution and make a commit.
fatal: Exiting because of an unresolved conflict.
U	app.conf
```

---

## 4. The way out: `git merge --abort`

**Command:**
```bash
git merge --abort
git status --short
cat app.conf
```
**Sample Output:**
```text
APP_NAME=shop
PORT=8443
LOG_LEVEL=debug
TIMEOUT=30
```

You are back to how things were before the merge. If you started with a clean working tree, abort is reliable.

---

## 5. See the original line too: `diff3`

It helps to know what the line was **before** either change.

**Command:**
```bash
git -c merge.conflictStyle=diff3 merge feature/new-port
cat app.conf
```
**Sample Output:**
```text
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
Automatic merge failed; fix conflicts and then commit the result.
APP_NAME=shop
<<<<<<< HEAD
PORT=8443
||||||| 24e54b2
PORT=9090
=======
PORT=3000
>>>>>>> feature/new-port
LOG_LEVEL=debug
TIMEOUT=30
```

The middle part, after `|||||||`, is the common ancestor. To always use it: `git config --global merge.conflictStyle diff3`. Newer Git (2.35 and later) also offers `zdiff3`. Run `git merge --abort` before continuing.

---

## 6. Take one whole side

Start the merge again with `git merge feature/new-port`. Then you can take one side for a **whole file**.

**Command:**
```bash
git checkout --theirs app.conf
cat app.conf
```
**Sample Output:**
```text
Updated 1 path from the index
APP_NAME=shop
PORT=3000
LOG_LEVEL=debug
TIMEOUT=30
```

**Command:**
```bash
git checkout --ours app.conf
cat app.conf
```
**Sample Output:**
```text
Updated 1 path from the index
APP_NAME=shop
PORT=8443
LOG_LEVEL=debug
TIMEOUT=30
```

| During a merge | Means |
|----------------|-------|
| `--ours` | The branch you are on |
| `--theirs` | The branch you are merging in |

> These replace the **whole file** with one side, so other changes from the other side in that file are lost. During a **rebase** (page [14](14-rebase.md)) the meaning of ours and theirs is **swapped**.

---

## 7. Resolve by hand

Bring the markers back with:

```bash
git checkout -m app.conf
```

Before you finish, `git diff --check` can find markers you left behind.

**Command:**
```bash
git diff --check
```
**Sample Output:**
```text
app.conf:2: leftover conflict marker
app.conf:4: leftover conflict marker
app.conf:6: leftover conflict marker
```

Now open the file, decide what is correct, and **delete all marker lines**. The answer may be one side, the other, or something new. Here the team agrees on `3000`:

**Input file** (`app.conf`, resolved):
```text
APP_NAME=shop
PORT=3000
LOG_LEVEL=debug
TIMEOUT=30
```

**Command:**
```bash
git diff --check; echo "code: $?"
git add app.conf
git status
```
**Sample Output:**
```text
code: 0
On branch main
All conflicts fixed but you are still merging.
  (use "git commit" to conclude merge)

Changes to be committed:
	modified:   app.conf

```

`git add` is how you tell Git "this file is resolved". It does **not** check that your answer is right, so **test the program** before committing.

**Command:**
```bash
git commit --no-edit
git log --oneline --graph -4
```
**Sample Output:**
```text
[main f07d7ad] Merge branch 'feature/new-port'
*   f07d7ad (HEAD -> main) Merge branch 'feature/new-port'
|\  
| * bbf9a2e (feature/new-port) Use port 3000
* | 3e16505 Use port 8443
|/  
* 24e54b2 Document setup
```

Clean up with `git branch -qd feature/new-port`.

---

## 8. Another kind: deleted on one side, changed on the other

One branch deletes `banner.sh`:

**Command:**
```bash
git switch -qc feature/cleanup
git rm -q banner.sh
git commit -qm "Remove banner"
git switch -q main
```

`main` changes the same file:

**Input file** (`banner.sh`):
```bash
echo "== shop =="
# v2
```

**Command:**
```bash
git commit -qam "Update banner"
git merge feature/cleanup
git status --short
```
**Sample Output:**
```text
CONFLICT (modify/delete): banner.sh deleted in feature/cleanup and modified in HEAD.  Version HEAD of banner.sh left in tree.
Automatic merge failed; fix conflicts and then commit the result.
UD banner.sh
```

There are no markers. You decide: keep the file with `git add banner.sh`, or delete it with `git rm banner.sh`. We delete it.

**Command:**
```bash
git rm banner.sh
git commit --no-edit
```
**Sample Output:**
```text
rm 'banner.sh'
[main 1d7e89b] Merge branch 'feature/cleanup'
```

Clean up with `git branch -qd feature/cleanup`.

---

## 9. Fewer and smaller conflicts

| Habit | Why it helps |
|-------|--------------|
| Keep branches short-lived | Less time to drift apart |
| Merge `main` into your branch often | Small conflicts early, not a big one late |
| Make small, focused commits | Easier to understand each side |
| Do not reformat whole files in a feature change | Reformatting touches every line |
| Talk to the other author | They know why they changed it |

> A binary file, such as an image, cannot be merged line by line. You must choose one whole version.

---

## 10. DevOps use cases

- **Config and IaC files:** two people edit the same Terraform or YAML block. After resolving, validate before committing, for example with `terraform validate`, because a merged file can be valid Git but broken configuration.
- **CI guard:** a pipeline step can fail the build if markers were committed. [`grep`](../linux/text-processing/grep.md) returns `0` when it finds them:

```bash
git grep -nE '^(<<<<<<<|>>>>>>>) ' && exit 1 || echo "no conflict markers"
```

---

## 11. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Committed with markers still in the file | The app breaks on `<<<<<<<` | Search before committing, `git diff --check` |
| Kept your side without reading theirs | A teammate's fix disappears | Read both, ask the author |
| Panicked and deleted the folder | Lost uncommitted work | `git merge --abort` |
| Started a merge with unsaved edits | Abort may not restore them cleanly | Commit or stash first |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Conflict** | Git needs a human to decide |
| **Markers** | `<<<<<<<`, `=======`, `>>>>>>>` |
| **Ours / theirs** | Current branch and incoming branch, in a merge |
| **Resolve** | Fix the file and `git add` it |
| **Abort** | Cancel the merge |

---

## 13. Try it yourself

1. Create a conflict in a practice repo and resolve it by writing a **third** value.
2. Create it again and use `--abort`. Check that nothing changed.
3. Repeat with `diff3` and explain the middle section.

---

## 14. Quick recap

- A conflict means both sides changed the same lines.
- `git status` tells you what is unresolved.
- Edit, remove markers, **test**, `git add`, `git commit`.
- `git merge --abort` cancels.

**Next page:** [11 Remote repositories](11-remote-repositories.md)
