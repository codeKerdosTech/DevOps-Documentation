# What is Git? Fix a Broken Deployment

> **Before this page:** you can use `cd`, `ls` and `cat`, and edit a file with [nano](../linux/editors/nano.md). No Git knowledge is needed.
>
> **By the end of this page** you will have found the change that broke a deployment, undone it, and learned what Git is.

---

## 1. The incident

> **From:** your team lead
> **Subject:** Shop deployment is failing
>
> The shop app deployed fine on Friday. Today it fails. Three people changed the project on Saturday: **Asha, Ben and Chen**. All three say, *"I only made a small change."*
>
> You are on call. Find the change that broke it, and fix it. **Don't throw away the good work.**

This is a practice story. The failure and the commands are real, and you will run them on your own machine.

---

## 2. Break your own copy

You need Git and a Linux-style terminal: Linux, WSL2 or Git Bash. Check that Git is there.

**Command:**
```bash
git --version
```
**Sample Output:**
```text
git version 2.34.1
```

You need version **2.28 or newer**. Your number may differ. If the command is not found, follow [Install Git](02-install-and-configure.md#2-install-git), then come back.

Now create the broken project. In an empty practice folder, run `nano make-incident.sh`, paste the script below, and save it.

> **Don't study the script yet.** It shows who did what, so reading it spoils the investigation. It creates a folder called `shop-incident` and makes its Git settings **inside that folder only**.

Let's say we have this file `make-incident.sh`:

<details>
<summary><b>Input file</b> (<code>make-incident.sh</code>): click to open, then copy all of it</summary>

```bash
#!/bin/bash
# Builds the practice project "shop-incident" in the current folder.
set -e

mkdir shop-incident
cd shop-incident
git init -q
git symbolic-ref HEAD refs/heads/main

# These settings apply to this practice project only.
git config user.name "On-call Student"
git config user.email "student@example.com"
git config core.autocrlf false
git config commit.gpgsign false

# save NAME EMAIL DATE MESSAGE : commit all files as one teammate
save() {
  git add .
  GIT_AUTHOR_NAME="$1" GIT_AUTHOR_EMAIL="$2" GIT_AUTHOR_DATE="$3" \
  GIT_COMMITTER_NAME="$1" GIT_COMMITTER_EMAIL="$2" GIT_COMMITTER_DATE="$3" \
  git commit -q -m "$4"
}

cat > app.conf <<'EOF'
APP_NAME=shop
PORT=8080

# database
DB_HOST=db.local
DB_NAME=shop
EOF

cat > deploy.sh <<'EOF'
#!/bin/bash
unset APP_NAME PORT
source ./app.conf

if [ -z "$PORT" ]; then
  echo "ERROR: PORT is not set. Deployment stopped."
  exit 1
fi

echo "Deploying $APP_NAME on port $PORT"
EOF

save "Dev Lead" "lead@example.com" "2026-11-27T17:00:00 +0000" "Add shop app and deploy script"

sed -i 's/Deploying/Starting deployment of/' deploy.sh
save "Asha" "asha@example.com" "2026-11-28T09:15:00 +0000" "Small change"

sed -i 's/^PORT=/APP_PORT=/' app.conf
save "Ben" "ben@example.com" "2026-11-28T11:40:00 +0000" "Quick tidy up"

echo "LOG_LEVEL=info" >> app.conf
save "Chen" "chen@example.com" "2026-11-28T16:05:00 +0000" "Minor update"

echo "Practice project created in the folder shop-incident"
```

</details>

**Command:**
```bash
bash make-incident.sh
cd shop-incident
ls
```
**Sample Output:**
```text
Practice project created in the folder shop-incident
app.conf
deploy.sh
```

---

## 3. See it fail

The script `deploy.sh` reads its settings from `app.conf`. It only prints messages, so it is safe to run. Look at both files.

**Command:**
```bash
cat deploy.sh
```
**Input file** (`deploy.sh`):
```bash
#!/bin/bash
unset APP_NAME PORT
source ./app.conf

if [ -z "$PORT" ]; then
  echo "ERROR: PORT is not set. Deployment stopped."
  exit 1
fi

echo "Starting deployment of $APP_NAME on port $PORT"
```

**Command:**
```bash
cat app.conf
```
**Input file** (`app.conf`):
```text
APP_NAME=shop
APP_PORT=8080

# database
DB_HOST=db.local
DB_NAME=shop
LOG_LEVEL=info
```

Now deploy.

**Command:**
```bash
bash deploy.sh
```
**Sample Output:**
```text
ERROR: PORT is not set. Deployment stopped.
```

There it is.

> **Stop and think.** You may already have a guess. But a guess is not proof. Can you tell from these two files **what changed** since Friday, **who** changed it, or what else they changed? You can't. The files only show **how things are now**.

---

## 4. Investigate

This project is watched by **Git**. Git kept a record of each saved change. Try each step before you open its answer.

> If the output fills the screen and ends with `:` or `(END)`, press **`q`** to get back to your prompt.

### Clue 1: who touched the project, and when?

**Command:**
```bash
git log
```

<details>
<summary>Show the output</summary>

**Sample Output:**
```text
commit 1c2bfbfcecf5c9321a4494cfcfa544f8ea0d3a06
Author: Chen <chen@example.com>
Date:   Sat Nov 28 16:05:00 2026 +0000

    Minor update

commit 696b8a16cd32529f7d876f685f9b0bc7a58e4cd9
Author: Ben <ben@example.com>
Date:   Sat Nov 28 11:40:00 2026 +0000

    Quick tidy up

commit 17003760b34db2fc077bd469120a9e779ce5ff98
Author: Asha <asha@example.com>
Date:   Sat Nov 28 09:15:00 2026 +0000

    Small change

commit 1694ea84d8e457939cec3fd7f0954f28fcbaf704
Author: Dev Lead <lead@example.com>
Date:   Fri Nov 27 17:00:00 2026 +0000

    Add shop app and deploy script
```

</details>

The newest entry is at the top. Each entry is one saved change, called a **commit**. The long code after `commit` is its **ID**.

Read the three messages from Saturday. Do any of them tell you what changed? **No.** Remember how that feels when you write your own.

### Clue 2: who changed the settings file?

The error is about a setting, so ask for the history of `app.conf` only. `--oneline` prints one line per commit.

**Command:**
```bash
git log --oneline -- app.conf
```

<details>
<summary>Show the output</summary>

**Sample Output:**
```text
1c2bfbf Minor update
696b8a1 Quick tidy up
1694ea8 Add shop app and deploy script
```

The short code on each line is the start of the commit ID.

</details>

One person has dropped off the list. **Who is it, and why?** Two suspects remain.

### Clue 3: what exactly did each suspect change?

`git show` followed by an ID displays one commit. Chen made the latest change, so many people would blame Chen first. Check before you accuse anyone.

**Command:**
```bash
git show 1c2bfbf
```

<details>
<summary>Show the output</summary>

**Sample Output:**
```text
commit 1c2bfbfcecf5c9321a4494cfcfa544f8ea0d3a06
Author: Chen <chen@example.com>
Date:   Sat Nov 28 16:05:00 2026 +0000

    Minor update

diff --git a/app.conf b/app.conf
index 8e0c114..d1118a7 100644
--- a/app.conf
+++ b/app.conf
@@ -4,3 +4,4 @@ APP_PORT=8080
 # database
 DB_HOST=db.local
 DB_NAME=shop
+LOG_LEVEL=info
```

</details>

A line starting with `+` was **added**. A line starting with `-` was **removed**. Did Chen's change cause this error?

**Your turn:** show the other suspect's commit. You have everything you need.

<details>
<summary>Hint</summary>

Find the ID next to <code>Quick tidy up</code> in clue 2, and use it with <code>git show</code>.

</details>

<details>
<summary>Answer</summary>

**Command:**
```bash
git show 696b8a1
```
**Sample Output:**
```text
commit 696b8a16cd32529f7d876f685f9b0bc7a58e4cd9
Author: Ben <ben@example.com>
Date:   Sat Nov 28 11:40:00 2026 +0000

    Quick tidy up

diff --git a/app.conf b/app.conf
index adb26e3..8e0c114 100644
--- a/app.conf
+++ b/app.conf
@@ -1,5 +1,5 @@
 APP_NAME=shop
-PORT=8080
+APP_PORT=8080
 
 # database
 DB_HOST=db.local
```

Ben renamed `PORT` to `APP_PORT` in the settings file, but `deploy.sh` still looks for `PORT`.

</details>

---

## 5. Fix it without losing good work

You could open `app.conf` and type the old name back. That works here. But the history would not say that the fix **undoes Ben's commit**, and with a change spread over many files you could easily miss a line.

`git revert` creates a **new commit that does the opposite** of an old one. `--no-edit` accepts the message Git writes for you.

> Use your culprit's ID. Open this section only after you have solved clue 3.

<details>
<summary>Show the fix</summary>

**Command:**
```bash
git revert --no-edit 696b8a1
```
**Sample Output:**
```text
Auto-merging app.conf
[main 2e6c5f5] Revert "Quick tidy up"
 Date: Mon Nov 30 02:43:20 2026 +0000
 1 file changed, 1 insertion(+), 1 deletion(-)
```

Your date and the new ID `2e6c5f5` will be different.

</details>

### Prove that it works

A fix is not finished until you test it.

**Command:**
```bash
bash deploy.sh
cat app.conf
```
**Sample Output:**
```text
Starting deployment of shop on port 8080
APP_NAME=shop
PORT=8080

# database
DB_HOST=db.local
DB_NAME=shop
LOG_LEVEL=info
```

Look carefully. The deployment works, **and** Chen's `LOG_LEVEL` line is still there. Asha's new message is still there too. You removed **only** the bad change.

**Command:**
```bash
git log --oneline
```
**Sample Output:**
```text
2e6c5f5 Revert "Quick tidy up"
1c2bfbf Minor update
696b8a1 Quick tidy up
1700376 Small change
1694ea8 Add shop app and deploy script
```

Ben's commit is **still in the history**. A revert doesn't hide the mistake. It records the correction, so the next person can see both.

**Incident closed.** Your report: *"Commit `696b8a1` renamed `PORT` to `APP_PORT` without updating `deploy.sh`. I reverted it and tested the deployment."*

Notice that the report names a **change**, not a bad person. The team's next question is how to catch this sooner: a better commit message, a review before merging, or an automatic test.

---

## 6. So what is Git?

You have already used it. Now the names will make sense.

**Git** is a **version control** tool: it records changes to files over time. It was created in 2005 by Linus Torvalds, who also created Linux.

| What you saw | Its name | What it means |
|--------------|----------|---------------|
| The `shop-incident` folder with its history | **Repository**, or repo | A project that Git records. The history is in a hidden `.git` folder |
| One entry in the log | **Commit** | A saved snapshot, with author, date, message and a link to what came before |
| `1c2bfbf` | **Commit ID** | The code that identifies a commit |
| `git log` | **History** | The chain of commits |
| The `+` and `-` lines | **Diff** | What changed |

**Follow the arrows:** time moves from left to right. Red broke the app, and green fixed it.

```mermaid
flowchart LR
    A["Dev Lead<br/>app works"] --> B["Asha<br/>new message"]
    B --> C["Ben<br/>renames PORT"]
    C --> D["Chen<br/>adds log level"]
    D --> E["You<br/>revert the rename"]
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef bad fill:#E74C3C,stroke:#B03A2E,stroke-width:2px,color:#fff
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A,B,D proc
    class C bad
    class E ok
```

Two things to remember:

- Git records only what someone **commits**. It doesn't save every keystroke.
- Git doesn't tell you **which commit is wrong**. It gives you the evidence, and you do the thinking.

---

## 7. Git is not GitHub

Everything you just did happened **on your own machine**. The practice project has no GitHub account or online copy.

| | **Git** | **GitHub** |
|--|---------|------------|
| What it is | A program on your computer | A website that hosts Git repositories |
| Needs internet | No, except to share work | Yes |
| What it does | Records history, creates branches, merges | Stores a shared copy, supports reviews and automation |

**Git is the tool. GitHub is one place to share the work.**

Git is **distributed**: a normal copy of a repository, called a **clone**, includes the history as well as the latest files. That is why you can read history and commit without a network.

**Follow the arrows:** each person works on their own machine. GitHub is the meeting point.

```mermaid
flowchart LR
    A["Your laptop<br/>Git and history"] <--> H["GitHub<br/>shared copy"]
    H <--> B["Teammate laptop<br/>Git and history"]
    H --> C["CI pipeline<br/>builds and tests"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef out fill:#FD79A8,stroke:#E84393,stroke-width:2px,color:#fff
    class A,B start
    class H proc
    class C out
```

A commit stays **on your machine** until you send it somewhere. Sending it is called a **push**, covered on page [11](11-remote-repositories.md).

### Why a DevOps engineer cares

The same questions, *what changed, who changed it and when*, come up wherever files are kept in Git:

| What is kept in Git | A question its history can help answer |
|---------------------|----------------------------------------|
| Application code | Which change introduced this bug? |
| Terraform and Ansible files | When was this server setting changed? |
| Kubernetes manifests | Which commit changed the image version? |
| Pipeline files | Why did the build steps change? |

History shows changes to the **files**. A change made by hand on a server doesn't appear unless someone commits it.

---

## 8. Common mistakes at a glance

| What you thought or did | What is true |
|-------------------------|--------------|
| The latest commit must be the cause | It is only one suspect. Here, an earlier commit broke the app |
| Git and GitHub are the same | Git is a program, GitHub is a hosting website |
| A commit uploads my work | A commit saves **on your computer**. Sharing is a separate step |
| A revert deletes the old commit | The old commit stays. A revert adds a new one |
| Ran `git log` in the wrong folder | You see `not a git repository`, or another project's history. Check with `pwd` |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Version control** | Recording changes to files over time |
| **Repository** | A project plus its history |
| **Commit** | One saved snapshot |
| **Diff** | The lines that changed |
| **Revert** | A new commit that undoes an earlier one |
| **Push** | Sending your commits to another repository |

---

## 10. Your turn

1. **Write better messages.** Rewrite `Small change`, `Quick tidy up` and `Minor update` so that the team lead could have found the problem from the log. Use `git show` to see what each commit did.
2. **Find the missing suspect.** Why did Asha's commit not appear in clue 2? Prove your answer with one command.
3. **Fix it another way.** Ben had a reason: they wanted the name `APP_PORT`. What else would need to change to keep the new name?
4. **Explain it.** Tell a classmate how Git and GitHub differ, using one sentence for each.

<details>
<summary>Answers for exercises 2 and 3</summary>

**Exercise 2:** `git show 1700376` shows that Asha changed only `deploy.sh`. Clue 2 listed commits that changed `app.conf`.

**Exercise 3:** `deploy.sh` would need to read `APP_PORT` everywhere it now reads `PORT`, including the `unset` line. Both files should change **in the same commit**, and the deployment should be tested.

</details>

**Want to solve it again?** Go back to the folder that holds `make-incident.sh`. Delete only the practice project, then rebuild it. `rm -rf` deletes **permanently**, so check the name before you press Enter.

```bash
cd ..
rm -rf shop-incident
bash make-incident.sh
```

---

## 11. Quick recap

- Files show how things are **now**. Git history shows **how they got that way**.
- `git log` shows who, when and the message. `git show` shows what changed.
- `git revert` undoes one commit by adding another.
- **Test the fix.**
- Git runs on your computer. **GitHub** hosts a shared copy.

**Next page:** [02 Install and configure Git](02-install-and-configure.md). Your team lead could trust the log only if each commit had the right name on it. Next, you tell Git who **you** are.
