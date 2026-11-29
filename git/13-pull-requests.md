# Pull Requests and Forks

> **Before this page:** pages [11](11-remote-repositories.md) and [12](12-authentication.md).
>
> **By the end of this page** you can propose a change on GitHub, review one, and keep a fork up to date.

> **What was tested:** the Git commands were run for real, using local bare repositories to stand in for GitHub. The **GitHub website** steps and the `gh` commands were **not** run. Check [GitHub's pull request documentation](https://docs.github.com/en/pull-requests) for current screens.

---

## 1. Start with a problem: untested code on `main`

If everyone pushes straight to `main`, a mistake reaches everyone at once. Teams want a second pair of eyes and automatic tests **before** a change is merged.

---

## 2. The big idea: "please pull my branch"

A **pull request** (PR) is a GitHub feature: a request to merge one branch into another, with a place to **discuss, review and run checks**. It is not a Git command.

**Follow the arrows:** the loop between review and new commits repeats until the change is ready.

```mermaid
flowchart LR
    A["Create branch"] --> B["Commit and push"]
    B --> C["Open pull request"]
    C --> D{"Review and<br/>checks pass?"}
    D -- No --> E["Push more commits"]
    E --> D
    D -- Yes --> F["Merge and<br/>delete branch"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef dec fill:#FFC312,stroke:#E1A100,stroke-width:2px,color:#222
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A start
    class B,C,E proc
    class D dec
    class F ok
```

---

## 3. Two ways of working

| | **Shared repository** | **Fork** |
|--|-----------------------|----------|
| Who can push | Team members push branches to the same repo | You push to **your own copy** |
| Typical use | Inside a company or team | Open source, or no write access |
| Remotes | `origin` | `origin` is your fork, `upstream` is the original |

A **fork** is your own copy of a repository **on GitHub**. You create it with the **Fork** button.

---

## 4. Practise the fork flow locally

From your practice folder (the folder that contains `server.git`), create two more "server" repositories: the original project and your fork.

**Command:**
```bash
cd ..
git clone -q --bare server.git upstream.git
git clone -q --bare upstream.git fork.git
git clone fork.git contributor
cd contributor
git remote add upstream ../upstream.git
git remote -v
```
**Sample Output:**
```text
Cloning into 'contributor'...
done.
origin	/home/devops/practice/fork.git (fetch)
origin	/home/devops/practice/fork.git (push)
upstream	../upstream.git (fetch)
upstream	../upstream.git (push)
```

If this clone has no identity of its own, your global one is used.

### Make the change on its own branch

**Command:**
```bash
git switch -c fix/readme-typo
```
**Sample Output:**
```text
Switched to a new branch 'fix/readme-typo'
```

Add the line `Docs: see run-deploy.sh` to the end of `README.md`:

**Input file** (`README.md`):
```text
# deploy-app
## Setup
Run run-deploy.sh
Owner: platform team
Support: #ops channel
Docs: see run-deploy.sh
```

**Command:**
```bash
git commit -am "Mention the deploy script in README"
git push -u origin fix/readme-typo
```
**Sample Output:**
```text
[fix/readme-typo f78b2c1] Mention the deploy script in README
 1 file changed, 1 insertion(+)
To /home/devops/practice/fork.git
 * [new branch]      fix/readme-typo -> fix/readme-typo
Branch 'fix/readme-typo' set up to track remote branch 'fix/readme-typo' from 'origin'.
```

### Check what your pull request will contain

**Command:**
```bash
git log --oneline upstream/main..HEAD
```
**Sample Output:**
```text
fatal: ambiguous argument 'upstream/main..HEAD': unknown revision or path not in the working tree.
Use '--' to separate paths from revisions, like this:
'git <command> [<revision>...] -- [<file>...]'
```

Adding a remote does not download it. Fetch first.

**Command:**
```bash
git fetch upstream
git log --oneline upstream/main..HEAD
git diff --stat upstream/main...HEAD
```
**Sample Output:**
```text
From ../upstream
 * [new branch]      main       -> upstream/main
f78b2c1 (HEAD -> fix/readme-typo, origin/fix/readme-typo) Mention the deploy script in README
 README.md | 1 +
 1 file changed, 1 insertion(+)
```

| Form | In `git diff` it means |
|------|------------------------|
| `A..B` | Compare the two tips |
| `A...B` | Changes on B **since it split from A**. This is what a PR shows |

---

## 5. Open the pull request (on GitHub)

1. Open your repository or fork. GitHub usually shows a **Compare & pull request** button after a push.
2. Check the **base** branch (where the change goes) and the **compare** branch (your work).
3. Write a clear title and description.
4. Choose **Create pull request**. Use **Create draft pull request** if it is not ready.

A useful description answers:

```text
What changed:  Mention the deploy script in the README
Why:           New joiners could not find how to deploy
How tested:    Read the rendered page
Risk:          None, documentation only
```

Writing `Fixes #12` in the description links the PR to issue 12 and closes it when the PR is merged into the default branch.

---

## 6. Respond to review

**Add new commits and push them to the same branch.** The PR updates automatically. Do not open a second PR.

```bash
git commit -am "Address review comments"
git push
```

Avoid force-pushing during a review unless your team expects it: reviewers lose track of what changed.

### As a reviewer

- Read the **description** first, then the changed files.
- Look for correctness, security (secrets, permissions), tests and rollback.
- Say clearly whether a comment **must** be fixed or is a suggestion.
- Choose **Comment**, **Approve** or **Request changes**.
- Be kind: comment on the code, not the person.

To run someone's PR on your machine, GitHub exposes it as a special ref (here number `42`):

```bash
git fetch origin pull/42/head:pr-42
git switch pr-42
```

> Reading code is safe. **Running** code from a stranger's PR is not. Check scripts and build files before you execute anything.

---

## 7. Merge buttons

| Button | Result on the base branch | Similar to (page [09](09-merging.md)) |
|--------|---------------------------|---------------------------------------|
| **Create a merge commit** | All commits plus a merge commit | `--no-ff` |
| **Squash and merge** | One new commit | `--squash` |
| **Rebase and merge** | Your commits replayed, no merge commit. GitHub gives them new IDs | A rebase |

After merging, delete the branch on GitHub and locally.

---

## 8. Keep your fork up to date

Someone merged a change into the original project. To practise, simulate it with a temporary clone:

**Command** (run from `contributor`):
```bash
git clone -q ../upstream.git ../maint
cd ../maint
```

**Input file** (`maint.conf` in `maint`):
```text
MAINT=1
```

**Command:**
```bash
git add maint.conf
git commit -qm "Add maintenance flag"
git push -q
cd ../contributor
```

Now sync your fork:

**Command:**
```bash
git switch main
git fetch upstream
git merge --ff-only upstream/main
git push origin main
```
**Sample Output:**
```text
Switched to branch 'main'
Your branch is up to date with 'origin/main'.
From ../upstream
   45dbe6c..82b025b  main       -> upstream/main
Updating 45dbe6c..82b025b
Fast-forward
 maint.conf | 1 +
 1 file changed, 1 insertion(+)
 create mode 100644 maint.conf
To /home/devops/practice/fork.git
   45dbe6c..82b025b  main -> main
```

Your IDs will differ. Because you never commit directly on your fork's `main`, the update is always a fast-forward. GitHub also offers a **Sync fork** button.

When you finish, return to your project: `cd ../deploy-app`.

---

## 9. Protect important branches

In the repository **Settings**, use **Rules** (rulesets) or **Branches** (branch protection rules) to require things before anything reaches `main`. Availability can depend on your plan and whether the repository is public.

| Rule | Effect |
|------|--------|
| Require a pull request | No direct pushes |
| Require approvals | Someone else must review |
| Require status checks | CI must pass |
| Block force pushes | History cannot be rewritten |

A **`CODEOWNERS`** file names who is asked to review certain paths.

**Input file** (`.github/CODEOWNERS`), with example team names:
```text
# default reviewers
*               @your-org/developers
# pipeline and infrastructure changes
.github/        @your-org/platform
terraform/      @your-org/platform
```

The **last** matching line wins.

---

## 10. DevOps use cases

| Situation | How a PR helps |
|-----------|----------------|
| Infrastructure change | CI runs `terraform plan` and reviewers see it before `apply` |
| Kubernetes manifest change | A check validates the YAML before GitOps applies it |
| Audit | The PR records who approved what and why |
| Rollback | GitHub's **Revert** button opens a PR that undoes the merge |

The optional [GitHub CLI](https://cli.github.com/) does the same from a terminal (not run here): `gh pr create`, `gh pr list`, `gh pr checkout 42`, `gh pr status`.

---

## 11. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Opened a PR from your fork's `main` | Later work gets mixed in | One branch per change |
| Branched from an old `main` | Conflicts and unrelated differences | Update first |
| Made a huge PR | Reviews become shallow | Split it |
| Chose the wrong base branch | The wrong commits appear | Change the base on the PR page |
| Approved without reading | Bugs reach `main` | Review the diff and checks |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Pull request** | A reviewed request to merge a branch |
| **Fork** | Your own copy on GitHub |
| **Upstream** | The original repository |
| **Base / compare** | Target branch and source branch |
| **Branch protection** | Rules a branch must satisfy |

---

## 13. Try it yourself

1. Repeat section 4 with a different change.
2. On a real practice repository on GitHub, open a PR, add a second commit and watch it update.
3. Which merge button gives one commit per PR?

---

## 14. Quick recap

- A PR is **review plus checks** before merging.
- One branch per change. Push more commits to update the PR.
- With a fork, sync from `upstream` and push to `origin`.
- Protect `main`.

**Next page:** [14 Rebase](14-rebase.md)
