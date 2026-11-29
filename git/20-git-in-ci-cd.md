# Git in CI/CD

> **Before this page:** you know branches, remotes, merges and tags (pages [08](08-branches.md) to [16](16-tags-and-releases.md)).
>
> **By the end of this page** a pipeline script of yours can say which commit it is building, what changed, and whether it is safe to release.

---

## 1. Start with a problem: it works on your laptop

Your pipeline passes on your machine and fails on the build server:

```text
fatal: No names found, cannot describe anything.
```

Same project, same commit. The difference is **how much of Git the build server downloaded**. To fix problems like this, you need to know what a pipeline asks Git.

---

## 2. The big idea: what a pipeline does with Git

A **CI/CD pipeline** is a series of automatic steps that build, test and release your code. A temporary machine, often called a **runner**, gets a copy of the repository and runs them.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Push<br/>or tag"] --> B["Runner fetches<br/>the commit"]
    B --> C["Ask Git: which<br/>version and changes?"]
    C --> D["Build, test<br/>and release"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C info
    class D ok
```

---

## 3. Build the practice project

Work in an empty practice folder. The script below creates a **practice server** (`server.git`) and your clone of it (`work`). It has two parts of an application, a release tag and a feature branch.

Let's say we have this file `make-project.sh`:

**Input file** (`make-project.sh`):
```bash
#!/bin/bash
set -e
git init -q --bare server.git
git clone -q server.git work 2>/dev/null
cd work
git switch -qc main 2>/dev/null || true

mkdir api web
echo "PORT=8080" > api/api.conf
echo "TITLE=Shop" > web/web.conf
git add .
git commit -qm "Add api and web config"

echo "TIMEOUT=30" >> api/api.conf
git commit -qam "Add api timeout"
git tag -a v1.0.0 -m "Release 1.0.0"

echo "RETRIES=3" >> api/api.conf
git commit -qam "Add api retries"
echo "THEME=dark" >> web/web.conf
git commit -qam "Add dark theme"

git push -q -u origin main
git push -q origin v1.0.0
git -C ../server.git symbolic-ref HEAD refs/heads/main

git switch -qc feature/api-logs
echo "LOG=debug" >> api/api.conf
git commit -qam "Add api debug log"
git push -q -u origin feature/api-logs
```

**Command:**
```bash
bash make-project.sh
cd work
git log --oneline --graph --all
```
**Sample Output:**
```text
* 1f84ff3 (HEAD -> feature/api-logs, origin/feature/api-logs) Add api debug log
* 3cd4ca8 (origin/main, main) Add dark theme
* d11c063 Add api retries
* 5967253 (tag: v1.0.0) Add api timeout
* 21912c8 Add api and web config
```

You are in `work`, on `feature/api-logs`. Commit IDs on your machine will differ. Every example below starts from this state, unless it says otherwise.

---

## 4. DevOps examples

Each example gives the situation, the command and the output.

### Example 1: Record exactly which commit is being built

**Input:** the repository, on `feature/api-logs`.

**Command:**
```bash
git rev-parse HEAD
git rev-parse --short HEAD
```
**Sample Output:**
```text
1f84ff3431d4db96182262624de8900a990c6693
1f84ff3
```

Put the full ID in build records. The short form is convenient for names such as an image tag.

### Example 2: Make a readable version name

**Input:** tag `v1.0.0` is a few commits behind you.

**Command:**
```bash
git describe --tags --always --dirty
```
**Sample Output:**
```text
v1.0.0-3-g1f84ff3
```

The parts are: nearest tag, number of commits after it, `g` and the short ID. `--dirty` adds `-dirty` when tracked files have uncommitted changes. `--always` prints the short ID if there is no tag.

An example of using it as a Docker image tag (**not run**):

```bash
docker build -t myapp:"$(git describe --tags --always)" .
```

### Example 3: Collect build information

**Input:** the latest commit.

**Command:**
```bash
git log -1 --format='commit=%H%nauthor=%an%ndate=%cI%nsubject=%s'
```
**Sample Output:**
```text
commit=1f84ff3431d4db96182262624de8900a990c6693
author=Dev Student
date=2026-11-30T01:03:20+00:00
subject=Add api debug log
```

`%H` is the full ID, `%an` the author name, `%cI` the commit date in ISO format, `%s` the subject and `%n` a new line. Commit text is written by people. In a script, **keep it in quotes** and never run it as a command.

### Example 4: The branch name in a "detached HEAD" runner

Many runners check out a **commit**, not a branch.

**Input:** the same commit, checked out detached.

**Command:**
```bash
git checkout -q --detach
git branch --show-current
git rev-parse --abbrev-ref HEAD
```
**Sample Output:**
```text
HEAD
```

`git branch --show-current` prints nothing, and `rev-parse --abbrev-ref` prints only `HEAD`. A script that expects a branch name breaks here. Prefer the variable your CI system provides. Git can also tell you which branch names point at this commit:

**Command:**
```bash
git for-each-ref --points-at HEAD --format='%(refname:short)' refs/heads refs/remotes
```
**Sample Output:**
```text
feature/api-logs
origin/feature/api-logs
```

There may be several, or none. Return to your branch:

**Command:**
```bash
git switch -q feature/api-logs
```

### Example 5: Which files did this branch change?

**Input:** `feature/api-logs` compared with `origin/main`.

**Command:**
```bash
git diff --name-only origin/main...HEAD
```
**Sample Output:**
```text
api/api.conf
```

**Three dots** compare your branch with the point where it **left** `main`. Changes made on `main` since then are not counted.

### Example 6: Build only what changed

**Input:** the same branch. `--quiet` prints nothing and answers with the exit code: `0` means no change, `1` means changed.

Let's say we have this file `should-build.sh`:

**Input file** (`should-build.sh`):
```bash
#!/bin/bash
base=origin/main
for part in api web; do
  git diff --quiet "$base...HEAD" -- "$part/"
  case $? in
    0) echo "$part: skip" ;;
    1) echo "$part: build" ;;
    *) echo "$part: git failed" >&2; exit 2 ;;
  esac
done
```

**Command:**
```bash
bash should-build.sh
rm should-build.sh
```
**Sample Output:**
```text
api: build
web: skip
```

Checking for other codes matters: if `origin/main` is missing, Git fails, and that must **not** be read as "changed" or "skip".

### Example 7: Fail if a build step changed tracked files

A common check: run the code generator or formatter, then make sure nothing differs from what was committed.

**Input:** a step that adds one line to a tracked file.

**Command:**
```bash
echo "GENERATED=yes" >> web/web.conf
git status --porcelain
```
**Sample Output:**
```text
 M web/web.conf
```

`--porcelain` gives stable output made for scripts. Empty output means clean. In a pipeline:

Let's say we have this file `check-clean.sh`:

**Input file** (`check-clean.sh`):
```bash
#!/bin/bash
if [ -n "$(git status --porcelain)" ]; then
  echo "ERROR: the working tree is not clean"
  git status --porcelain
  exit 1
fi
echo "Working tree is clean"
```

**Command:**
```bash
bash check-clean.sh
```
**Sample Output:**
```text
ERROR: the working tree is not clean
 M web/web.conf
?? check-clean.sh
```

The script also lists **itself**, as an untracked file. That is a useful warning: build output inside the repository needs a place in `.gitignore`. Clean up:

**Command:**
```bash
git restore web/web.conf
rm check-clean.sh
```

### Example 8: Write release notes

**Input:** all commits on `main` since `v1.0.0`.

**Command:**
```bash
git log --no-merges --format='- %s (%h)' v1.0.0..origin/main
```
**Sample Output:**
```text
- Add dark theme (3cd4ca8)
- Add api retries (d11c063)
```

The notes are only as good as your commit messages.

### Example 9: Release only what is in `main`

**Input:** `origin/main` and your feature commit.

Let's say we have this file `check-on-main.sh`:

**Input file** (`check-on-main.sh`):
```bash
#!/bin/bash
if git merge-base --is-ancestor "$1" origin/main; then
  echo "$1 is in main: release allowed"
else
  echo "$1 is NOT in main: release refused"
fi
```

**Command:**
```bash
bash check-on-main.sh v1.0.0
bash check-on-main.sh feature/api-logs
rm check-on-main.sh
```
**Sample Output:**
```text
v1.0.0 is in main: release allowed
feature/api-logs is NOT in main: release refused
```

`--is-ancestor` asks: "is the first commit part of the history of the second?" Fetch first, so that `origin/main` is current.

### Example 10: Does this tag already exist on the server?

**Input:** the practice server. Check before you create a release.

**Command:**
```bash
git ls-remote --exit-code --tags origin refs/tags/v1.0.0
```
**Sample Output:**
```text
cceb008dd8234cf67c45060f347136c884bb6501	refs/tags/v1.0.0
```

**Command:**
```bash
git ls-remote --exit-code --tags origin refs/tags/v2.0.0
echo "exit code: $?"
```
**Sample Output:**
```text
exit code: 2
```

Exit code `2` means no matching tag was found. Other failures, such as a network error, use a different code.

---

## 5. Shallow clones: the cause of the mystery error

Downloading all history takes time, so many runners make a **shallow clone** with only the newest commits. A clone of a local folder ignores `--depth`, so we use a `file://` address.

**Command:**
```bash
cd ..
git clone -q --depth 1 "file://$PWD/server.git" runner
cd runner
git rev-list --count HEAD
git log --oneline
```
**Sample Output:**
```text
1
3cd4ca8 (grafted, HEAD -> main, origin/main, origin/HEAD) Add dark theme
```

Only **one** commit is here. Now ask for a version:

**Command:**
```bash
git describe --tags
```
**Sample Output:**
```text
fatal: No names found, cannot describe anything.
```

That is the error from the start of this page. The tag is on an older commit that was never downloaded. Without the history, comparisons such as `origin/main...HEAD` and release notes can fail or be incomplete too.

**Fix:** fetch the rest of the history and the tags.

**Command:**
```bash
git rev-parse --is-shallow-repository
git fetch -q --unshallow --tags
git rev-parse --is-shallow-repository
git rev-list --count HEAD
git describe --tags
```
**Sample Output:**
```text
true
false
4
v1.0.0-2-g3cd4ca8
```

| Job needs | Clone |
|-----------|-------|
| Only the files, to build and test | Shallow is usually enough |
| `describe`, release notes, change detection | Full history, or fetch deep enough |

---

## 6. Put it together: a small build script

This script uses the checks above. It runs locally here; a CI system would run the same file.

Let's say we have this file `build-info.sh`:

**Input file** (`build-info.sh`):
```bash
#!/bin/bash
set -euo pipefail

if [ "$(git rev-parse --is-shallow-repository)" = "true" ]; then
  echo "ERROR: shallow clone. Fetch full history first." >&2
  exit 1
fi

version=$(git describe --tags --always)
commit=$(git rev-parse HEAD)

echo "version=$version"
echo "commit=$commit"
```

**Command:**
```bash
bash build-info.sh
```
**Sample Output:**
```text
version=v1.0.0-2-g3cd4ca8
commit=3cd4ca86dd47d73e591cfd04ff291da0dd8c4c86
```

---

## 7. The same idea in GitHub Actions

> **Not run.** This workflow was not executed on GitHub. Check the current [GitHub Actions documentation](https://docs.github.com/en/actions) and action versions before you use it.

By default, the `actions/checkout` step fetches only one commit. `fetch-depth: 0` asks for the full history.

```yaml
# .github/workflows/build.yml
name: build
on:
  push:
    branches: [main]
    tags: ["v*"]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - run: bash build-info.sh
```

---

## 8. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Used a shallow clone for versioning | `No names found`, or wrong notes | Fetch full history and tags |
| Read the branch name with `rev-parse --abbrev-ref` in a detached checkout | You get `HEAD` | Use your CI system's variable |
| Compared with two dots when you meant "what did this branch change" | Changes from `main` are mixed in | Use three dots |
| Treated every non-zero exit as "changed" | A Git failure looks like a result | Check the exact exit code |
| Used a moving name such as `latest` as the only version | Nobody knows what is deployed | Also record the commit ID |
| Put a token in a clone URL | It can end up in logs and config | Use your CI system's secret handling |
| Pasted a branch name or commit message into a script without quotes | Text can be run as a command | Quote variables, and do not build commands from them |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Pipeline** | Automatic build, test and release steps |
| **Runner** | The machine that runs them |
| **Shallow clone** | A clone without the full history |
| **Detached HEAD** | A commit is checked out, not a branch |
| **Porcelain output** | Stable output meant for scripts |

---

## 10. Try it yourself

1. In `work`, commit a change in `web/` on a new branch. Which parts does `should-build.sh` choose? (Recreate the script from Example 6.)
2. Clone the server with `--depth 2`. How many commits can you see? Does `git describe --tags` work? Explain why.
3. Add a line to `build-info.sh` that prints the commit subject.

---

## 11. Quick recap

- Record the **full commit ID** of every build.
- `describe` gives readable versions, but needs **tags and history**.
- `diff --name-only base...HEAD` shows what a branch changed.
- Scripts should read **exit codes** and **porcelain** output.
- A **shallow clone** is fast but hides history.

**Next page:** [21 Leaked secrets](21-leaked-secrets.md)
