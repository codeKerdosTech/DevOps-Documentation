# Your First Repository

> **Before this page:** Git knows your name and email (page [02](02-install-and-configure.md)).
>
> **By the end of this page** you have created a repository and made two commits.

---

## 1. Start with a problem

Our team has a small project called **`deploy-app`**. It has a config file and a deploy script. Next week someone will ask, "who changed the port?" We want an answer, so we put the project under Git. **This project grows across the whole series.**

---

## 2. The big idea: three steps

Think of sending a parcel:

1. **Change** files, as usual.
2. **Pack** the changes you want into a box: `git add`.
3. **Seal and label** the box: `git commit -m "message"`.

**Example:** follow one file, `app.conf`. It must be added before it can be committed.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Your folder<br/>app.conf edited"] -- "git add" --> B["Staging area<br/>app.conf chosen"]
    B -- "git commit" --> C["History<br/>app.conf saved"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B info
    class C ok
```

---

## 3. Create the repository

**Command:**
```bash
mkdir deploy-app
cd deploy-app
git status
```
**Sample Output:**
```text
fatal: not a git repository (or any of the parent directories): .git
```

It is only a folder so far. Turn it into a repository with `git init`.

**Command:**
```bash
git init
ls -a
```
**Sample Output:**
```text
Initialized empty Git repository in /home/devops/practice/deploy-app/.git/
.
..
.git
```

The hidden `.git` folder **is** the repository: history, settings and everything else.

**Command:**
```bash
ls .git
```
**Sample Output:**
```text
HEAD
branches
config
description
hooks
info
objects
refs
```

> **Do not edit or delete files in `.git` by hand.** Deleting this folder deletes the whole local history.
>
> **Do not run `git init` in your home folder.** Git would treat everything you own as one project.

---

## 4. `git status`: the command you will run most

**Command:**
```bash
git status
```
**Sample Output:**
```text
On branch main

No commits yet

nothing to commit (create/copy files and use "git add" to track)
```

`git status` changes nothing. Run it whenever you are unsure.

---

## 5. Add your first file

Create a file with your editor. Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=8080
```

**Command:**
```bash
git status
```
**Sample Output:**
```text
On branch main

No commits yet

Untracked files:
  (use "git add <file>..." to include in what will be committed)
	app.conf

nothing added to commit but untracked files present (use "git add" to track)
```

**Untracked** means Git sees the file but is not recording it. Add it.

**Command:**
```bash
git add app.conf
git status
```
**Sample Output:**
```text
On branch main

No commits yet

Changes to be committed:
  (use "git rm --cached <file>..." to unstage)
	new file:   app.conf

```

The file is now **staged**. Notice that Git tells you how to undo the step. Read these hints.

---

## 6. Make your first commit

**Command:**
```bash
git commit -m "Add app config"
```
**Sample Output:**
```text
[main (root-commit) 0f13e47] Add app config
 1 file changed, 2 insertions(+)
 create mode 100644 app.conf
```

| Part | Meaning |
|------|---------|
| `main` | The branch you committed to |
| `root-commit` | The very first commit, with nothing before it |
| `0f13e47` | The short **commit ID**. Yours will be different |
| `2 insertions(+)` | Two lines were added |
| `100644` | A normal file. `100755` means executable |

**Command:**
```bash
git status
git log
```
**Sample Output:**
```text
On branch main
nothing to commit, working tree clean
commit 0f13e47702591fcfb01a2005645a5d00b47e30d8
Author: Dev Student <dev@example.com>
Date:   Mon Nov 30 06:53:20 2026 +0000

    Add app config
```

The long text after `commit` is the full ID. Git calculates it from the commit's contents, including your name and the time, so **your IDs will not match this page**.

---

## 7. Second commit: the deploy script

Let's say we have this file `deploy.sh`:

**Input file** (`deploy.sh`):
```bash
#!/bin/bash
echo "Deploying the app..."
```

Make it executable, then check status in **short** form.

**Command:**
```bash
chmod +x deploy.sh
git status --short
```
**Sample Output:**
```text
?? deploy.sh
```

`??` means untracked.

**Command:**
```bash
git add deploy.sh
git commit -m "Add deploy script"
git log --oneline
```
**Sample Output:**
```text
[main 7c774a4] Add deploy script
 1 file changed, 2 insertions(+)
 create mode 100755 deploy.sh
7c774a4 Add deploy script
0f13e47 Add app config
```

`git log --oneline` shows one commit per line, **newest first**.

> **Git Bash on Windows:** Windows does not store the Linux executable permission, so `chmod +x` may not change what Git records. You may see `100644`. To record a script as executable, run `git add deploy.sh` and then `git update-index --chmod=+x deploy.sh`.

---

## 8. Writing good commit messages

A message should finish the sentence **"This commit will..."**.

| Weak | Better |
|------|--------|
| `update` | `Change app port to 9090` |
| `fix` | `Fix deploy script failing on missing config` |
| `final changes` | `Add log level setting` |

For a longer explanation, run `git commit` without `-m`. Your editor opens. Write a short summary line (about 50 characters), leave one **blank line**, then explain **why**. If you save an empty message, Git cancels the commit.

---

## 9. Common mistakes at a glance

Committing when nothing changed:

**Command:**
```bash
git commit -m "nothing"
```
**Sample Output:**
```text
On branch main
nothing to commit, working tree clean
```

Adding a file that does not exist:

**Command:**
```bash
git add nothere.txt
```
**Sample Output:**
```text
fatal: pathspec 'nothere.txt' did not match any files
```

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Ran Git in the wrong folder | `not a git repository` | Check with `pwd`, then `cd` into the project |
| Forgot `git add` | The change is not in the commit | Add, then commit |
| Ran `git commit` without `-m` and got stuck in an editor | The terminal seems frozen | Save and close the editor. In vim type `:wq`, see [vim](../linux/editors/vim.md) |
| Ran `git init` inside another repository | A confusing repository inside a repository | Check `git status` before `git init` |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **`git init`** | Make this folder a repository |
| **Untracked** | Git is not recording this file yet |
| **Staged** | Chosen for the next commit |
| **Commit ID** | The unique code of a commit |
| **Clean** | Nothing new to commit |

---

## 11. Try it yourself

1. Create a second practice repo called `notes`, add one file and commit it.
2. Run `git status` after **every** step and read the whole output.
3. Make three commits, then run `git log --oneline`. Which one is on top?

---

## 12. Quick recap

- `git init` creates a repository. Its data is in `.git`.
- `git status` tells you where you are.
- `git add` stages, `git commit -m` saves.
- `git log --oneline` shows history, newest first.

**Next page:** [04 The three areas](04-three-areas.md)
