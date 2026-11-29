# Install and Configure Git

> **Before this page:** you have read page [01](01-what-is-git.md).
>
> **By the end of this page** Git is installed, it knows who you are, and you know where its settings are stored.

---

## 1. Start with a problem: "who made this commit?"

Every commit is signed with a name and an email. If you do not set them, Git either **refuses to commit** or **guesses** from your computer's user name and host name. A guess looks like `root@server01.localdomain`, which tells your team nothing. So we set them first.

---

## 2. Install Git

First check whether you already have it.

**Command:**
```bash
git --version
```
**Sample Output:**
```text
git version 2.34.1
```

Your number may differ. This series needs **Git 2.28 or newer**.

| System | How to install |
|--------|----------------|
| Ubuntu, Debian, WSL2 Ubuntu | `sudo apt update` then `sudo apt install git` |
| Fedora, RHEL family | `sudo dnf install git` |
| Windows | Install **Git for Windows** from [git-scm.com](https://git-scm.com/downloads). It includes **Git Bash** |
| macOS | `xcode-select --install`, or `brew install git` |

### Git Bash or WSL2?

On Windows you can use either one. They are **two separate Git installations**.

| | Git Bash | WSL2 |
|--|----------|------|
| What it is | A bash terminal that runs on Windows | A real Linux system running inside Windows |
| Settings file | In your Windows user folder | In your Linux home folder |
| Settings shared with the other | No | No |

So if you set your name in Git Bash, **WSL2 does not know it**. Configure each one you use. Do not switch between the two on the same project folder, because line endings and file permissions can show up as unexpected changes. In WSL2, keep projects in your Linux home folder, not under `/mnt/c`, where Git is much slower.

---

## 3. Tell Git who you are

> **Replace the example name and email with your own.** If you already use Git, check your current values before you change them: `git config --global --list`.

**Command:**
```bash
git config --global user.name "Dev Student"
git config --global user.email "dev@example.com"
git config --global init.defaultBranch main
git config --global core.editor "nano"
```

These commands print nothing when they succeed.

| Setting | What it does |
|---------|--------------|
| `user.name` | The name stored in your commits |
| `user.email` | The email stored in your commits. GitHub uses it to link commits to your account |
| `init.defaultBranch` | The name of the first branch in new repositories. GitHub uses `main` |
| `core.editor` | The editor Git opens when it needs text from you, here [nano](../linux/editors/nano.md) |

> **Privacy:** the email in a commit is visible to anyone who can read the repository. GitHub offers a private `noreply` address in your account's email settings.

Check the result.

**Command:**
```bash
git config --global --list
```
**Sample Output:**
```text
user.name=Dev Student
user.email=dev@example.com
init.defaultbranch=main
core.editor=nano
```

Git shows `init.defaultbranch` in lowercase. The middle and last parts of a setting name are not case-sensitive in simple names like this.

Ask for one setting.

**Command:**
```bash
git config user.name
```
**Sample Output:**
```text
Dev Student
```

---

## 4. Where settings live: three levels

| Level | Option | File | Applies to |
|-------|--------|------|------------|
| System | `--system` | Such as `/etc/gitconfig` | Every user on the machine |
| Global | `--global` | `~/.gitconfig` | All your repositories |
| Local | `--local`, the default when writing | `.git/config` in the repo | One repository |

**The closest level wins:** local beats global, and global beats system.

**How Git picks a value:** it uses the closest level that has the setting. For `user.email`, it checks this repository first.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A{{"Set in this<br/>repository?"}} -- "yes" --> L["Use local<br/>value"]
    A -- "no" --> B{{"Set for<br/>your user?"}}
    B -- "yes" --> G["Use global<br/>value"]
    B -- "no" --> S["Use system<br/>value, if any"]
    classDef ask fill:#FCF3CF,stroke:#B7950B,color:#000
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class A,B ask
    class L,G,S info
```

The global file is plain text. Let's look inside it.

**Input file** (`~/.gitconfig`, written by the commands above):
```text
[user]
	name = Dev Student
	email = dev@example.com
[init]
	defaultBranch = main
[core]
	editor = nano
```

### See which file each value came from

**Command:**
```bash
git config --list --show-origin
```
**Sample Output:**
```text
file:/home/devops/.gitconfig	user.name=Dev Student
file:/home/devops/.gitconfig	user.email=dev@example.com
file:/home/devops/.gitconfig	init.defaultbranch=main
file:/home/devops/.gitconfig	core.editor=nano
```

Your machine may show extra lines from a system file. This command is your best tool when Git behaves differently from what you expect.

---

## 5. Do this with me: a different email for one project

You use a work email in one repository only. (`git init` creates a repository. Page [03](03-first-repository.md) explains it.)

**Command:**
```bash
git init cfg-demo
cd cfg-demo
git config user.email "student@work.example.com"
git config user.email
git config --global user.email
```
**Sample Output:**
```text
Initialized empty Git repository in /home/devops/practice/cfg-demo/.git/
student@work.example.com
dev@example.com
```

Inside this repository the local value wins. The global value is unchanged. Show both, with their levels:

**Command:**
```bash
git config --show-origin --show-scope --get-all user.email
```
**Sample Output:**
```text
global	file:/home/devops/.gitconfig	dev@example.com
local	file:.git/config	student@work.example.com
```

Remove the local value, and the global one is used again.

**Command:**
```bash
git config --unset user.email
git config user.email
```
**Sample Output:**
```text
dev@example.com
```

---

## 6. Aliases: your own short commands

An **alias** is a nickname for a Git command.

**Command:**
```bash
git config --global alias.st "status"
git st
```
**Sample Output** (inside `cfg-demo`):
```text
On branch main

No commits yet

nothing to commit (create/copy files and use "git add" to track)
```

To remove it: `git config --global --unset alias.st`. Learn the full commands first. Aliases do not exist on a fresh server or CI runner.

Now leave the demo repository, so that the next page does not create one repository inside another:

```bash
cd ..
```

---

## 7. Line endings: Windows and Linux differ

Windows ends a line with two characters, `CRLF`. Linux uses one, `LF`. A shell script saved with `CRLF` can fail on Linux with an error such as `bad interpreter`.

| Setting | Meaning | Typical choice |
|---------|---------|----------------|
| `core.autocrlf true` | Convert to `CRLF` in your folder and back to `LF` in commits | Windows. Git for Windows often sets it during installation |
| `core.autocrlf input` | Convert `CRLF` to `LF` in commits only | Linux, macOS, WSL2 |

A better, shared solution is a `.gitattributes` file committed in the repository, because it works for **everyone**.

Let's say we have this file `.gitattributes`:

**Input file** (`.gitattributes`):
```text
* text=auto
*.sh text eol=lf
```

The first line lets Git normalise line endings of text files. The second says shell scripts always use `LF`, even on Windows.

---

## 8. Getting help

| Command | What you get |
|---------|--------------|
| `git help config` or `git config --help` | The full manual |
| `git config -h` | A short list of options in the terminal |
| `git help -a` | All Git commands |

---

## 9. Common mistakes at a glance

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Did not set a name and email | `Author identity unknown`, or commits with a guessed address | Set both with `git config --global` |
| Misspelled a setting such as `user.nam` | Git prints nothing and returns exit code `1` | Check with `git config --list` |
| Configured Git Bash only | WSL2 still has no identity | Configure each installation |
| Set `--global` for a work-only email | Personal projects use it too | Use the local level inside the work repo |
| Edited `~/.gitconfig` by hand and broke it | Git commands fail with a config error | Prefer `git config`, or fix the reported line |

This is the message when Git has no identity and is not allowed to guess:

```text
Author identity unknown

*** Please tell me who you are.

Run

  git config --global user.email "you@example.com"
  git config --global user.name "Your Name"

to set your account's default identity.
Omit --global to set the identity only in this repository.

fatal: no email was given and auto-detection is disabled
```

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Identity** | The name and email in your commits |
| **Global** | Settings for all your repositories |
| **Local** | Settings for one repository |
| **Alias** | Your nickname for a command |
| **CRLF / LF** | The two common line endings |

---

## 11. Try it yourself

1. Run `git config --list --show-origin` and find which file holds your email.
2. Create an alias `last` for `log -1`. You will try it after you make a commit on page 03.
3. In a practice repo, set a local `user.name`, check it, then unset it.

---

## 12. Quick recap

- Set `user.name` and `user.email` before your first commit.
- Levels: **system, global, local**. The closest one wins.
- `--show-origin` shows where a value came from.
- Git Bash and WSL2 are configured **separately**.

**Next page:** [03 Your first repository](03-first-repository.md)
