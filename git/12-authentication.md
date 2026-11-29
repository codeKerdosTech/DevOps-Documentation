# Authentication with GitHub

> **Before this page:** you have read page [11](11-remote-repositories.md). To try the GitHub steps you need a GitHub account.
>
> **By the end of this page** you can choose between SSH and HTTPS, set up either one, and keep credentials safe.

> **What was tested:** the local commands and their outputs on this page were run for real. Steps on the **GitHub website** and connections **to GitHub** were **not** run while writing it. GitHub changes its screens from time to time, so check [GitHub's authentication documentation](https://docs.github.com/en/authentication) if something looks different.

---

## 1. Start with a problem: GitHub asks "who are you?"

Anyone can read a public repository. To **push**, or to read a private one, you must prove who you are. GitHub **does not accept your account password** for Git operations.

---

## 2. The big idea: two doors

| | **SSH** | **HTTPS** |
|--|---------|-----------|
| Address looks like | `git@github.com:owner/repo.git` | `https://github.com/owner/repo.git` |
| You prove identity with | A **key pair** | A **token**, or a browser sign-in through a credential manager |
| Setup | Create a key once, add it to GitHub | A credential helper stores the token |
| Network | Port 22, sometimes blocked by office networks | Port 443, usually allowed |

**Follow the arrows:** pick one door. Both lead to the same repository.

```mermaid
flowchart TD
    A["You run git push"] --> B{"Remote address<br/>type"}
    B -- SSH --> C["Private key on your machine<br/>matches public key on GitHub"]
    B -- HTTPS --> D["Token from a<br/>credential helper"]
    C --> E["GitHub accepts"]
    D --> E
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef dec fill:#FFC312,stroke:#E1A100,stroke-width:2px,color:#222
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A start
    class B dec
    class C,D proc
    class E ok
```

---

## 3. SSH: create a key pair

A key pair has two files. The **public** key is like a padlock you can give to anyone. The **private** key is the only thing that opens it. See also [ssh](../linux/networking/ssh.md).

> **Check first:** run `ls ~/.ssh`. If a key already exists, **do not overwrite it**. Choose another file name.

Create the folder if it is missing:

**Command:**
```bash
mkdir -p ~/.ssh
chmod 700 ~/.ssh
```

**Command:**
```bash
ssh-keygen -t ed25519 -C "dev@example.com" -f ~/.ssh/id_ed25519_demo
```
**What you see in the terminal** (it asks for a passphrase twice. Typing is hidden. The prompts are not shown here, because the test run passed a passphrase on the command line):
```text
Generating public/private ed25519 key pair.
Your identification has been saved in /home/devops/.ssh/id_ed25519_demo
Your public key has been saved in /home/devops/.ssh/id_ed25519_demo.pub
The key fingerprint is:
SHA256:rXN/1E3t/euJVy7xoV3NWELtlBqdL3/mOVW9unQjKjo dev@example.com
The key's randomart image is:
+--[ED25519 256]--+
|              ..o|
|             ..+o|
|             .oo+|
|         .   .o O|
|        S .    @*|
|         .    +o#|
|        o .  ++OO|
|       E + .oo*=B|
|       .o ...++=o|
+----[SHA256]-----+
```

| Option | Meaning |
|--------|---------|
| `-t ed25519` | A modern key type |
| `-C` | A comment to help you recognise the key |
| `-f` | The file name |

**Use a passphrase.** It protects the key if someone copies the file. Your keys will be different from this page.

**Command:**
```bash
ls -l ~/.ssh
```
**Sample Output** (owner names and dates will differ):
```text
total 8
-rw------- 1 devops devops 464 Nov 29 14:55 id_ed25519_demo
-rw-r--r-- 1 devops devops  97 Nov 29 14:55 id_ed25519_demo.pub
```

The private key is readable **only by you**.

**Command** (the **public** key, the one ending in `.pub`):
```bash
cat ~/.ssh/id_ed25519_demo.pub
```
**Sample Output:**
```text
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOaTsO9BLS8Mjikoq7Zx5Y8ozrvVMn/AXykiZe5i0Y+J dev@example.com
```

> **Never share, paste or commit the file without `.pub`.** If a private key leaks, remove its public key from GitHub and create a new pair.

Show its fingerprint, which you can compare with the one GitHub shows:

**Command:**
```bash
ssh-keygen -lf ~/.ssh/id_ed25519_demo.pub
```
**Sample Output:**
```text
256 SHA256:rXN/1E3t/euJVy7xoV3NWELtlBqdL3/mOVW9unQjKjo dev@example.com (ED25519)
```

---

## 4. Add the public key to GitHub

1. Copy the **whole line** from the `.pub` file.
2. On GitHub open **Settings**, then **SSH and GPG keys**.
3. Choose **New SSH key**, give it a title such as `work laptop`, keep the type **Authentication Key**, paste and save.

---

## 5. Tell SSH which key to use

Needed because our file has a non-default name.

**Input file** (`~/.ssh/config`):
```text
Host github.com
  User git
  IdentityFile ~/.ssh/id_ed25519_demo
  IdentitiesOnly yes
```

If the file already exists, **add** this block. Do not replace the file.

**Command** (shows the settings SSH would use, without connecting):
```bash
ssh -F ~/.ssh/config -G github.com | grep -E "^(user|identityfile|identitiesonly|hostname|port) "
```
**Sample Output:**
```text
user git
hostname github.com
port 22
identitiesonly yes
identityfile ~/.ssh/id_ed25519_demo
```

An `ssh-agent` remembers your unlocked key, so you type the passphrase once per session:

```bash
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/id_ed25519_demo
```

### Test the connection (not run for this page)

```bash
ssh -T git@github.com
```

The first time, SSH asks you to confirm GitHub's host key. **Compare the fingerprint** with [the ones GitHub publishes](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints) before typing `yes`. On success GitHub replies with a greeting that includes your user name and says that it does not provide shell access.

---

## 6. Point a repository at GitHub

Create an **empty** repository on GitHub (no README), then set the address. Replace `your-username` with your own.

**Command:**
```bash
git remote set-url origin git@github.com:your-username/deploy-app.git
git remote -v
```
**Sample Output:**
```text
origin	git@github.com:your-username/deploy-app.git (fetch)
origin	git@github.com:your-username/deploy-app.git (push)
```

To switch to HTTPS:

**Command:**
```bash
git remote set-url origin https://github.com/your-username/deploy-app.git
git remote -v
```
**Sample Output:**
```text
origin	https://github.com/your-username/deploy-app.git (fetch)
origin	https://github.com/your-username/deploy-app.git (push)
```

> **Practising the rest of the series locally?** Point `origin` back at your practice server: `git remote set-url origin ../server.git`. Pages 13 to 17 expect it.

---

## 7. HTTPS: tokens and credential helpers

With HTTPS, when Git asks for a password you give a **personal access token**. On GitHub: **Settings**, **Developer settings**, **Personal access tokens**.

| Rule | Why |
|------|-----|
| Prefer **fine-grained** tokens | Limit them to chosen repositories and permissions |
| Give the **fewest permissions** needed | Less damage if it leaks |
| Set an **expiry date** | Old tokens stop working |
| Treat it like a password | Anyone holding it can act as you, within its permissions |

A **credential helper** saves you from typing it each time.

| Helper | Where the secret is kept | Good for |
|--------|--------------------------|----------|
| **Git Credential Manager** (`manager`) | The operating system's secure store. Can sign in through the browser | Windows. Git for Windows commonly sets it up |
| `cache --timeout=3600` | In memory, for the given seconds | Linux and WSL2 sessions |
| `store` | A **plain text** file in your home folder | **Avoid it** |

**Command:**
```bash
git config --global credential.helper "cache --timeout=3600"
git config --global --get credential.helper
```
**Sample Output:**
```text
cache --timeout=3600
```

In Git Bash, check what is already set with `git config --show-origin --get-all credential.helper` before changing anything. On the machine used to write this series, the system setting was `manager`.

> The `cache` helper is not for Windows Git Bash. WSL2 users can also point WSL's Git at the Windows Credential Manager. See the [Git Credential Manager documentation](https://github.com/git-ecosystem/git-credential-manager).

> **Never put a token in a URL**, such as `https://TOKEN@github.com/...`. It is saved in `.git/config`, shell history and CI logs.

---

## 8. DevOps use cases: machines that need access

| Need | Preferred choice |
|------|------------------|
| A GitHub Actions job working with its own repository | The built-in `GITHUB_TOKEN`, with minimal `permissions` |
| One server that only needs to **read** one repository | A **deploy key** (read-only unless you allow writes) |
| Automation across several repositories | A **GitHub App** installation token, which is short-lived |
| A person on a laptop | SSH key or Credential Manager |

Avoid putting a **person's** token on a server. When that person leaves, the automation breaks, and the token may have far more access than the job needs.

---

## 9. Common mistakes at a glance

These messages come from GitHub or SSH. Their wording was not captured in a test run, so yours may differ.

| Message contains | Likely cause | Fix |
|------------------|--------------|-----|
| `Permission denied (publickey)` | The key is not added to GitHub, or SSH uses another key | Check `~/.ssh/config`, run `ssh -vT git@github.com` |
| `Authentication failed` | Password used, or the token expired | Create a new token, clear the old stored one |
| `Repository not found` | Wrong address, **or no access** to a private repo | Check the URL and your account |
| `UNPROTECTED PRIVATE KEY FILE` | Others can read the key | `chmod 600 ~/.ssh/id_ed25519_demo` |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Public key** | The half you give to GitHub |
| **Private key** | The half that never leaves your machine |
| **Passphrase** | A password that protects the private key |
| **Token** | A limited, revocable password for tools |
| **Credential helper** | The tool that remembers your token |

---

## 11. Try it yourself

1. Create a practice key with a new file name and read its fingerprint.
2. Which of the two files may you share?
3. Check which credential helper your Git Bash and your WSL2 use. Are they the same?

---

## 12. Quick recap

- SSH uses a **key pair**. HTTPS uses a **token**.
- Share only the `.pub` file, and protect the private key with a passphrase.
- Give tokens few permissions and an expiry date, and never place them in URLs.

**Next page:** [13 Pull requests](13-pull-requests.md)
