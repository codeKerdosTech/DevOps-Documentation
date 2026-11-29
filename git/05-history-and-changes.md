# History and Changes

> **Before this page:** you have finished page [04](04-three-areas.md). `deploy-app` has five commits and a clean working tree.
>
> **By the end of this page** you can answer who changed what, when and why.

---

## 1. Start with a problem: "it worked yesterday"

The app is printing far too many log lines. Something changed. Git kept a record of every commit, so we can ask it.

First we need a change from a teammate. Edit the log level, so the file is:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=9090
LOG_LEVEL=debug
```

Commit it **as if** a teammate wrote it. `--author` sets the author of this one commit.

**Command:**
```bash
git commit -am "Enable debug logging" --author="Asha Ops <asha@example.com>"
```
**Sample Output:**
```text
[main b036801] Enable debug logging
 Author: Asha Ops <asha@example.com>
 1 file changed, 1 insertion(+), 1 deletion(-)
```

> Your commit IDs and dates will differ from this page. Use **your** IDs when a command needs one.

---

## 2. The big idea: three questions, three tools

**Start with your question:** each question on the left has its own command on the right.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    Q1["Who saved what,<br/>and when?"] --> C1["git log"]
    Q2["What changed<br/>in one commit?"] --> C2["git show ID"]
    Q3["Who last changed<br/>each line?"] --> C3["git blame file"]
    classDef ask fill:#FCF3CF,stroke:#B7950B,color:#000
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class Q1,Q2,Q3 ask
    class C1,C2,C3 info
```

---

## 3. `git log`: the timeline

**Command:**
```bash
git log --oneline
```
**Sample Output:**
```text
b036801 (HEAD -> main) Enable debug logging
5f4f167 Update deploy script
16e5c63 Add log level
7db4d96 Change port to 9090
7c774a4 Add deploy script
0f13e47 Add app config
```

`(HEAD -> main)` means: you are on branch `main`, and this is its latest commit. Page [08](08-branches.md) explains it.

> Long output opens in a **pager**. Press **Space** for the next page and **q** to quit. See [less](../linux/file-management/less.md).

### Limit how much you see

**Command:**
```bash
git log -2
```
**Sample Output:**
```text
commit b036801ed3f19c0fc95576b65de4ef53a25f2191 (HEAD -> main)
Author: Asha Ops <asha@example.com>
Date:   Mon Nov 30 13:43:20 2026 +0000

    Enable debug logging

commit 5f4f167d26d6fe98df5632100c3094abcbad3ca6
Author: Dev Student <dev@example.com>
Date:   Mon Nov 30 12:53:20 2026 +0000

    Update deploy script
```

`-n 2` means the same as `-2`.

### Show which files changed

**Command:**
```bash
git log --stat -2
```
**Sample Output:**
```text
commit b036801ed3f19c0fc95576b65de4ef53a25f2191 (HEAD -> main)
Author: Asha Ops <asha@example.com>
Date:   Mon Nov 30 13:43:20 2026 +0000

    Enable debug logging

 app.conf | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

commit 5f4f167d26d6fe98df5632100c3094abcbad3ca6
Author: Dev Student <dev@example.com>
Date:   Mon Nov 30 12:53:20 2026 +0000

    Update deploy script

 deploy.sh | 1 +
 1 file changed, 1 insertion(+)
```

### Show the changed lines

**Command:**
```bash
git log -p -1
```
**Sample Output:**
```text
commit b036801ed3f19c0fc95576b65de4ef53a25f2191 (HEAD -> main)
Author: Asha Ops <asha@example.com>
Date:   Mon Nov 30 13:43:20 2026 +0000

    Enable debug logging

diff --git a/app.conf b/app.conf
index 9a06a32..7b2d2d7 100644
--- a/app.conf
+++ b/app.conf
@@ -1,3 +1,3 @@
 APP_NAME=shop
 PORT=9090
-LOG_LEVEL=info
+LOG_LEVEL=debug
```

There is our noisy log: `info` became `debug`.

---

## 4. Search the history

| Question | Option |
|----------|--------|
| Commits by one person | `--author="name"` |
| Message contains a word | `--grep="word"`, add `-i` to ignore case |
| A piece of text was added or removed | `-S "text"` |
| Commits that touched a file | `-- path` |
| Commits after a date | `--since="date"`, also `--until` |
| Oldest first | `--reverse` |

**Command:**
```bash
git log --oneline --author="Asha"
git log --oneline --grep="LOG" -i
```
**Sample Output:**
```text
b036801 (HEAD -> main) Enable debug logging
b036801 (HEAD -> main) Enable debug logging
16e5c63 Add log level
```

The first command found one commit. The second found two.

**When did port `9090` appear?** `-S` finds commits that changed **how many times** the text occurs.

**Command:**
```bash
git log --oneline -S "9090"
```
**Sample Output:**
```text
7db4d96 Change port to 9090
```

**What happened to one file?** The `--` separates options from file paths.

**Command:**
```bash
git log --oneline -- deploy.sh
```
**Sample Output:**
```text
5f4f167 Update deploy script
7c774a4 Add deploy script
```

**What happened since 09:00?**

**Command:**
```bash
git log --oneline --since="2026-11-30 09:00 +0000"
```
**Sample Output:**
```text
b036801 (HEAD -> main) Enable debug logging
5f4f167 Update deploy script
16e5c63 Add log level
7db4d96 Change port to 9090
```

Use a date that suits your own history, such as `--since="2 hours ago"`.

**Command:**
```bash
git log --oneline --reverse
```
**Sample Output:**
```text
0f13e47 Add app config
7c774a4 Add deploy script
7db4d96 Change port to 9090
16e5c63 Add log level
5f4f167 Update deploy script
b036801 (HEAD -> main) Enable debug logging
```

### Choose your own columns

**Command:**
```bash
git log --format="%h | %an | %ad | %s" --date=short
```
**Sample Output:**
```text
b036801 | Asha Ops | 2026-11-30 | Enable debug logging
5f4f167 | Dev Student | 2026-11-30 | Update deploy script
16e5c63 | Dev Student | 2026-11-30 | Add log level
7db4d96 | Dev Student | 2026-11-30 | Change port to 9090
7c774a4 | Dev Student | 2026-11-30 | Add deploy script
0f13e47 | Dev Student | 2026-11-30 | Add app config
```

`%h` short ID, `%an` author name, `%ad` author date, `%s` message summary. Scripts use this to build release notes.

Count commits per person:

**Command:**
```bash
git shortlog -sn HEAD
```
**Sample Output:**
```text
     5	Dev Student
     1	Asha Ops
```

---

## 5. Naming commits: IDs and `HEAD`

| Name | Meaning |
|------|---------|
| `b036801` | A commit ID. The first 7 or so characters are usually enough |
| `HEAD` | The commit you are on now |
| `HEAD~1` | One commit before `HEAD` |
| `HEAD~3` | Three commits before `HEAD` |

---

## 6. `git show`: look at one thing

**Command:**
```bash
git show HEAD~1
```
**Sample Output:**
```text
commit 5f4f167d26d6fe98df5632100c3094abcbad3ca6
Author: Dev Student <dev@example.com>
Date:   Mon Nov 30 12:53:20 2026 +0000

    Update deploy script

diff --git a/deploy.sh b/deploy.sh
index 7bb84cc..cf5b7c8 100755
--- a/deploy.sh
+++ b/deploy.sh
@@ -1,2 +1,3 @@
 #!/bin/bash
 echo "Deploying the app..."
+# checked
```

See an **old version of a file** without changing anything. Use `commit:path`.

**Command:**
```bash
git show HEAD~3:app.conf
```
**Sample Output:**
```text
APP_NAME=shop
PORT=9090
```

---

## 7. `git diff` between two commits

**Command** (older first, newer second):
```bash
git diff HEAD~2 HEAD
```
**Sample Output:**
```text
diff --git a/app.conf b/app.conf
index 9a06a32..7b2d2d7 100644
--- a/app.conf
+++ b/app.conf
@@ -1,3 +1,3 @@
 APP_NAME=shop
 PORT=9090
-LOG_LEVEL=info
+LOG_LEVEL=debug
diff --git a/deploy.sh b/deploy.sh
index 7bb84cc..cf5b7c8 100755
--- a/deploy.sh
+++ b/deploy.sh
@@ -1,2 +1,3 @@
 #!/bin/bash
 echo "Deploying the app..."
+# checked
```

Often you only need a summary.

**Command:**
```bash
git diff HEAD~4 HEAD --stat
git diff HEAD~4 HEAD --name-status
```
**Sample Output:**
```text
 app.conf  | 3 ++-
 deploy.sh | 1 +
 2 files changed, 3 insertions(+), 1 deletion(-)
M	app.conf
M	deploy.sh
```

`M` modified, `A` added, `D` deleted, `R` renamed.

---

## 8. `git blame`: who last changed each line

**Command:**
```bash
git blame app.conf
```
**Sample Output:**
```text
^0f13e47 (Dev Student 2026-11-30 06:53:20 +0000 1) APP_NAME=shop
7db4d969 (Dev Student 2026-11-30 10:53:20 +0000 2) PORT=9090
b036801e (Asha Ops    2026-11-30 13:43:20 +0000 3) LOG_LEVEL=debug
```

`^` marks the first commit of the repository. Look at only line 3:

**Command:**
```bash
git blame -L 3,3 app.conf
```
**Sample Output:**
```text
b036801e (Asha Ops 2026-11-30 13:43:20 +0000 3) LOG_LEVEL=debug
```

Then run `git show b036801` to read the **reason**.

> `blame` is for finding **context**, not for blaming people. The person shown may only have reformatted the line or fixed something around it.

---

## 9. DevOps use cases

| Situation | Command |
|-----------|---------|
| Production broke today. What was merged recently? | `git log --oneline --since="1 day ago"` |
| Which commits changed the pipeline file? | `git log -p -- .github/workflows/` |
| When was a setting removed? | `git log -S "MAX_CONNECTIONS" --oneline` |
| What goes out in this release? | `git log --oneline v1.0.0..HEAD` (tags are on page [16](16-tags-and-releases.md)) |

---

## 10. Common mistakes at a glance

Asking about a path or name that Git does not know:

**Command:**
```bash
git log --oneline nofile
```
**Sample Output:**
```text
fatal: ambiguous argument 'nofile': unknown revision or path not in the working tree.
Use '--' to separate paths from revisions, like this:
'git <command> [<revision>...] -- [<file>...]'
```

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Stuck in the pager | The prompt does not come back | Press `q` |
| Swapped the order in `git diff A B` | `+` and `-` look reversed | Put the older commit first |
| Searched messages to find a code change | Messages do not mention it | Use `-S "text"` or `-p` |
| Copied an ID from this page | `unknown revision` | Use an ID from your own log |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Log** | The list of commits |
| **`HEAD`** | Where you are now |
| **`HEAD~2`** | Two commits back |
| **Blame** | Which commit last changed each line |
| **Pager** | The screen-by-screen viewer |

---

## 12. Try it yourself

1. Show only the commits that touched `app.conf`.
2. Print `app.conf` as it was in your first commit.
3. Find the commit that added the text `checked`.

<details>
<summary>Answers (open only after trying)</summary>

1. `git log --oneline -- app.conf`
2. `git show <first-commit-id>:app.conf`
3. `git log --oneline -S "checked"`
</details>

---

## 13. Quick recap

- `git log` shows the timeline, and has many filters.
- `git show` opens one commit or an old file.
- `git diff A B` compares two points.
- `git blame` shows the last change to each line.

**Next page:** [06 Ignoring and managing files](06-ignoring-and-managing-files.md)
