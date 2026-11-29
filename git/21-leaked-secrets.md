# Leaked Secrets

> **Before this page:** you know history, undoing and the reflog (pages [05](05-history-and-changes.md), [07](07-undoing-things.md) and [17](17-recovery-and-debugging.md)).
>
> **By the end of this page** you know what to do **first** when a secret is committed, how to find where it is, and why deleting the file is not enough.

> **Safety:** every "secret" on this page is **fake**. Never practise with a real password, token or key. Some commands here **permanently** remove Git data. Run them **only** in the practice repository.

---

## 1. Start with a problem: "I deleted it, so we are fine"

A teammate committed a file with a database password. They noticed, deleted the file, committed again and said, *"Fixed."*

It is not fixed. Let's prove it.

---

## 2. The big idea: change the lock first

If you lose a house key, you do not only search for it. You **change the lock**.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["1. Rotate<br/>the secret"] --> B["2. Check for<br/>misuse"]
    B --> C["3. Find every<br/>copy"]
    C --> D["4. Clean<br/>history"]
    D --> E["5. Prevent<br/>a repeat"]
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class A bad
    class B,C,D,E info
```

**Rotate** means: create a new secret, move your systems to it, and **disable the old one**. Once the old one is disabled, a leaked copy of it is useless. Cleaning history does **not** do that, because someone may already have a copy.

| Step | Questions |
|------|-----------|
| Rotate | Who can disable the old secret? What will break, and how do we update it? |
| Check for misuse | Do the service's access logs show use you cannot explain? |
| Tell people | Who must know? Follow your company's incident process |

---

## 3. Create the practice leak

Work in an empty practice folder.

**Command:**
```bash
git init -q leak-demo
cd leak-demo
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
APP_NAME=shop
```

**Command:**
```bash
git add app.conf
git commit -qm "Add app config"
```

Let's say we have this file `.env`:

**Input file** (`.env`):
```text
DB_PASSWORD=FAKE-practice-only-123
```

**Command:**
```bash
git add .env
git commit -qm "Add environment settings"
```

Later, someone "fixes" it.

**Command:**
```bash
git rm -q .env
git commit -qm "Remove password file"
ls -a
```
**Sample Output:**
```text
.
..
.git
app.conf
```

The file is gone from the folder.

---

## 4. Prove that it is still there

**Which commits ever touched the file?**

**Command:**
```bash
git log --oneline --all -- .env
```
**Sample Output:**
```text
6084396 (HEAD -> main) Remove password file
69412fd Add environment settings
```

**Read the old version.** `HEAD~1` is the commit before the removal.

**Command:**
```bash
git show HEAD~1:.env
```
**Sample Output:**
```text
DB_PASSWORD=FAKE-practice-only-123
```

Anyone with a copy of the repository can do the same.

---

## 5. Find every copy

You often know the leaked **value**, but not which files held it.

**When did the value appear or disappear?** `-S` finds commits that change how many times the text occurs.

**Command:**
```bash
git log --all --oneline -S "FAKE-practice-only-123"
```
**Sample Output:**
```text
6084396 (HEAD -> main) Remove password file
69412fd Add environment settings
```

**Which commits contain it, and in which files?** This searches the snapshot of every commit reachable from a branch or tag. It can be slow in a large repository.

**Command:**
```bash
git grep -n "FAKE-practice-only-123" $(git rev-list --all)
```
**Sample Output:**
```text
69412fd02fb8b8c2e333a60f6615ebd46c34845e:.env:1:DB_PASSWORD=FAKE-practice-only-123
```

Each line is `commit:file:line:text`.

**Which branches and tags include the first bad commit?** Here it is `HEAD~1`.

**Command:**
```bash
git branch -a --contains HEAD~1
git tag --contains HEAD~1
```
**Sample Output:**
```text
* main
```

An empty result from `git tag` means no tag contains it.

> Typing a real secret in a command can save it in your **shell history**. During a real incident, follow your security team's advice, and rotate first.

These searches do not cover everything. Also check forks, other people's clones, CI logs, build artefacts, container images, tickets and chat.

---

## 6. Case A: the commit was never pushed, and it is the latest one

This is the easy case. The commit exists **only on your machine**.

**Command:**
```bash
cd ..
git init -q leak-unpushed
cd leak-unpushed
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
APP_NAME=shop
```

**Command:**
```bash
git add app.conf
git commit -qm "Add app config"
```

Let's say we have this file `.env`:

**Input file** (`.env`):
```text
API_KEY=FAKE-key-for-practice
```

Let's say we have this file `.gitignore`:

**Input file** (`.gitignore`):
```text
.env
```

Suppose `.env` was forced in by mistake:

**Command:**
```bash
git add .gitignore
git add -f .env
git commit -qm "Add settings"
BAD=$(git rev-parse HEAD)
```

Take the file out of the commit, but keep it on disk. `--amend` replaces the last commit.

**Command:**
```bash
git rm -q --cached .env
git commit -q --amend --no-edit
git log --oneline
git show --stat --format='%s' HEAD
ls -a
```
**Sample Output:**
```text
ba95142 (HEAD -> main) Add settings
a8b4b6e Add app config
Add settings

 .gitignore | 1 +
 1 file changed, 1 insertion(+)
.
..
.env
.git
.gitignore
app.conf
```

The new commit holds only `.gitignore`. But is the old one gone?

**Command:**
```bash
git show "$BAD:.env"
```
**Sample Output:**
```text
API_KEY=FAKE-key-for-practice
```

No. The **reflog** still points at the old commit, which is why page [17](17-recovery-and-debugging.md) could recover lost work.

> ⚠️ The next two commands remove **all** reflog entries and delete unreachable objects **right now**. You lose your safety net for **every** lost commit in this repository. Run them only in this practice folder, unless you fully understand the effect.

**Command:**
```bash
git reflog expire --expire=now --all
git gc -q --prune=now
git cat-file -e "$BAD" || echo "The old commit is gone from this repository"
```
**Sample Output:**
```text
The old commit is gone from this repository
```

Even now, rotate the secret if it could have been read: for example from a backup, a synced folder or a shared machine.

---

## 7. Case B: it was pushed, or it is older

Now other copies can exist. Cleaning means **rewriting history**: every commit after the bad one gets a new ID.

The [Git project recommends](https://git-scm.com/docs/git-filter-branch#_warning) the separate tool [`git filter-repo`](https://github.com/newren/git-filter-repo) over the older `git filter-branch`.

> **Not run.** `git filter-repo` was not installed in the test environment. Read its documentation before use.

```bash
# in a fresh clone made only for the clean-up
git filter-repo --sensitive-data-removal --invert-paths --path .env
```

`--invert-paths --path .env` means "keep everything **except** `.env`". Use the file's full path inside the repository, and include any older path it had. GitHub's guide says `--sensitive-data-removal` needs **version 2.47 or newer**. If your secret was **inside** a file you must keep, the tool's `--replace-text` option replaces the text instead.

A clean-up of a shared repository is a **team job**:

1. **Rotate first.** This must not wait for the clean-up.
2. Agree on a time. Merge or close open pull requests, ask everyone to save their work, then stop pushing.
3. Rewrite in a fresh clone, then check with the searches from section 5.
4. Force-push the result. GitHub's guide uses `git push --force --mirror origin`. ⚠️ A mirror push makes the remote's refs match your clone, including deletions, so use only the fresh clean-up clone. It needs permission, and branch protection may block it.
5. Ask everyone to **clone again**. A single old clone that is merged back can bring the secret back.
6. On GitHub, old commits can stay reachable through cached views, pull requests and forks. Follow [GitHub's guide to removing sensitive data](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository), which explains when GitHub Support can help. Fork owners must act on their own copies.

After the old secret is disabled, your team may decide that rewriting history is not worth the disruption. That is a fair decision to make **on purpose**.

---

## 8. Prevent the next leak

**1. Ignore the real file, and commit an example without values.**

**Command:**
```bash
cd ../leak-demo
```

Let's say we have this file `.gitignore`:

**Input file** (`.gitignore`):
```text
.env
*.pem
```

Let's say we have this file `.env.example`:

**Input file** (`.env.example`):
```text
DB_PASSWORD=
```

Let's say we have this file `.env`:

**Input file** (`.env`):
```text
DB_PASSWORD=FAKE-new-value
```

**Command:**
```bash
git check-ignore -v .env
git status --short
```
**Sample Output:**
```text
.gitignore:1:.env	.env
?? .env.example
?? .gitignore
```

`.env` is not listed. `.env.example` tells teammates which settings they need.

**2. Look before you commit.** `git diff --staged` shows exactly what will be saved.

**3. Add automatic checks.** A `pre-commit` hook (page [19](19-hooks.md)) helps, but can be skipped. Also run a secret scanner in CI. GitHub offers **secret scanning** and **push protection**; what is available depends on your repository and plan.

**4. Keep secrets out of the repository.** Use your CI system's secret store or a secrets manager. Give each secret only the access it needs, and prefer short-lived ones.

---

## 9. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Deleted the file in a new commit | The old commit still has it | Rotate, then decide about history |
| Cleaned history before rotating | The old secret still works while you work | Rotate first |
| Added the file to `.gitignore` after committing it | Git keeps tracking it | `git rm --cached`, and rotate |
| Made the repository private afterwards | Copies may already exist | Rotate |
| Pasted the secret into a ticket or chat | A new leak | Describe it without the value |
| One person kept an old clone after a clean-up | The secret can be pushed again | Everyone clones again |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Secret** | A password, token or key |
| **Rotate** | Replace a secret and disable the old one |
| **Rewrite history** | Make new commits to replace old ones |
| **Secret scanning** | Automatic search for secrets |

---

## 11. Try it yourself

1. In `leak-demo`, which command shows the full change that added `.env`?
2. A teammate says, "It was only in the repository for two minutes." What do you do, and why?
3. Why is `.env.example` safe to commit?

<details>
<summary>Answers</summary>

1. `git log -p --diff-filter=A -- .env`
2. Rotate it. You cannot know who or what copied it in those two minutes.
3. It lists the setting names with no real values.
</details>

---

## 12. Quick recap

- **Rotate first.** Then check for misuse.
- Deleting a file does **not** remove it from history.
- Search with `git log -S`, `git grep` and `--contains`.
- Unpushed and latest: amend. Pushed: a coordinated history rewrite.
- Prevent with ignore rules, reviews, scanners and a secret store.

**Next page:** [22 Large repositories](22-large-repositories.md)
