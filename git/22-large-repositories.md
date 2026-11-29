# Large Repositories

> **Before this page:** you can clone, commit and push (page [11](11-remote-repositories.md)).
>
> **By the end of this page** you know what makes a repository slow, and when to use worktrees, sparse checkout, submodules and Git LFS.

---

## 1. Start with a problem: the clone that takes forever

A new teammate clones your project and waits and waits. Somebody once committed a large file. It was deleted later, but **every full clone still downloads it**, because it is part of history.

Four tools solve four **different** problems.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    Q1["Need two branches<br/>open at once?"] --> A1["git worktree"]
    Q2["Need only some<br/>folders?"] --> A2["sparse checkout"]
    Q3["Need another<br/>repository inside?"] --> A3["submodule"]
    Q4["Need to store<br/>large files?"] --> A4["Git LFS"]
    classDef ask fill:#FCF3CF,stroke:#B7950B,color:#000
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class Q1,Q2,Q3,Q4 ask
    class A1,A2,A3,A4 info
```

---

## 2. Find what takes the space

Work in an empty practice folder. We add a 2 MB file of random data, then delete it.

**Command:**
```bash
git init -q big-demo
cd big-demo
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
PORT=8080
```

**Command:**
```bash
git add app.conf
git commit -qm "Add config"
head -c 2000000 /dev/urandom > dump.bin
git add dump.bin
git commit -qm "Add database dump by mistake"
git rm -q dump.bin
git commit -qm "Remove dump"
ls
```
**Sample Output:**
```text
app.conf
```

The file is gone from the folder. Measure the repository. `git gc` first packs the data, and `-H` prints sizes in readable units.

**Command:**
```bash
git gc -q
git count-objects -vH
```
**Sample Output:**
```text
count: 0
size: 0 bytes
in-pack: 7
packs: 1
size-pack: 1.91 MiB
prune-packable: 0
garbage: 0
size-garbage: 0 bytes
```

`size-pack` is still about the size of the deleted file. Find the largest files **anywhere in the history that branches and tags can reach**:

Let's say we have this file `largest.sh`:

**Input file** (`largest.sh`):
```bash
#!/bin/bash
# size in bytes and path of the 5 largest files in history
git rev-list --objects --all |
  git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' |
  awk '$1 == "blob" { print $2, $3 }' |
  sort -rn |
  head -n 5
```

**Command:**
```bash
bash largest.sh
rm largest.sh
```
**Sample Output:**
```text
2000000 dump.bin
10 app.conf
```

A **blob** is how Git stores a file's contents (page [24](24-how-git-works-inside.md)). The script is for paths without spaces.

Removing such a file for real means rewriting history, with the same team steps as [Case B on page 21](21-leaked-secrets.md#7-case-b-it-was-pushed-or-it-is-older). The cheapest fix is **not committing it**: use `.gitignore` and a size check in a [hook](19-hooks.md) and in CI.

---

## 3. `git worktree`: two branches, two folders

You are in the middle of a feature and must check something on `main`. Instead of stashing, open `main` or a new branch in **another folder** that shares the same repository.

**Command:**
```bash
cd ..
git init -q wt-demo
cd wt-demo
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
PORT=8080
```

**Command:**
```bash
git add app.conf
git commit -qm "Add config"
git switch -qc feature/login
git worktree add -b hotfix/port ../wt-hotfix main
git worktree list
```
**Sample Output:**
```text
Preparing worktree (new branch 'hotfix/port')
HEAD is now at 5e16842 Add config
/home/devops/practice/wt-demo    5e16842 [feature/login]
/home/devops/practice/wt-hotfix  5e16842 [hotfix/port]
```

`../wt-hotfix` is a normal folder on the new branch `hotfix/port`. Your first folder stays on `feature/login`.

**Command:**
```bash
cd ../wt-hotfix
git branch --show-current
cat app.conf
cd ../wt-demo
git branch --show-current
```
**Sample Output:**
```text
hotfix/port
PORT=8080
feature/login
```

Git does not let two worktrees check out the same branch:

**Command:**
```bash
git switch hotfix/port
```
**Sample Output:**
```text
fatal: 'hotfix/port' is already checked out at '/home/devops/practice/wt-hotfix'
```

When you finish, remove the extra folder. Git refuses if it has uncommitted changes.

**Command:**
```bash
git worktree remove ../wt-hotfix
git worktree list
```
**Sample Output:**
```text
/home/devops/practice/wt-demo  5e16842 [feature/login]
```

The branch and its commits remain.

---

## 4. Sparse checkout: only some folders

A **monorepo** keeps many projects in one repository. **Sparse checkout** puts only chosen folders in your working tree.

**Command:**
```bash
cd ..
git init -q mono
cd mono
mkdir api web docs
```

Let's say we have this file `api/api.conf`:

**Input file** (`api/api.conf`):
```text
API=1
```

Let's say we have this file `web/web.conf`:

**Input file** (`web/web.conf`):
```text
WEB=1
```

Let's say we have this file `docs/guide.txt`:

**Input file** (`docs/guide.txt`):
```text
guide
```

Let's say we have this file `README.txt`:

**Input file** (`README.txt`):
```text
monorepo
```

**Command:**
```bash
git add .
git commit -qm "Add three projects"
cd ..
git clone -q mono mono-api
cd mono-api
ls
```
**Sample Output:**
```text
README.txt
api
docs
web
```

**Command:**
```bash
git sparse-checkout init --cone
git sparse-checkout set api
ls
```
**Sample Output:**
```text
README.txt
api
```

`web` and `docs` are hidden. Files in the top folder stay. Nothing was deleted from the repository.

**Command:**
```bash
git sparse-checkout list
git sparse-checkout disable
ls
```
**Sample Output:**
```text
api
README.txt
api
docs
web
```

> These are the commands for the Git version used here (2.34). Newer versions can differ slightly. See `git help sparse-checkout`.

Sparse checkout alone does **not** make the download smaller. For that, Git has **partial clone**, such as `git clone --filter=blob:none <url>`, which fetches file contents when needed. The server must support it. (**Not run** here.)

---

## 5. Submodules: a repository inside a repository

A **submodule** records **one exact commit** of another repository at a chosen folder. Teams use it to share a library of scripts.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Your repository<br/>stores a commit ID"] -- "points to" --> B["One commit in the<br/>library repository"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class A,B info
```

First create the "library".

**Command:**
```bash
cd ..
git init -q scripts-lib
cd scripts-lib
```

Let's say we have this file `log.sh`:

**Input file** (`log.sh`):
```bash
#!/bin/bash
echo "log: $1"
```

**Command:**
```bash
git add log.sh
git commit -qm "Add log script"
cd ..
git init -q platform
cd platform
```

> Our library is a **local folder**. Git blocks local-folder submodules by default for safety, so the practice command allows it **for this one command** with `-c protocol.file.allow=always`. You do not need that with a normal HTTPS or SSH address. Do not set it permanently.

**Command:**
```bash
git -c protocol.file.allow=always submodule add ../scripts-lib lib
git status --short
cat .gitmodules
```
**Sample Output:**
```text
Cloning into '/home/devops/practice/platform/lib'...
done.
A  .gitmodules
A  lib
[submodule "lib"]
	path = lib
	url = ../scripts-lib
```

**Command:**
```bash
git commit -qm "Add scripts library as a submodule"
git ls-tree HEAD
```
**Sample Output:**
```text
100644 blob 1960af28017ccebcb6f229308431fcd2a18cccbf	.gitmodules
160000 commit 0fcf4cb10c81a7d95396f505e8ac3d3ffe22c5ff	lib
```

The `160000 commit` line is the submodule: your repository stores only that **commit ID**, not the library's files.

### The surprise after cloning

**Command:**
```bash
cd ..
git clone -q platform platform-copy
cd platform-copy
ls lib
git submodule status
```
**Sample Output:**
```text
-0fcf4cb10c81a7d95396f505e8ac3d3ffe22c5ff lib
```

The folder `lib` is **empty**, and the `-` at the start of the status line means "not set up". Fetch it:

**Command:**
```bash
git -c protocol.file.allow=always submodule update --init
ls lib
```
**Sample Output:**
```text
Submodule 'lib' (/home/devops/practice/scripts-lib) registered for path 'lib'
Cloning into '/home/devops/practice/platform-copy/lib'...
done.
Submodule path 'lib': checked out '0fcf4cb10c81a7d95396f505e8ac3d3ffe22c5ff'
log.sh
```

With a real remote, `git clone --recurse-submodules <url>` does both steps.

| Task | Command |
|------|---------|
| Match submodules to what this commit records | `git submodule update --init --recursive` |
| Move a submodule to a newer commit | Check out that commit inside it, then `git add lib` and commit in the outer repository |

> A package manager is often simpler than a submodule for shared code. Add submodules only when you need an exact commit of another repository.

---

## 6. Git LFS: large files that must be versioned

**Git Large File Storage** is an add-on. Git keeps a small **pointer** file in history, and the large content is stored separately.

> **Not run.** Git LFS was not installed in the test environment.

```bash
git lfs install                 # set up LFS for your user
git lfs track "*.psd"           # writes a rule to .gitattributes
git add .gitattributes
git add design.psd
git commit -m "Add design file with LFS"
git lfs ls-files                # list files stored with LFS
```

- Everyone who works with those files needs Git LFS, including CI runners.
- `track` affects files you add **from now on**. It does not move files already in history.
- Hosting services limit LFS storage and downloads. Check the current limits for your plan.

For build outputs, backups and database dumps, an **artefact store** or object storage is usually a better home than any Git repository.

---

## 7. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Deleted a large file and expected a smaller clone | History still holds it | Rewrite history as a team, or accept it |
| Cloned a project with submodules and found empty folders | The build fails | `git submodule update --init --recursive` |
| Committed inside a submodule but never pushed it | Others cannot fetch that commit | Push the submodule **first** |
| Deleted a worktree folder by hand | Git still lists it | `git worktree prune` |
| Used Git LFS on one machine only | Others see small pointer files | Install LFS everywhere it is needed |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Monorepo** | Many projects in one repository |
| **Worktree** | An extra working folder for one repository |
| **Sparse checkout** | Only some folders in your working tree |
| **Submodule** | A link to one commit of another repository |
| **LFS** | Large files stored outside normal history |

---

## 9. Try it yourself

1. In `wt-demo`, add a worktree, make an uncommitted change in it, then try to remove it. Read the message.
2. In `mono-api`, show only `web` and `docs`.
3. A repository is 3 GB, but its files are only 20 MB. What would you check first?

<details>
<summary>Answer for exercise 3</summary>

Large files in the **history**. Use `git count-objects -vH`, then list the largest blobs.
</details>

---

## 10. Quick recap

- Deleted files **stay in history** and still cost space.
- **Worktree:** several branches open at once.
- **Sparse checkout:** fewer files in your folder.
- **Submodule:** an exact commit of another repository.
- **LFS:** large files you really need to version.

**Next page:** [23 Team project](23-team-project.md)
