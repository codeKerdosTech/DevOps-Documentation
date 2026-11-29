# Branching Strategies

> **Before this page:** you can create, merge and tag branches (pages [08](08-branches.md), [09](09-merging.md) and [16](16-tags-and-releases.md)).
>
> **By the end of this page** you can explain GitHub Flow, trunk-based development and GitFlow, and choose one for a team.

---

## 1. Start with a problem: Friday afternoon

Four people work on one application. At 4 pm on Friday:

- Asha's payment feature is **half done**.
- Ben's new page is **finished** and reviewed.
- Production has a **bug** that must be fixed now.

Can you ship the fix and Ben's page **without** shipping Asha's half-done work? It depends on how the team uses branches. That agreement is a **branching strategy**. It is a team rule, not a Git feature: Git lets you do all of them.

---

## 2. Three common strategies

### GitHub Flow

`main` is always ready to deploy. Every change gets its own branch and a [pull request](13-pull-requests.md).

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Branch from<br/>main"] --> B["Commit and<br/>open pull request"]
    B --> C["Review and<br/>checks"]
    C --> D["Merge to main<br/>then deploy"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C info
    class D ok
```

Teams differ on the exact moment of deployment. Some deploy the branch before merging it.

### Trunk-based development

Everyone puts **small changes into `main`** very often, usually at least daily. Branches live for hours or a day or two. Unfinished features are hidden behind a **feature flag**: a setting that keeps the new code switched off.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Small change"] --> B["Merge into main<br/>within a day"]
    B --> C["Deployed with<br/>flag OFF"]
    C -- "feature ready" --> D["Switch<br/>flag ON"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C info
    class D ok
```

### GitFlow

Two long-lived branches: `main` holds released versions and `develop` collects the next one. Extra short-lived branches prepare releases and hotfixes.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    F["feature/name"] -- "merge" --> D["develop"]
    D -- "branch" --> R["release/1.1"]
    R -- "merge and tag" --> M["main"]
    R -- "merge back" --> D
    H["hotfix/name"] -- "merge and tag" --> M
    H -- "merge back" --> D
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class F,D,R info
    class M ok
    class H bad
```

A release branch is also merged back into `develop`, so that fixes made during release testing are not lost. A hotfix branch starts **from `main`**.

---

## 3. Do this with me: a feature flag

This is how trunk-based development ships unfinished work safely. Work in an empty practice folder.

**Command:**
```bash
git init -q flag-demo
cd flag-demo
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
NEW_PAYMENT=off
```

Let's say we have this file `pay.sh`:

**Input file** (`pay.sh`):
```bash
#!/bin/bash
source ./app.conf
if [ "$NEW_PAYMENT" = "on" ]; then
  echo "Using the new payment code (unfinished)"
else
  echo "Using the old payment code"
fi
```

Asha's half-done code is committed to `main`, but switched off.

**Command:**
```bash
git add .
git commit -qm "Add new payment code behind a flag"
bash pay.sh
```
**Sample Output:**
```text
Using the old payment code
```

The code is in `main`, and users still get the old behaviour. When it is ready, change the flag in its own commit.

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
NEW_PAYMENT=on
```

**Command:**
```bash
git commit -qam "Turn on new payment"
bash pay.sh
```
**Sample Output:**
```text
Using the new payment code (unfinished)
```

If it misbehaves, revert that **one small commit**.

**Command:**
```bash
git revert --no-edit HEAD
bash pay.sh
```
**Sample Output:**
```text
[main 15b2e85] Revert "Turn on new payment"
 Date: Mon Nov 30 01:33:20 2026 +0000
 1 file changed, 1 insertion(+), 1 deletion(-)
Using the old payment code
```

> Here the flag is a line in a committed file, so changing it needs a new deployment. Real systems often read flags from a settings service so they can change without one. Remove old flags once a feature is stable.

---

## 4. Do this with me: a hotfix while a feature is unfinished

Now solve the Friday problem with branches. `main` is what production runs.

**Command:**
```bash
cd ..
git init -q hotfix-demo
cd hotfix-demo
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
TIMEOUT=5
```

**Command:**
```bash
git add app.conf
git commit -qm "Release 1.0"
git tag -a v1.0.0 -m "Release 1.0"
git switch -c feature/payment
```
**Sample Output:**
```text
Switched to a new branch 'feature/payment'
```

Let's say we have this file `payment.txt`:

**Input file** (`payment.txt`):
```text
half done
```

**Command:**
```bash
git add payment.txt
git commit -qm "WIP payment"
git switch main
git switch -c hotfix/timeout
```
**Sample Output:**
```text
Switched to branch 'main'
Switched to a new branch 'hotfix/timeout'
```

The hotfix branch starts from `main`, so it does **not** contain the unfinished payment work.

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
TIMEOUT=30
```

**Command:**
```bash
git commit -qam "Fix timeout too short"
git switch main
git merge --no-ff --no-edit hotfix/timeout
git tag -a v1.0.1 -m "Hotfix: timeout"
ls
```
**Sample Output:**
```text
Switched to branch 'main'
Merge made by the 'ort' strategy.
 app.conf | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)
app.conf
```

`payment.txt` is not there. Production gets the fix only. `--no-ff` records a merge commit, which shows where the hotfix joined.

The feature branch still has the old timeout. Bring the fix into it:

**Command:**
```bash
git switch feature/payment
git merge --no-edit main
cat app.conf
git log --oneline --graph --all
```
**Sample Output:**
```text
Switched to branch 'feature/payment'
Merge made by the 'ort' strategy.
 app.conf | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)
TIMEOUT=30
*   09c3143 (HEAD -> feature/payment) Merge branch 'main' into feature/payment
|\  
| *   47b001e (tag: v1.0.1, main) Merge branch 'hotfix/timeout'
| |\  
| | * a6606e8 (hotfix/timeout) Fix timeout too short
| |/  
* / b102604 WIP payment
|/  
* c26ecd5 (tag: v1.0.0) Release 1.0
```

---

## 5. Commands for looking after branches

You are still in `hotfix-demo`.

**Which commits does a branch have that `main` does not?**

**Command:**
```bash
git log --oneline main..feature/payment
```
**Sample Output:**
```text
09c3143 (HEAD -> feature/payment) Merge branch 'main' into feature/payment
b102604 WIP payment
```

**How far apart are two branches?** The first number counts commits only on `main`, the second only on the feature.

**Command:**
```bash
git rev-list --left-right --count main...feature/payment
```
**Sample Output:**
```text
0	2
```

**Which branches are already merged into `main`, and can be cleaned up?**

**Command:**
```bash
git switch -q main
git branch --merged
git branch --no-merged
```
**Sample Output:**
```text
  hotfix/timeout
* main
  feature/payment
```

**Delete a merged branch:**

**Command:**
```bash
git branch -d hotfix/timeout
```
**Sample Output:**
```text
Deleted branch hotfix/timeout (was a6606e8).
```

**Which branches are oldest?** Old branches drift far from `main` and are harder to merge.

**Command:**
```bash
git for-each-ref --sort=committerdate --format='%(committerdate:short) %(refname:short)' refs/heads
```
**Sample Output:**
```text
2026-11-30 main
2026-11-30 feature/payment
```

---

## 6. Which one should a team choose?

| Question | GitHub Flow | Trunk-based | GitFlow |
|----------|-------------|-------------|---------|
| Long-lived branches | `main` | `main` | `main` and `develop` |
| Branch life | Days | Hours to a day or two | Can be weeks |
| Releases | Whenever `main` changes | Very often | Planned versions |
| Needs | Review and automated checks | Strong automated tests, feature flags | Discipline about merging back |
| Suits | Web apps with one live version | Teams deploying many times a day | Products that ship numbered versions |
| Main risk | Large pull requests | A weak test suite breaks `main` | Long branches and painful merges |

These are starting points. Many teams mix them. If you support several released versions at once, you may also keep a `release/x.y` branch for each and copy fixes with [cherry-pick](15-stash-and-cherry-pick.md).

**Simple advice:** start with GitHub Flow. Add more structure only when you can name the problem it solves.

---

## 7. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Started a hotfix from a feature branch or `develop` | Unfinished work reaches production | Start it from the branch that matches production |
| Fixed `main` and never merged back | The bug returns in the next release | Merge or cherry-pick the fix into active branches |
| Kept a branch alive for weeks | Large conflicts | Merge smaller pieces more often |
| Left old feature flags in the code | Nobody knows which paths are used | Remove a flag after the feature is stable |
| Chose GitFlow for a small web app | Extra merges with no benefit | Use a simpler flow |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Branching strategy** | The team's rules for using branches |
| **Trunk** | The main shared branch |
| **Feature flag** | A switch that hides unfinished work |
| **Hotfix** | An urgent fix to what is running now |
| **Release branch** | A branch that prepares one version |

---

## 9. Try it yourself

1. Your team releases a mobile app every month and still fixes last month's version. Which strategy would you start with, and why?
2. In `hotfix-demo`, predict the two numbers from `git rev-list --left-right --count main...feature/payment` after one more commit on `main`. Then check.
3. Why must the hotfix branch start from `main`?

<details>
<summary>Answer for exercise 3</summary>

`main` matches production. A branch that starts there contains only what is already live, plus your fix.
</details>

---

## 10. Quick recap

- A branching strategy is a **team agreement**.
- **GitHub Flow:** short branches into an always-deployable `main`.
- **Trunk-based:** very small, frequent merges with feature flags.
- **GitFlow:** `main` and `develop`, with release and hotfix branches.
- Start hotfixes from **what is in production**, and merge them back.

**Next page:** [19 Hooks](19-hooks.md)
