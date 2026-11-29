# Recovery and Debugging

> **Before this page:** you have finished page [16](16-tags-and-releases.md). You are on `main` in `deploy-app` with a clean tree.
>
> **By the end of this page** you can bring back "lost" commits, and find the commit that introduced a bug.

---

## 1. Start with a problem: "I just deleted my work!"

A hard reset or a deleted branch seems to erase commits. Usually the commits still exist. Only the **name** pointing to them is gone. Git keeps a private diary of where `HEAD` has been: the **reflog**.

---

## 2. The big idea: the diary

**Follow the arrows:** if you can find the old commit in the reflog, you can give it a name again.

```mermaid
flowchart LR
    A["Commit seems lost"] --> B["git reflog<br/>find its ID"]
    B --> C["git branch name ID<br/>or git reset"]
    C --> D["Work recovered"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A start
    class B,C proc
    class D ok
```

| The reflog can help with | It cannot help with |
|--------------------------|---------------------|
| Commits lost by reset, rebase, amend or branch deletion | Changes you **never committed or stashed** |
| Your **local** repository | Another person's clone or a fresh clone |
| Recent history | Entries that have **expired**. By default, unreachable ones can be removed after about 30 days, others after about 90 |

---

## 3. Recover from a hard reset

**Command:**
```bash
git log --oneline -3
```
**Sample Output:**
```text
5b7f274 (HEAD -> main, tag: v1.1.0, origin/main) Add metrics2
3dde702 (tag: v1.0.0) Timeout 90
6760736 Start new feature
```

Now the "accident". Check that `git status` is clean first.

**Command:**
```bash
git reset --hard HEAD~2
git log --oneline -2
```
**Sample Output:**
```text
HEAD is now at 6760736 Start new feature
6760736 (HEAD -> main) Start new feature
523b2be Fix health check hang
```

Two commits are gone from the log. Read the diary:

**Command:**
```bash
git reflog -5
```
**Sample Output:**
```text
6760736 (HEAD -> main) HEAD@{0}: reset: moving to HEAD~2
5b7f274 (tag: v1.1.0, origin/main) HEAD@{1}: checkout: moving from hotfix/1.0.1 to main
3dde702 (tag: v1.0.0) HEAD@{2}: checkout: moving from 3dde70241e49a4b3ad54759eab1274fbbf13353d to hotfix/1.0.1
3dde702 (tag: v1.0.0) HEAD@{3}: checkout: moving from main to v1.0.0
5b7f274 (tag: v1.1.0, origin/main) HEAD@{4}: commit: Add metrics2
```

| Part | Meaning |
|------|---------|
| `5b7f274` | Where `HEAD` was after that step |
| `HEAD@{1}` | One step ago in the diary. **Not** the same as `HEAD~1` |
| `reset: moving to HEAD~2` | What happened |

**Command:**
```bash
git reset --hard HEAD@{1}
git log --oneline -3
```
**Sample Output:**
```text
HEAD is now at 5b7f274 Add metrics2
5b7f274 (HEAD -> main, tag: v1.1.0, origin/main) Add metrics2
3dde702 (tag: v1.0.0) Timeout 90
6760736 Start new feature
```

Recovered. The numbers shift with every new action, so **copy the commit ID** if you are going to run other commands first. In PowerShell, quote `"HEAD@{1}"`.

---

## 4. Recover a deleted branch

Create a branch with one commit, then delete it.

```bash
git switch -qc feature/lost
```
**Input file** (`lost.txt`):
```text
lost
```
```bash
git add lost.txt
git commit -qm "Important work"
git switch -q main
```

**Command:**
```bash
git branch -D feature/lost
git reflog -3
```
**Sample Output:**
```text
Deleted branch feature/lost (was 9b0b48b).
5b7f274 (HEAD -> main, tag: v1.1.0, origin/main) HEAD@{0}: checkout: moving from feature/lost to main
9b0b48b HEAD@{1}: commit: Important work
5b7f274 (HEAD -> main, tag: v1.1.0, origin/main) HEAD@{2}: checkout: moving from main to feature/lost
```

The safest recovery is to make a **new branch** at that commit. It changes nothing else.

**Command:**
```bash
git branch rescued HEAD@{1}
git log --oneline -1 rescued
```
**Sample Output:**
```text
9b0b48b (rescued) Important work
```

The delete message also showed the ID. Remove the practice branch with `git branch -qD rescued`.

### Last resort: `git fsck`

If the reflog does not help, `fsck` can list objects that nothing points to:

**Command:**
```bash
git fsck --no-reflogs --lost-found
```
**Sample Output** (the first four lines of a much longer list):
```text
dangling blob 12905fcb628953321dd473732e05d11c456eb6e8
dangling commit 17101a6bb285b88fde73c4e697aa021466467ea8
dangling tree 2b1e2088a784e434b7d083efffea2be0194d8581
dangling commit 44a6201aa683835b39fb97b6bc2b9140d8370c1f
```

Inspect a candidate with `git show <id>`. `--lost-found` also writes references to these objects under `.git/lost-found`. Content that was `git add`ed but never committed may appear as a **blob**, without its file name.

---

## 5. `git bisect`: find the commit that broke it

Eight commits ago the app used port `8080`. Today it uses `80`. Which commit did it? **Bisect** uses binary search: test the middle, throw away half, repeat.

**Follow the arrows:** each answer cuts the remaining range roughly in half.

```mermaid
flowchart TD
    A["Mark a bad commit<br/>and a good one"] --> B["Git checks out<br/>the middle"]
    B --> C{"Does it work?"}
    C -- Yes --> D["git bisect good"]
    C -- No --> E["git bisect bad"]
    D --> F{"One commit left?"}
    E --> F
    F -- No --> B
    F -- Yes --> G["First bad commit found"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef dec fill:#FFC312,stroke:#E1A100,stroke-width:2px,color:#222
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A start
    class B,D,E proc
    class C,F dec
    class G ok
```

### Build a small history with a hidden bug

Leave `deploy-app` (`cd ..`) and create a practice repository. Let's say we have this script `make-history.sh`. It makes eight commits, and one of them breaks the port.

**Input file** (`make-history.sh`, in your practice folder):
```bash
#!/bin/bash
set -e
mkdir bisect-demo
cd bisect-demo
git init -q
printf '#!/bin/bash\necho 8080\n' > port.sh
chmod +x port.sh
git add port.sh
git commit -qm "v1 add port script"
git tag good-start
for i in 2 3 4 5 6 7 8; do
  echo "note $i" >> notes.txt
  if [ "$i" = 5 ]; then sed -i 's/echo 8080/echo 80/' port.sh; fi
  git add -A
  git commit -qm "change $i"
done
```

**Command:**
```bash
bash make-history.sh
cd bisect-demo
git log --oneline
./port.sh
```
**Sample Output:**
```text
54497a0 (HEAD -> main) change 8
bba8204 change 7
dc5ed8c change 6
12df4e2 change 5
d294624 change 4
fab75fe change 3
3130152 change 2
b3d962c (tag: good-start) v1 add port script
80
```

### Search by hand

**Command:**
```bash
git bisect start
git bisect bad HEAD
git bisect good good-start
```
**Sample Output:**
```text
Bisecting: 3 revisions left to test after this (roughly 2 steps)
[d294624d00078ff3a02a7b27a827d77769e79985] change 4
```

Git checked out `change 4`. **Test it**, then report.

**Command:**
```bash
./port.sh
git bisect good
```
**Sample Output:**
```text
8080
Bisecting: 1 revision left to test after this (roughly 1 step)
[dc5ed8cca4ee0756f024be8aad8da9eb58de240f] change 6
```

**Command:**
```bash
./port.sh
git bisect bad
```
**Sample Output:**
```text
80
Bisecting: 0 revisions left to test after this (roughly 0 steps)
[12df4e28ab3634470302ebc851fc7bfd11509961] change 5
```

**Command:**
```bash
./port.sh
git bisect bad
```
**Sample Output:**
```text
80
12df4e28ab3634470302ebc851fc7bfd11509961 is the first bad commit
commit 12df4e28ab3634470302ebc851fc7bfd11509961
Author: Dev Student <dev@example.com>
Date:   Thu Dec 3 07:23:20 2026 +0000

    change 5

 notes.txt | 1 +
 port.sh   | 2 +-
 2 files changed, 2 insertions(+), 1 deletion(-)
```

Three tests found it among seven suspects. With about 1000 commits, you would need only about ten.

`git bisect log` shows your answers, so you can check them or share them. **Always finish** with reset, which returns you to where you started:

**Command:**
```bash
git bisect reset
```
**Sample Output:**
```text
Previous HEAD position was 12df4e2 change 5
Switched to branch 'main'
```

### Let a script do the testing

The script's **exit code** is the answer: `0` is good, `1` to `127` except `125` is bad, and `125` means "cannot test, skip". Keep the script **outside** the repository so that checking out old commits does not change it.

**Input file** (`../test-port.sh`, made executable with `chmod +x`):
```bash
#!/bin/bash
[ "$(./port.sh)" = "8080" ]
```

**Command:**
```bash
git bisect start HEAD good-start
git bisect run ../test-port.sh
```
**Sample Output:**
```text
Bisecting: 3 revisions left to test after this (roughly 2 steps)
[d294624d00078ff3a02a7b27a827d77769e79985] change 4
running  '../test-port.sh'
Bisecting: 1 revision left to test after this (roughly 1 step)
[dc5ed8cca4ee0756f024be8aad8da9eb58de240f] change 6
running  '../test-port.sh'
Bisecting: 0 revisions left to test after this (roughly 0 steps)
[12df4e28ab3634470302ebc851fc7bfd11509961] change 5
running  '../test-port.sh'
12df4e28ab3634470302ebc851fc7bfd11509961 is the first bad commit
commit 12df4e28ab3634470302ebc851fc7bfd11509961
Author: Dev Student <dev@example.com>
Date:   Thu Dec 3 07:23:20 2026 +0000

    change 5

 notes.txt | 1 +
 port.sh   | 2 +-
 2 files changed, 2 insertions(+), 1 deletion(-)
bisect found first bad commit
```

Run `git bisect reset`, then `cd ../deploy-app`.

---

## 6. More debugging tools

| Question | Command |
|----------|---------|
| Who last changed this line? | `git blame file` (page [05](05-history-and-changes.md)) |
| When did this text appear or vanish? | `git log -S "text"` |
| How did one function change? | `git log -L :function_name:file` |
| Where does this text appear in tracked files? | `git grep -n "text"` |
| Is this fix in that release? | `git tag --contains <id>` |
| Which branches contain this commit? | `git branch -a --contains <id>` |

---

## 7. DevOps use cases

- **A pipeline started failing "somewhere this week":** use `git bisect run` with the failing test. The build must be able to run on old commits; return `125` for those that cannot be built.
- **Which releases have the security fix?** `git tag --contains <fix-id>`. A cherry-picked fix has a **different ID**, so also search the messages: `git log --all --grep="cherry picked from commit <full-id>"`.
- **A force-push removed commits:** any clone that still has them can push them back to a **new branch** for review.

---

## 8. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Panicked and re-cloned | The local reflog is gone with the old folder | Keep the folder, use `reflog` |
| Mixed up `HEAD~1` and `HEAD@{1}` | You go to the wrong commit | `~` follows parents, `@{ }` follows your diary |
| Forgot `bisect reset` | You stay on an old commit | `git bisect reset` |
| Marked one bisect answer wrongly | Bisect blames the wrong commit | `git bisect reset` and start again |
| Expected to recover never-added edits | Git never had them | Commit or stash early |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Reflog** | Your local diary of where `HEAD` and branches were |
| **Dangling** | An object that nothing points to |
| **Bisect** | Binary search through commits |
| **First bad commit** | Where the problem begins |

---

## 10. Try it yourself

1. In a practice repo, delete a branch and recover it.
2. Run the bisect demo again, changing which commit breaks the port.
3. Why should the bisect test script live outside the repository?

---

## 11. Quick recap

- "Lost" commits can usually be found with **`git reflog`**. Never-committed edits usually cannot.
- Recover by creating a **new branch** at the old ID.
- **`git bisect`** finds the commit that introduced a bug, and `bisect run` automates it.

**You have finished pages 01 to 17.** Keep the [cheat sheet](cheatsheet.md) close, and return to the [series index](README.md). Later pages in this series will cover branching strategies, hooks, Git in CI/CD and more.
