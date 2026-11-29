# Git Hooks

> **Before this page:** you can commit and push (pages [04](04-three-areas.md) and [11](11-remote-repositories.md)), and read a short [shell script](../shell-script/README.md).
>
> **By the end of this page** Git runs your own checks before a commit or a push, and you know what hooks can and cannot protect.

---

## 1. Start with a problem: the broken script that reached the team

You commit a deploy script with a typing mistake in it. Nobody notices until the deployment fails. A computer could have caught it in one second. **Hooks** let Git run that check for you.

---

## 2. The big idea: checkpoints

A **hook** is a script that Git runs at a certain moment. For the hooks below, if the script ends with a [non-zero exit code](../shell-script/README.md), Git **stops** the action.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["git commit"] --> B{{"pre-commit<br/>passes?"}}
    B -- "no" --> X["Commit<br/>stopped"]
    B -- "yes" --> C{{"commit-msg<br/>passes?"}}
    C -- "no" --> X
    C -- "yes" --> D["Commit<br/>created"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ask fill:#FCF3CF,stroke:#B7950B,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class A info
    class B,C ask
    class D ok
    class X bad
```

| Hook | Runs | Typical check |
|------|------|---------------|
| `pre-commit` | Before a commit is made | Syntax, formatting, secrets |
| `commit-msg` | After you write the message | Message format |
| `pre-push` | Before a push sends data | Tests, protected branch names |
| `pre-receive` | On the **server**, before it accepts a push | Rules for everyone |

---

## 3. Look at the examples Git gives you

Work in an empty practice folder.

**Command:**
```bash
git init -q hooks-demo
cd hooks-demo
```

**Command:**
```bash
ls .git/hooks
```
**Sample Output:**
```text
applypatch-msg.sample
commit-msg.sample
fsmonitor-watchman.sample
post-update.sample
pre-applypatch.sample
pre-commit.sample
pre-merge-commit.sample
pre-push.sample
pre-rebase.sample
pre-receive.sample
prepare-commit-msg.sample
push-to-checkout.sample
update.sample
```

Files ending in `.sample` are **off**. A hook runs when a file has the exact hook name, such as `pre-commit`, and is **executable**. A hook can be written in any language the computer can run.

> **Git Bash on Windows** decides whether a hook can run partly by its first line, so always start a hook with `#!/bin/bash` or `#!/bin/sh`. The examples on this page were run on WSL2, not in Git Bash.

---

## 4. Do this with me: stop a broken script

`bash -n` reads a script and reports syntax errors **without running it**. This hook checks every `.sh` file that is staged.

Let's say we have this file `.git/hooks/pre-commit`:

**Input file** (`.git/hooks/pre-commit`):
```bash
#!/bin/bash
# Check the syntax of staged shell scripts.
status=0
while IFS= read -r file; do
  if ! git show ":$file" | bash -n; then
    echo "pre-commit: syntax error in $file"
    status=1
  fi
done < <(git diff --cached --name-only --diff-filter=ACM -- '*.sh')
exit $status
```

| Part | Why |
|------|-----|
| `git diff --cached --name-only` | Lists staged files |
| `--diff-filter=ACM` | Only added, copied or modified files, not deleted ones |
| `git show ":$file"` | Reads the **staged** version, which is what will be committed |

**Command:**
```bash
chmod +x .git/hooks/pre-commit
```

Now write a script with a mistake: the `fi` is missing.

Let's say we have this file `deploy.sh`:

**Input file** (`deploy.sh`):
```bash
#!/bin/bash
if [ -f app.conf ]; then
  echo "Deploying"
```

**Command:**
```bash
git add deploy.sh
git commit -m "Add deploy script"
```
**Sample Output:**
```text
bash: line 4: syntax error: unexpected end of file
pre-commit: syntax error in deploy.sh
```

**Command:**
```bash
git status --short
```
**Sample Output:**
```text
A  deploy.sh
```

The commit was **not** created, and your file is still staged. Fix it.

Let's say we have this file `deploy.sh`:

**Input file** (`deploy.sh`):
```bash
#!/bin/bash
if [ -f app.conf ]; then
  echo "Deploying"
fi
```

**Command:**
```bash
git add deploy.sh
git commit -m "Add deploy script"
```
**Sample Output:**
```text
[main (root-commit) 754865a] Add deploy script
 1 file changed, 4 insertions(+)
 create mode 100644 deploy.sh
```

---

## 5. Block likely secrets

This second version of the hook also refuses added lines that look like a password or key.

Let's say we have this file `.git/hooks/pre-commit`:

**Input file** (`.git/hooks/pre-commit`):
```bash
#!/bin/bash
status=0

while IFS= read -r file; do
  if ! git show ":$file" | bash -n; then
    echo "pre-commit: syntax error in $file"
    status=1
  fi
done < <(git diff --cached --name-only --diff-filter=ACM -- '*.sh')

if git diff --cached -U0 | grep -E '^\+.*(PASSWORD|SECRET|API_KEY)=.+' >/dev/null; then
  echo "pre-commit: a staged line looks like a secret"
  status=1
fi

exit $status
```

The value below is **made up** for practice. Never practise with a real one.

Let's say we have this file `settings.env`:

**Input file** (`settings.env`):
```text
DB_PASSWORD=not-a-real-password
```

**Command:**
```bash
git add settings.env
git commit -m "Add settings"
```
**Sample Output:**
```text
pre-commit: a staged line looks like a secret
```

**Command:**
```bash
git restore --staged settings.env
rm settings.env
```

> This pattern is **very simple**. It misses many secrets and can flag harmless lines. Real projects use a dedicated secret scanner. The point here is how a hook works.

---

## 6. `commit-msg`: a message rule

Git gives this hook one argument: the path of a file that holds the message. Our team wants every message to start with a ticket number such as `OPS-12:`.

Let's say we have this file `.git/hooks/commit-msg`:

**Input file** (`.git/hooks/commit-msg`):
```bash
#!/bin/bash
first_line=$(head -n 1 "$1")
if ! echo "$first_line" | grep -Eq '^(OPS-[0-9]+: |Merge |Revert )'; then
  echo "commit-msg: start the message with a ticket, for example: OPS-12: Fix timeout"
  exit 1
fi
```

**Command:**
```bash
chmod +x .git/hooks/commit-msg
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
PORT=8080
```

**Command:**
```bash
git add app.conf
git commit -m "add config"
```
**Sample Output:**
```text
commit-msg: start the message with a ticket, for example: OPS-12: Fix timeout
```

**Command:**
```bash
git commit -m "OPS-12: Add app config"
```
**Sample Output:**
```text
[main c40a302] OPS-12: Add app config
 1 file changed, 1 insertion(+)
 create mode 100644 app.conf
```

---

## 7. `pre-push`: a last check before sharing

Create a practice server, then add a hook that refuses a direct push to `main`.

**Command:**
```bash
git init -q --bare ../server.git
git remote add origin ../server.git
git push -q -u origin main
```

Git sends this hook one line on its input for each branch being pushed: local name, local ID, remote name and remote ID.

Let's say we have this file `.git/hooks/pre-push`:

**Input file** (`.git/hooks/pre-push`):
```bash
#!/bin/bash
while read -r local_ref local_id remote_ref remote_id; do
  if [ "$remote_ref" = "refs/heads/main" ]; then
    echo "pre-push: do not push to main directly. Push a branch and open a pull request."
    exit 1
  fi
done
```

**Command:**
```bash
chmod +x .git/hooks/pre-push
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
PORT=9090
```

**Command:**
```bash
git commit -qam "OPS-13: Change port"
git push
```
**Sample Output:**
```text
pre-push: do not push to main directly. Push a branch and open a pull request.
error: failed to push some refs to '../server.git'
```

Pushing a branch is allowed.

**Command:**
```bash
git push origin HEAD:refs/heads/feature/port
```
**Sample Output:**
```text
To ../server.git
 * [new branch]      HEAD -> feature/port
```

---

## 8. Skipping hooks, and why that matters

**Command:**
```bash
git push --no-verify
```
**Sample Output:**
```text
To ../server.git
   c40a302..0a8a170  main -> main
```

`--no-verify` skipped the `pre-push` hook, and the push reached `main`. It also skips `pre-commit` and `commit-msg` on `git commit`.

> **Local hooks are helpers, not security.** Anyone can skip or delete them. A rule that **must** hold belongs on the server: branch protection or rulesets on GitHub (page [13](13-pull-requests.md)), and required checks in CI.

---

## 9. A hook on the server

On a server that you run yourself, a `pre-receive` hook checks every push. Our practice server is just a folder, so we can try it. This one refuses a push that would **remove commits** from `main`.

Let's say we have this file `../server.git/hooks/pre-receive`:

**Input file** (`../server.git/hooks/pre-receive`):
```bash
#!/bin/bash
zero=0000000000000000000000000000000000000000
while read -r old new ref; do
  [ "$ref" = "refs/heads/main" ] || continue
  if [ "$new" = "$zero" ]; then
    echo "server: deleting main is not allowed"
    exit 1
  fi
  if [ "$old" != "$zero" ] && ! git merge-base --is-ancestor "$old" "$new"; then
    echo "server: rewriting main is not allowed"
    exit 1
  fi
done
```

**Command:**
```bash
chmod +x ../server.git/hooks/pre-receive
git reset -q --hard HEAD~1
git push --force --no-verify
```
**Sample Output:**
```text
remote: server: rewriting main is not allowed        
To ../server.git
 ! [remote rejected] main -> main (pre-receive hook declined)
error: failed to push some refs to '../server.git'
```

`--no-verify` skipped **your** hook, but not the server's. `git reset --hard` here only moved this practice branch back.

GitHub.com does not let you upload your own server hooks. Use its branch protection and rulesets instead.

---

## 10. Share hooks with your team

Files in `.git/hooks` are **not** committed or cloned. A common solution is to keep hooks in a normal folder and point Git at it.

**Command:**
```bash
git reset -q --hard origin/main
mkdir .githooks
cp .git/hooks/pre-commit .git/hooks/commit-msg .githooks/
git config core.hooksPath .githooks
git add .githooks
git commit -m "OPS-14: Share git hooks"
```
**Sample Output:**
```text
[main 1d7205c] OPS-14: Share git hooks
 2 files changed, 22 insertions(+)
 create mode 100755 .githooks/commit-msg
 create mode 100755 .githooks/pre-commit
```

Each teammate must run `git config core.hooksPath .githooks` **once** after cloning. Git does not do this automatically, because running scripts from a fresh clone would be dangerous.

> After this setting, Git ignores the hooks in `.git/hooks`. That includes the `pre-push` hook above. Read any hook before you enable it: it runs on **your** computer with **your** permissions.

On Windows, record the executable bit with `git update-index --chmod=+x .githooks/pre-commit` (see page [03](03-first-repository.md)).

---

## 11. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Forgot `chmod +x` | The hook does not run, and the commit or push goes ahead unchecked | Make it executable |
| Named the file `pre-commit.sh` | Git ignores it | Use the exact hook name |
| Saved the hook with Windows line endings | An error such as `bad interpreter` | Save with `LF`, and set it in `.gitattributes` |
| Checked the working file, not the staged one | Bad staged content slips through | Read it with `git show ":$file"` |
| Made `pre-commit` slow | People start using `--no-verify` | Keep it quick, and run long tests in CI |
| Trusted a local hook as security | It can be skipped | Enforce rules on the server and in CI |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Hook** | A script Git runs at a set moment |
| **Client-side hook** | Runs on your computer |
| **Server-side hook** | Runs where the push arrives |
| **`core.hooksPath`** | The folder where Git looks for hooks |

---

## 13. Try it yourself

1. Change the `commit-msg` rule to also require at least 10 characters after the ticket number. Test one short and one good message.
2. Add a check to `pre-commit` that refuses files larger than 1 MB. `git cat-file -s ":$file"` prints the staged size in bytes.
3. Why should the secret check not be your team's only protection?

<details>
<summary>Answer for exercise 3</summary>

Anyone can skip a local hook with `--no-verify`, or may never have enabled it. The pattern also misses many kinds of secrets.
</details>

---

## 14. Quick recap

- A hook is a script with an exact name. A **non-zero exit** stops the action.
- `pre-commit`, `commit-msg` and `pre-push` run on your computer.
- `--no-verify` skips them, so they are **helpers, not security**.
- Share them with a committed folder and `core.hooksPath`.

**Next page:** [20 Git in CI/CD](20-git-in-ci-cd.md)
