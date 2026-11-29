# The Three Areas: Working Tree, Staging Area, Repository

> **Before this page:** you have the `deploy-app` repository with two commits (page [03](03-first-repository.md)).
>
> **By the end of this page** you know where a change is at any moment, and you can choose exactly what goes into a commit.

---

## 1. Start with a problem: two changes, one commit?

You fixed the port, and you also started an unfinished experiment. You want to save **only the fix**. Git can do this because it has a middle step between your files and history.

---

## 2. The big idea: desk, tray, archive

| Area | Everyday picture | What it is |
|------|------------------|------------|
| **Working tree** | Your desk | The files you see and edit |
| **Staging area** (also called the **index**) | A tray of papers ready to file | What the next commit will contain |
| **Repository** | The archive | Committed history inside `.git` |

**Follow the arrows:** the commands `add` and `commit` move work forward. The `restore` commands take it back.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    W["Working tree<br/>files you edit"] -- "git add" --> S["Staging area<br/>next commit"]
    S -- "git commit" --> R["Repository<br/>saved history"]
    S -- "git restore<br/>discards edits" --> W
    R -- "git restore --staged<br/>unstages" --> S
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class W,S info
    class R ok
```

(Page [07](07-undoing-things.md) covers the two `restore` arrows, which take things back.)

---

## 3. Do this with me: watch a change travel

Edit `app.conf` and change the port. The file now looks like this:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=9090
```

**Command:**
```bash
git status --short
git diff
git diff --staged
```
**Sample Output:**
```text
 M app.conf
diff --git a/app.conf b/app.conf
index e697723..2dd4d26 100644
--- a/app.conf
+++ b/app.conf
@@ -1,2 +1,2 @@
 APP_NAME=shop
-PORT=8080
+PORT=9090
```

`git diff` showed the change. `git diff --staged` printed **nothing**, because nothing is staged yet.

How to read a diff:

| Line starts with | Meaning |
|------------------|---------|
| `-` | Removed line (old) |
| `+` | Added line (new) |
| a space | Unchanged line, shown for context |
| `@@ -1,2 +1,2 @@` | Old file: from line 1, 2 lines. New file: from line 1, 2 lines |

Now stage it.

**Command:**
```bash
git add app.conf
git status --short
git diff
git diff --staged
```
**Sample Output:**
```text
M  app.conf
diff --git a/app.conf b/app.conf
index e697723..2dd4d26 100644
--- a/app.conf
+++ b/app.conf
@@ -1,2 +1,2 @@
 APP_NAME=shop
-PORT=8080
+PORT=9090
```

This time `git diff` was empty and `git diff --staged` showed the change. The change moved from the desk to the tray.

| Command | Compares |
|---------|----------|
| `git diff` | Working tree with staging area |
| `git diff --staged` | Staging area with the last commit |
| `git diff HEAD` | Working tree with the last commit |

`--cached` means the same as `--staged`.

---

## 4. A surprise: one file in two areas

`app.conf` is staged. Now add one more line **without** running `git add`:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=9090
LOG_LEVEL=info
```

**Command:**
```bash
git status
```
**Sample Output:**
```text
On branch main
Changes to be committed:
  (use "git restore --staged <file>..." to unstage)
	modified:   app.conf

Changes not staged for commit:
  (use "git add <file>..." to update what will be committed)
  (use "git restore <file>..." to discard changes in working directory)
	modified:   app.conf

```

The same file is listed **twice**. `git add` took a **snapshot at that moment**. Later edits are not included.

**Command:**
```bash
git status --short
git diff
```
**Sample Output:**
```text
MM app.conf
diff --git a/app.conf b/app.conf
index 2dd4d26..9a06a32 100644
--- a/app.conf
+++ b/app.conf
@@ -1,2 +1,3 @@
 APP_NAME=shop
 PORT=9090
+LOG_LEVEL=info
```

### Reading `git status --short`

There are **two columns**. The left one is the staging area, the right one is the working tree.

| Code | Meaning |
|------|---------|
| ` M` | Changed, not staged |
| `M ` | Change staged |
| `MM` | Staged, then changed again |
| `A ` | New file staged |
| `??` | Untracked |

Commit now, and only the staged part is saved.

**Command:**
```bash
git commit -m "Change port to 9090"
git status --short
git show --stat HEAD
```
**Sample Output:**
```text
[main 7db4d96] Change port to 9090
 1 file changed, 1 insertion(+), 1 deletion(-)
 M app.conf
commit 7db4d969e49d5496bc086e3ca9b93d1311959638
Author: Dev Student <dev@example.com>
Date:   Mon Nov 30 10:53:20 2026 +0000

    Change port to 9090

 app.conf | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)
```

`LOG_LEVEL` is still waiting on the desk. Save it as its own commit.

**Command:**
```bash
git add app.conf
git commit -m "Add log level"
```
**Sample Output:**
```text
[main 16e5c63] Add log level
 1 file changed, 1 insertion(+)
```

---

## 5. Many ways to add

Add the line `# checked` to the end of `deploy.sh`:

**Input file** (`deploy.sh`):
```bash
#!/bin/bash
echo "Deploying the app..."
# checked
```

Also create a scratch file `notes.txt`:

**Input file** (`notes.txt`):
```text
temp notes
```

| Command | Stages |
|---------|--------|
| `git add file` | That file |
| `git add .` | All changes in the current folder and below, including new files |
| `git add -u` | Changes and deletions of **tracked** files only |
| `git add -A` | Everything in the whole repository |
| `git add -p` | Chosen pieces, asking one at a time |

**Command:**
```bash
git status --short
git add -u
git status --short
```
**Sample Output:**
```text
 M deploy.sh
?? notes.txt
M  deploy.sh
?? notes.txt
```

`-u` left the new file alone.

**Command:**
```bash
git add -A
git status --short
```
**Sample Output:**
```text
M  deploy.sh
A  notes.txt
```

`-A` took everything. We do not want to commit our scratch notes, so unstage both.

**Command:**
```bash
git restore --staged notes.txt deploy.sh
git status --short
```
**Sample Output:**
```text
 M deploy.sh
?? notes.txt
```

> **Habit to build:** run `git status` before every commit. `git add .` and `git add -A` are how passwords and log files get committed by accident.

### The shortcut: `git commit -a`

`-a` stages every changed **tracked** file and commits in one step. It ignores new files.

**Command:**
```bash
git commit -a -m "Update deploy script"
git status --short
```
**Sample Output:**
```text
[main 5f4f167] Update deploy script
 1 file changed, 1 insertion(+)
?? notes.txt
```

---

## 6. Pick pieces with `git add -p`

Add one line to each file.

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=9090
LOG_LEVEL=info
API_URL=http://api.local
```

**Input file** (`deploy.sh`):
```bash
#!/bin/bash
echo "Deploying the app..."
# checked
# end
```

**Command:**
```bash
git add -p
```
**Sample Output** (here we typed `y` for the first question and `n` for the second):
```text
diff --git a/app.conf b/app.conf
index 9a06a32..2bc570c 100644
--- a/app.conf
+++ b/app.conf
@@ -1,3 +1,4 @@
 APP_NAME=shop
 PORT=9090
 LOG_LEVEL=info
+API_URL=http://api.local
(1/1) Stage this hunk [y,n,q,a,d,e,?]? y
diff --git a/deploy.sh b/deploy.sh
index cf5b7c8..f06416d 100755
--- a/deploy.sh
+++ b/deploy.sh
@@ -1,3 +1,4 @@
 #!/bin/bash
 echo "Deploying the app..."
 # checked
+# end
(1/1) Stage this hunk [y,n,q,a,d,e,?]? n
```

A **hunk** is one block of changes. Type `y` to stage it, `n` to skip it, `q` to stop, or `?` for help.

**Command:**
```bash
git status --short
```
**Sample Output:**
```text
M  app.conf
 M deploy.sh
?? notes.txt
```

### Tidy up before the next page

This throws away the two practice lines and the notes file. `git restore` **permanently** discards uncommitted changes, and `rm` does not use a recycle bin.

**Command:**
```bash
git restore --staged .
git restore .
rm notes.txt
git log --oneline
```
**Sample Output:**
```text
5f4f167 Update deploy script
16e5c63 Add log level
7db4d96 Change port to 9090
7c774a4 Add deploy script
0f13e47 Add app config
```

---

## 7. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Edited after `git add` and committed | The newest edit is missing | `git add` again before committing |
| Ran `git diff` after staging and saw nothing | You think the change is gone | Use `git diff --staged` |
| Expected `commit -a` to include a new file | The new file is not committed | `git add` it first |
| Used `git add .` without looking | Unwanted files are committed | Run `git status` first, and use `.gitignore` (page [06](06-ignoring-and-managing-files.md)) |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Working tree** | The files you edit |
| **Staging area / index** | The next commit, being prepared |
| **Tracked** | A file Git is recording |
| **Diff** | The lines that changed |
| **Hunk** | One block inside a diff |

---

## 9. Try it yourself

1. Change a file, stage it, change it again. Predict the `git status --short` code before you run it.
2. Change two files and commit them as **two separate** commits.
3. Which command shows what will go into the next commit?

<details>
<summary>Answer for exercise 3</summary>

`git diff --staged`
</details>

---

## 10. Quick recap

- Changes travel: **working tree, staging area, repository**.
- `git add` takes a snapshot **at that moment**.
- `git diff` shows unstaged changes, `git diff --staged` shows staged ones.
- `git add -p` lets you commit only part of your work.

**Next page:** [05 History and changes](05-history-and-changes.md)
