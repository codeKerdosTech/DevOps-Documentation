# The Settings File, `ansible.cfg`

> **Before this page:** page [04](04-inventory-and-ad-hoc.md). You have run ad-hoc commands.
>
> **By the end of this page** you know why you never had to say where the inventory is, which settings file wins, and how to avoid a trap that confuses many beginners.

You typed `ansible all -m ping` and Ansible found your servers. **You never told it where the list was.** Or did you?

---

## 1. Our settings file

**Input file** (`project/ansible.cfg`):
```ini
[defaults]
inventory = inventory.ini
# Lab only: the practice servers are rebuilt often, so do not check their SSH identity.
host_key_checking = False
# Find Python on the servers without printing a warning about it
interpreter_python = auto_silent
```

| Line | Meaning |
|------|---------|
| `[defaults]` | The section for general settings |
| `inventory = inventory.ini` | Where the list of servers is |
| `host_key_checking = False` | Do not ask "do you trust this server?" **Lab only** |
| `interpreter_python = auto_silent` | Find Python on each server without a warning |

On a real network, leave host key checking **on**. It protects you from connecting to a fake server.

---

## 2. Which file does Ansible use?

It looks in four places and uses **only the first one it finds**. The files are **not** combined.

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 15, "rankSpacing": 20, "padding": 6}}}%%
flowchart LR
    A["1. ANSIBLE_CONFIG<br/>variable"] --> B["2. ansible.cfg<br/>this folder"]
    B --> C["3. ~/.ansible.cfg<br/>your home"]
    C --> D["4. /etc/ansible/<br/>ansible.cfg"]
    classDef a fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class A a
    class B,C,D b
```

Ask Ansible which one it chose:

**Command:**
```bash
ansible --version | head -2
```
**Sample Output:**
```text
ansible [core 2.21.7]
  config file = /work/ansible.cfg
```

And which settings differ from the defaults:

**Command:**
```bash
ansible-config dump --only-changed
```
**Sample Output:**
```text
CONFIG_FILE() = /work/ansible.cfg
DEFAULT_HOST_LIST(/work/ansible.cfg) = ['/work/inventory.ini']
HOST_KEY_CHECKING(/work/ansible.cfg) = False
INTERPRETER_PYTHON(/work/ansible.cfg) = auto_silent

GALAXY_SERVERS:
```

The brackets show **where** each value came from.

---

## 3. The trap: a folder anyone can write to

If a folder is writable by **everyone**, Ansible **ignores** an `ansible.cfg` found in it, because someone else could have put a harmful file there. Folders shared from Windows often look like this.

Our lab sets `ANSIBLE_CONFIG`, so it works. If your `project` folder is shared from Windows, you can see the trap by switching that variable off for one command:

**Command:**
```bash
env -u ANSIBLE_CONFIG ansible all -m ping
```
**Sample Output** (the warnings, shortened):
```text
[WARNING]: Ansible is being run in a world writable directory (/work), ignoring it as an ansible.cfg source.
[WARNING]: No inventory was parsed, only implicit localhost is available
```

No settings file, so no inventory, so **no servers**. On Linux or macOS your folder is probably not world-writable, and the ping simply works. When you see this warning at work, fix the folder permissions or set `ANSIBLE_CONFIG`.

---

## 4. Change a setting for one run

An environment variable or a command option beats the file.

**Command:**
```bash
ANSIBLE_FORKS=1 ansible-config dump --only-changed
```
**Sample Output:**
```text
CONFIG_FILE() = /work/ansible.cfg
DEFAULT_FORKS(env: ANSIBLE_FORKS) = 1
DEFAULT_HOST_LIST(/work/ansible.cfg) = ['/work/inventory.ini']
HOST_KEY_CHECKING(/work/ansible.cfg) = False
INTERPRETER_PYTHON(/work/ansible.cfg) = auto_silent

GALAXY_SERVERS:
```

**Forks** is how many servers Ansible works on at the same time. The default is 5.

| You want | Do this |
|----------|---------|
| Another inventory | `ansible all -i other.ini -m ping` |
| Another number of forks | `ansible all -f 10 -m ping` |
| See every possible setting | `ansible-config list` |
| Create a sample file with every setting commented out | `ansible-config init --disabled > sample.cfg` |

---

## 5. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Expecting two config files to merge | Only the first found is used | Keep one per project |
| Running from another folder | A different file, or none | `cd` into the project first |
| World-writable project folder | The file is ignored | Fix permissions or set `ANSIBLE_CONFIG` |
| Copying `host_key_checking = False` to production | You may connect to a fake server | Leave it on |

---

## 6. Try it yourself

1. Which command shows the settings file in use?
2. Create `other.ini` that contains only `web1`, and ping with it.
3. Why did `ansible` work from `/work` without `-i`?

<details>
<summary>Answers</summary>

1. `ansible --version`
2. Run these. Only `web1` answers. `-e` supplies the login user, because the new file does not set it.

```bash
echo web1 > other.ini
ansible all -i other.ini -m ping -e ansible_user=deploy
rm other.ini
```

3. `ansible.cfg` contains `inventory = inventory.ini`.

</details>

---

## 7. Quick recap

- `ansible.cfg` holds project settings such as the inventory path.
- Ansible uses the **first** file found: `ANSIBLE_CONFIG`, this folder, your home, `/etc/ansible`.
- A **world-writable** folder's `ansible.cfg` is ignored.
- `ansible-config dump --only-changed` shows what is in effect and where it came from.

**Next page:** [06 YAML from zero](06-yaml-from-zero.md)
