# Ignoring and Managing Files

> **Before this page:** you have finished page [05](05-history-and-changes.md).
>
> **By the end of this page** you can keep secrets and junk out of Git, and you can rename and remove files properly.

---

## 1. Start with a problem: the password almost committed

Your app now writes logs and reads a password from a file. One careless `git add -A` would save the password **into history**, where it stays even if you delete the file later.

Create these files in `deploy-app`. First make the folder:

**Command:**
```bash
mkdir logs
```

**Input file** (`.env`), a fake example secret:
```text
DB_PASSWORD=example-not-real
```
**Input file** (`logs/app.log`):
```text
start
```
**Input file** (`debug.tmp`):
```text
x
```

**Command:**
```bash
git status --short
```
**Sample Output:**
```text
?? .env
?? debug.tmp
?? logs/
```

---

## 2. The big idea: a "do not pack" list

A file named **`.gitignore`** lists names that Git should not offer to add.

**Follow the arrows:** the rules only matter for files Git is **not already tracking**.

```mermaid
flowchart TD
    A["A file in your folder"] --> B{"Already<br/>tracked?"}
    B -- Yes --> C["Git keeps recording it"]
    B -- No --> D{"Matches a<br/>gitignore rule?"}
    D -- Yes --> E["Ignored"]
    D -- No --> F["Shown as untracked"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef dec fill:#FFC312,stroke:#E1A100,stroke-width:2px,color:#222
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    class A start
    class B,D dec
    class E ok
    class C,F proc
```

Create the file.

**Input file** (`.gitignore`):
```text
# secrets
.env

# logs and temp files
logs/
*.tmp
```

**Command:**
```bash
git status --short
```
**Sample Output:**
```text
?? .gitignore
```

The three files have vanished from the list. They are still on your disk.

---

## 3. Pattern rules

| Pattern | Matches |
|---------|---------|
| `.env` | A file named `.env` in any folder |
| `*.tmp` | Every name ending in `.tmp` |
| `logs/` | A **folder** named `logs` and everything in it |
| `/config.local` | Only in the same folder as this `.gitignore` |
| `!keep.log` | **Do not** ignore `keep.log`, an exception |
| `**/cache` | `cache` at any depth |
| `# text` | A comment |

You will test an exception (`!`) after committing the list, in section 5. Remember two rules: the exception comes **after** the rule it overrides, and you **cannot** re-include a file if its parent folder is ignored.

---

## 4. See what is ignored, and why

**Command** (with the first version of `.gitignore`):
```bash
git status --short --ignored
```
**Sample Output:**
```text
?? .gitignore
!! .env
!! debug.tmp
!! logs/
```

`!!` means ignored. To learn **which rule** matched:

**Command:**
```bash
git check-ignore -v .env logs/app.log debug.tmp
```
**Sample Output:**
```text
.gitignore:2:.env	.env
.gitignore:5:logs/	logs/app.log
.gitignore:6:*.tmp	debug.tmp
```

Read it as `file : line number : rule`, then the path. A file that is **not** ignored prints nothing:

**Command:**
```bash
git check-ignore -v app.conf; echo "code: $?"
```
**Sample Output:**
```text
code: 1
```

If you try to add an ignored file, Git stops you.

**Command:**
```bash
git add .env
```
**Sample Output:**
```text
The following paths are ignored by one of your .gitignore files:
.env
hint: Use -f if you really want to add them.
hint: Turn this message off by running
hint: "git config advice.addIgnoredFile false"
```

---

## 5. Commit the ignore list

The whole team should share it.

**Command:**
```bash
git add .gitignore
git commit -m "Add gitignore"
```
**Sample Output:**
```text
[main 72b513c] Add gitignore
 1 file changed, 6 insertions(+)
 create mode 100644 .gitignore
```

> A common pattern is to ignore `.env` and commit a file such as `.env.example` that lists the **names** of the settings with no real values.

For rules that are only yours, such as editor files, use `.git/info/exclude` (this repo only) or the `core.excludesFile` setting (all your repos).

### Try an exception

Add two lines to the end of `.gitignore`, and create two log files.

**Input file** (`.gitignore`):
```text
# secrets
.env

# logs and temp files
logs/
*.tmp
*.log
!keep.log
```
**Input file** (`keep.log`):
```text
a
```
**Input file** (`other.log`):
```text
b
```

**Command:**
```bash
git status --short
```
**Sample Output:**
```text
 M .gitignore
?? keep.log
```

`other.log` is ignored, but `keep.log` is not. Undo the experiment:

```bash
git restore .gitignore
rm keep.log other.log
```

---

## 6. The trap: ignoring a file that is already tracked

Someone committed a config file with a token in it.

**Input file** (`local.conf`):
```text
TOKEN=example-not-real
```

**Command:**
```bash
git add local.conf
git commit -qm "Add local config"
```

Now add `local.conf` as a new last line of `.gitignore`, and change the file:

**Input file** (`local.conf`):
```text
TOKEN=changed
```

**Command:**
```bash
git status --short
```
**Sample Output:**
```text
 M .gitignore
 M local.conf
```

Git **still** reports it. `.gitignore` does not affect tracked files. Remove it from Git but **keep it on disk** with `--cached`.

**Command:**
```bash
git rm --cached local.conf
git status --short
ls local.conf
```
**Sample Output:**
```text
rm 'local.conf'
 M .gitignore
D  local.conf
local.conf
```

**Command:**
```bash
git add .gitignore
git commit -m "Stop tracking local config"
```
**Sample Output:**
```text
[main d53661d] Stop tracking local config
 2 files changed, 1 insertion(+), 1 deletion(-)
 delete mode 100644 local.conf
```

> **Important:** the token is **still in the old commit**. If a real secret was ever committed, treat it as leaked and **replace it** (rotate it). Removing the file is not enough.
>
> Also, when teammates pull this commit, Git **deletes** their copy of `local.conf`. Warn them first.

---

## 7. Rename with `git mv`

**Input file** (`old-notes.txt`), used in the next section:
```text
old
```

**Command:**
```bash
git add old-notes.txt
git commit -qm "Add old notes"
git mv deploy.sh run-deploy.sh
git status --short
```
**Sample Output:**
```text
R  deploy.sh -> run-deploy.sh
```

**Command:**
```bash
git commit -m "Rename deploy script"
```
**Sample Output:**
```text
[main 0b99443] Rename deploy script
 1 file changed, 0 insertions(+), 0 deletions(-)
 rename deploy.sh => run-deploy.sh (100%)
```

Git does not store "rename" as an action. It notices that the content is the same. To follow a file's history across renames, use `--follow`.

**Command:**
```bash
git log --oneline --follow -- run-deploy.sh
```
**Sample Output:**
```text
0b99443 (HEAD -> main) Rename deploy script
5f4f167 Update deploy script
7c774a4 Add deploy script
```

---

## 8. Remove with `git rm`

**Command:**
```bash
git rm old-notes.txt
git status --short
```
**Sample Output:**
```text
rm 'old-notes.txt'
D  old-notes.txt
```

**Command:**
```bash
git commit -m "Remove old notes"
```
**Sample Output:**
```text
[main e59948d] Remove old notes
 1 file changed, 1 deletion(-)
 delete mode 100644 old-notes.txt
```

| Command | Removes from Git | Removes from disk |
|---------|------------------|-------------------|
| `git rm file` | Yes | Yes |
| `git rm --cached file` | Yes | No |
| `git rm -r folder` | Yes, the whole folder | Yes |

Git protects unsaved work. Add the line `y` to the end of `run-deploy.sh`:

**Input file** (`run-deploy.sh`):
```bash
#!/bin/bash
echo "Deploying the app..."
# checked
y
```

**Command:**
```bash
git rm run-deploy.sh
```
**Sample Output:**
```text
error: the following file has local modifications:
    run-deploy.sh
(use --cached to keep the file, or -f to force removal)
```

Undo the experiment with `git restore run-deploy.sh`.

---

## 9. Git does not track empty folders

**Command:**
```bash
mkdir empty
git status --short
```
**Sample Output:**
```text
```

Nothing appears. To keep an empty folder, teams add a placeholder file, often named `.gitkeep`. The name is only a habit, not a Git feature. Remove the test folder with `rmdir empty`.

List everything Git tracks:

**Command:**
```bash
git ls-files
```
**Sample Output:**
```text
.gitignore
app.conf
run-deploy.sh
```

### Tidy up

These ignored files are no longer needed:

```bash
rm -r logs
rm .env debug.tmp local.conf
```

---

## 10. DevOps use cases

Typical entries in an infrastructure repository.

**Input file** (`.gitignore` for a Terraform and Node project):
```text
# Terraform
.terraform/
*.tfstate
*.tfstate.*
*.tfvars

# Node
node_modules/

# secrets and keys
.env
*.pem
*.key
```

Terraform state and `.tfvars` files can contain secrets. Commit the `.terraform.lock.hcl` file, though: it pins provider versions.

---

## 11. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Added a rule for a tracked file | Git keeps tracking it | `git rm --cached file`, then commit |
| Deleted a committed secret and relaxed | It is still in history | **Rotate the secret** |
| Wrote `!file` under an ignored folder | The exception does nothing | Ignore `folder/*` instead of `folder/`, then add the exception |
| Forgot to commit `.gitignore` | Teammates commit junk | Commit it |
| Used `git add -f` casually | An ignored file is committed | Check the file before forcing |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **`.gitignore`** | The shared list of ignored names |
| **Ignored** | Git does not offer to add it |
| **`--cached`** | Act on Git's records, keep the disk file |
| **Rotate** | Replace a secret with a new one |

---

## 13. Try it yourself

1. Ignore every `*.bak` file, but keep `important.bak`.
2. Use `git check-ignore -v` to prove which rule matched.
3. Rename a file with `git mv` and read its history with `--follow`.

---

## 14. Quick recap

- `.gitignore` hides **untracked** files only.
- `git check-ignore -v` explains why a file is ignored.
- `git rm --cached` stops tracking but keeps the file.
- A committed secret must be **replaced**.

**Next page:** [07 Undoing things](07-undoing-things.md)
