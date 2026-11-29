# Team Project: Feature, Conflict, Release, Hotfix

> **Before this page:** you have finished pages [01](01-what-is-git.md) to [20](20-git-in-ci-cd.md).
>
> **By the end of this page** you will have taken a change through a conflict, a review and a release, then shipped an urgent hotfix. A script checks your result.

---

## 1. How to play

You are joining a team. A folder on your machine plays the shared server, and a script plays your teammate. **No account or network is needed.**

For each task, **try it yourself first**. Open the solution only when you are stuck, or to compare. Your commit IDs and dates will differ.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Build a<br/>feature"] --> B["Solve a<br/>conflict"]
    B --> C["Answer a<br/>review"]
    C --> D["Merge and<br/>release v1.1.0"]
    D --> E["Hotfix<br/>v1.1.1"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C,D info
    class E ok
```

### Team rules

- `main` is the shared branch. New work goes on its own branch.
- Releases are **annotated tags**.
- A hotfix contains **only** the fix.

---

## 2. Set up

Start in an **empty** practice folder.

Let's say we have this file `make-team.sh`:

**Input file** (`make-team.sh`):
```bash
#!/bin/bash
# Creates: server.git (shared), me (your clone), teammate (their clone)
set -e
git init -q --bare server.git
git -C server.git symbolic-ref HEAD refs/heads/main

git clone -q server.git teammate 2>/dev/null
cd teammate
git config user.name "Asha Ops"
git config user.email "asha@example.com"
git switch -qc main 2>/dev/null || true
printf 'APP_NAME=shop\nPORT=8080\nTIMEOUT=30\n' > app.conf
git add app.conf
git commit -qm "Add app config"
git tag -a v1.0.0 -m "Release 1.0.0"
git push -q -u origin main
git push -q origin v1.0.0
cd ..

git clone -q server.git me
echo "Ready. Your clone is in the folder: me"
```

Let's say we have this file `teammate-timeout.sh`:

**Input file** (`teammate-timeout.sh`):
```bash
#!/bin/bash
# Your teammate changes the timeout and pushes to main
set -e
cd teammate
git pull -q --ff-only
sed -i 's/^TIMEOUT=.*/TIMEOUT=45/' app.conf
git commit -qam "Raise timeout for slow database"
git push -q
echo "Asha pushed a change to main"
```

Let's say we have this file `teammate-metrics.sh`:

**Input file** (`teammate-metrics.sh`):
```bash
#!/bin/bash
# Your teammate pushes unfinished work to main
set -e
cd teammate
git pull -q --ff-only
echo "METRICS=unfinished" > metrics.conf
git add metrics.conf
git commit -qm "Start metrics, not ready"
git push -q
echo "Asha pushed unfinished work to main"
```

**Command:**
```bash
bash make-team.sh
cd me
git log --oneline
```
**Sample Output:**
```text
Ready. Your clone is in the folder: me
1199775 (HEAD -> main, tag: v1.0.0, origin/main, origin/HEAD) Add app config
```

> The scripts give your teammate their own name. In `me`, your usual identity from page [02](02-install-and-configure.md) is used.

---

## 3. Task 1: build the feature

**Goal:** on a branch named `feature/health-check`, add a script `health.sh` that calls the app, and raise `TIMEOUT` to `60`. Commit both.

<details>
<summary>Show the solution</summary>

**Command:**
```bash
git switch -c feature/health-check
```
**Sample Output:**
```text
Switched to a new branch 'feature/health-check'
```

Let's say we have this file `health.sh`:

**Input file** (`health.sh`):
```bash
#!/bin/bash
curl -fsS http://localhost:9090/health
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=8080
TIMEOUT=60
```

**Command:**
```bash
git add health.sh app.conf
git commit -m "Add health check and raise timeout"
```
**Sample Output:**
```text
[feature/health-check deae1c5] Add health check and raise timeout
 2 files changed, 3 insertions(+), 1 deletion(-)
 create mode 100644 health.sh
```

</details>

---

## 4. Task 2: the conflict

While you worked, your teammate pushed to `main`. **Run this now:**

**Command:**
```bash
cd ..
bash teammate-timeout.sh
cd me
```
**Sample Output:**
```text
Asha pushed a change to main
```

**Goal:** put your branch on top of the newest `main`. The team agrees the timeout should be `60`.

<details>
<summary>Hint</summary>

Fetch first. Then rebase onto <code>origin/main</code>. Page <a href="14-rebase.md">14</a> and page <a href="10-merge-conflicts.md">10</a> help.

</details>

<details>
<summary>Show the solution</summary>

**Command:**
```bash
git fetch -q
git rebase origin/main
```
**Sample Output:**
```text
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
error: could not apply deae1c5... Add health check and raise timeout
hint: Resolve all conflicts manually, mark them as resolved with
hint: "git add/rm <conflicted_files>", then run "git rebase --continue".
hint: You can instead skip this commit: run "git rebase --skip".
hint: To abort and get back to the state before "git rebase", run "git rebase --abort".
Could not apply deae1c5... Add health check and raise timeout
```

**Command:**
```bash
cat app.conf
```
**Sample Output:**
```text
APP_NAME=shop
PORT=8080
<<<<<<< HEAD
TIMEOUT=45
=======
TIMEOUT=60
>>>>>>> deae1c5 (Add health check and raise timeout)
```

In a **rebase**, the top part is the branch you are rebasing **onto**, here the teammate's `45`. The bottom part is **your** commit, `60`. Edit the file to the agreed value and remove all three marker lines.

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
APP_NAME=shop
PORT=8080
TIMEOUT=60
```

`GIT_EDITOR=true` accepts the existing commit message without opening an editor.

**Command:**
```bash
git add app.conf
GIT_EDITOR=true git rebase --continue
git log --oneline -3
```
**Sample Output:**
```text
[detached HEAD ea96636] Add health check and raise timeout
 2 files changed, 3 insertions(+), 1 deletion(-)
 create mode 100644 health.sh
Successfully rebased and updated refs/heads/feature/health-check.
ea96636 (HEAD -> feature/health-check) Add health check and raise timeout
8c95954 (origin/main, origin/HEAD) Raise timeout for slow database
1199775 (tag: v1.0.0, main) Add app config
```

</details>

---

## 5. Task 3: publish your branch

**Goal:** push the branch and set its upstream.

<details>
<summary>Show the solution</summary>

**Command:**
```bash
git push -u origin feature/health-check
```
**Sample Output:**
```text
To /home/devops/practice/server.git
 * [new branch]      feature/health-check -> feature/health-check
Branch 'feature/health-check' set up to track remote branch 'feature/health-check' from 'origin'.
```

</details>

On GitHub you would now open a [pull request](13-pull-requests.md).

---

## 6. Task 4: answer the review

The reviewer writes: *"The health check can hang forever. Add `--max-time 5`."*

**Goal:** fix it so the branch still has **one tidy commit**, and update the pushed branch **safely**.

<details>
<summary>Hint</summary>

<code>git commit --fixup=HEAD</code>, then an interactive rebase with <code>--autosquash</code>. A rewritten branch needs <code>--force-with-lease</code>. It is acceptable here because this branch is yours alone.

</details>

<details>
<summary>Show the solution</summary>

Let's say we have this file `health.sh`:

**Input file** (`health.sh`):
```bash
#!/bin/bash
curl -fsS --max-time 5 http://localhost:9090/health
```

`GIT_SEQUENCE_EDITOR=true` accepts the prepared rebase list without opening an editor.

**Command:**
```bash
git commit -qa --fixup=HEAD
GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash origin/main
git log --oneline origin/main..HEAD
git push --force-with-lease
```
**Sample Output:**
```text
Successfully rebased and updated refs/heads/feature/health-check.
6b5c7c3 (HEAD -> feature/health-check) Add health check and raise timeout
To /home/devops/practice/server.git
 + ea96636...6b5c7c3 feature/health-check -> feature/health-check (forced update)
```

</details>

---

## 7. Task 5: merge and release

**Goal:** merge your branch into `main` with a **merge commit**, push, delete the feature branch in both places, then release **`v1.1.0`**.

(With a pull request, you would merge on GitHub and then update your local `main`.)

<details>
<summary>Show the solution</summary>

**Command:**
```bash
git switch -q main
git pull -q --ff-only
git merge --no-ff -m "Merge feature/health-check" feature/health-check
git push -q
git branch -d feature/health-check
git push origin --delete feature/health-check
```
**Sample Output:**
```text
Merge made by the 'ort' strategy.
 app.conf  | 2 +-
 health.sh | 2 ++
 2 files changed, 3 insertions(+), 1 deletion(-)
 create mode 100644 health.sh
Deleted branch feature/health-check (was 6b5c7c3).
To /home/devops/practice/server.git
 - [deleted]         feature/health-check
```

**Command:**
```bash
git tag -a v1.1.0 -m "Release 1.1.0"
git push origin v1.1.0
```
**Sample Output:**
```text
To /home/devops/practice/server.git
 * [new tag]         v1.1.0 -> v1.1.0
```

</details>

---

## 8. Task 6: the hotfix

Your teammate has started new work on `main`. **Run this now:**

**Command:**
```bash
cd ..
bash teammate-metrics.sh
cd me
git pull -q --ff-only
```
**Sample Output:**
```text
Asha pushed unfinished work to main
```

Then an alert arrives: *"The health check in production fails. It calls port 9090, but the app listens on 8080."*

**Goal:**
1. Make a branch `hotfix/health-port` from **what is in production**.
2. Make `health.sh` use the `PORT` value from `app.conf`.
3. Release **`v1.1.1`** with **no** metrics work in it.
4. Bring the fix back into `main`, and push everything.

<details>
<summary>Hint</summary>

Production runs the tag <code>v1.1.0</code>. A branch can start at a tag.

</details>

<details>
<summary>Show the solution</summary>

**Command:**
```bash
git switch -c hotfix/health-port v1.1.0
ls
```
**Sample Output:**
```text
Switched to a new branch 'hotfix/health-port'
app.conf
health.sh
```

`metrics.conf` is not here.

Let's say we have this file `health.sh`:

**Input file** (`health.sh`):
```bash
#!/bin/bash
source "$(dirname "$0")/app.conf"
curl -fsS --max-time 5 "http://localhost:${PORT}/health"
```

**Command:**
```bash
git commit -qam "Fix health check port"
git tag -a v1.1.1 -m "Hotfix: health check port"
git push -q origin v1.1.1
```

**Command:**
```bash
git switch -q main
git merge --no-ff -m "Merge hotfix/health-port" hotfix/health-port
git push -q
git branch -d hotfix/health-port
```
**Sample Output:**
```text
Merge made by the 'ort' strategy.
 health.sh | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)
Deleted branch hotfix/health-port (was e077bbd).
```

</details>

---

## 9. Check your work

Save this script in the folder **above** `me`. It reads from your clone and from the practice server. It checks the **result**, so a different set of commands can pass too.

Let's say we have this file `../check.sh`:

**Input file** (`../check.sh`):
```bash
#!/bin/bash
# Run inside the folder "me"
fail=0
check() {  # check "description" command...
  local text=$1
  shift
  if "$@" >/dev/null 2>&1; then echo "PASS  $text"; else echo "FAIL  $text"; fail=1; fi
}
not() { ! "$@"; }

git fetch -q --prune --tags
check "v1.1.0 is an annotated tag"        test "$(git cat-file -t v1.1.0 2>/dev/null)" = tag
check "v1.1.1 is on the server"           git ls-remote --exit-code origin refs/tags/v1.1.1
check "timeout is 60 in v1.1.0"           git grep -q '^TIMEOUT=60$' v1.1.0 -- app.conf
check "health check has a time limit"     git grep -q -e "--max-time 5" v1.1.1 -- health.sh
check "hotfix uses the PORT setting"      git grep -qF '${PORT}' v1.1.1 -- health.sh
check "hotfix has no metrics work"        not git cat-file -e v1.1.1:metrics.conf
check "main on the server has the hotfix" git merge-base --is-ancestor v1.1.1 origin/main
check "feature branch removed on server"  not git rev-parse --verify origin/feature/health-check
exit $fail
```

**Command:**
```bash
bash ../check.sh
```
**Sample Output:**
```text
PASS  v1.1.0 is an annotated tag
PASS  v1.1.1 is on the server
PASS  timeout is 60 in v1.1.0
PASS  health check has a time limit
PASS  hotfix uses the PORT setting
PASS  hotfix has no metrics work
PASS  main on the server has the hotfix
PASS  feature branch removed on server
```

**All PASS?** You have done the full cycle. If a line fails, read its description, inspect with `git log --oneline --graph --all`, and fix it.

**Command:**
```bash
git log --oneline --graph
```
**Sample Output:**
```text
*   3fc440a (HEAD -> main, origin/main, origin/HEAD) Merge hotfix/health-port
|\  
| * e077bbd (tag: v1.1.1) Fix health check port
* | 0e64e23 Start metrics, not ready
|/  
*   ef530d0 (tag: v1.1.0) Merge feature/health-check
|\  
| * 6b5c7c3 Add health check and raise timeout
|/  
* 8c95954 Raise timeout for slow database
* 1199775 (tag: v1.0.0) Add app config
```

---

## 10. Think about it

1. Why did the hotfix start at `v1.1.0` and not at `main`?
2. Why was force-pushing acceptable in Task 4, and why would it not be on `main`?
3. Which of today's mistakes could a hook or CI check have caught earlier?

<details>
<summary>Answers</summary>

1. `main` already had unfinished metrics work.
2. Only you used that branch. Others build on `main`, so rewriting it would disrupt them.
3. For example: a check that rejects a health check without a time limit, or a test that runs the app and the health check together. Syntax checks alone would not find the wrong port.
</details>

**Play again:** go to the folder that holds `make-team.sh`. `rm -rf` deletes **permanently**, so check the names first.

```bash
cd ..
rm -rf server.git me teammate
```

**Next page:** [24 How Git works inside](24-how-git-works-inside.md)
