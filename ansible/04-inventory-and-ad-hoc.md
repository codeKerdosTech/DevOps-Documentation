# Inventory and Ad-hoc Commands

> **Before this page:** page [03](03-build-the-lab.md). Your lab is running and you are inside the control machine.
>
> **By the end of this page** you can tell Ansible which servers exist, choose some of them, and run real jobs with one line.

Your manager asks: "Which Linux version are the web servers on? And put a welcome message on both." Two requests, a few one-line commands, and no playbook to write.

---

## 1. The inventory: your list of servers

**Input file** (`project/inventory.ini`):
```ini
[web]
web1
web2

[db]
db1

[all:vars]
ansible_user=deploy
```

| Line | Meaning |
|------|---------|
| `[web]` | A **group** named `web`. The lines below are its servers |
| `[db]` | A second group |
| `[all:vars]` | Settings for **every** server |
| `ansible_user=deploy` | Log in as the user `deploy` |

Two groups always exist: **`all`** (every server) and **`ungrouped`** (servers in no group).

**Command:**
```bash
ansible-inventory --graph
```
**Sample Output:**
```text
@all:
  |--@ungrouped:
  |--@web:
  |  |--web1
  |  |--web2
  |--@db:
  |  |--db1
```

**Read the diagram from left to right.** It is the same list as a picture.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    ALL["all"] --> WEB["web"]
    ALL --> DB["db"]
    WEB --> W1["web1"]
    WEB --> W2["web2"]
    DB --> D1["db1"]
    classDef g fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef h fill:#D6EAF8,stroke:#2874A6,color:#000
    class ALL,WEB,DB g
    class W1,W2,D1 h
```

---

## 2. Choose your servers

The word after `ansible` is a **pattern**. `--list-hosts` shows who it matches **without doing anything**, which is a good safety habit.

**Command:**
```bash
ansible web --list-hosts
ansible 'all:!db' --list-hosts
```
**Sample Output:**
```text
  hosts (2):
    web1
    web2
  hosts (2):
    web1
    web2
```

| Pattern | Matches |
|---------|---------|
| `all` | Every server |
| `web` | The group `web` |
| `web1` | One server |
| `web:db` | Both groups |
| `'all:!db'` | All **except** `db`. Keep the quotes, or your shell reads `!` itself |

A name that matches nothing is **not** an error. You get `[WARNING]: No hosts matched, nothing to do`.

---

## 3. An ad-hoc command

One task, typed directly.

```text
ansible   web   -m apt   -a "name=tree state=present"   --become
          who   module   what you want                  as root
```

| Part | Meaning |
|------|---------|
| `web` | Which servers |
| `-m apt` | Which **module**. Without `-m`, the module is `command` |
| `-a "..."` | The module's **arguments** |
| `--become` | Do it as `root`, using `sudo` |

**Command:**
```bash
ansible all -a hostname
```
**Sample Output:**
```text
web1 | CHANGED | rc=0 >>
web1
db1 | CHANGED | rc=0 >>
db1
web2 | CHANGED | rc=0 >>
web2
```

`rc=0` is the command's exit code: success. It says `CHANGED` because Ansible cannot know whether a free-form command changed anything, so it assumes it did.

### 3.1 `--become`: being root

**Command:**
```bash
ansible web -a whoami
ansible web -a whoami --become
```
**Sample Output:**
```text
web1 | CHANGED | rc=0 >>
deploy
web2 | CHANGED | rc=0 >>
deploy
web1 | CHANGED | rc=0 >>
root
web2 | CHANGED | rc=0 >>
root
```

### 3.2 `command` or `shell`?

`command` runs one program **without a shell**, so pipes and `>` do not work.

**Command:**
```bash
ansible web1 -a 'cat /etc/os-release | head -2'
```
**Sample Output** (shortened):
```text
web1 | FAILED | rc=1 >>
cat: invalid option -- '2'
```

The `|`, `head` and `-2` were given to `cat` as ordinary words. The `shell` module runs the line through a shell:

**Command:**
```bash
ansible web1 -m shell -a 'cat /etc/os-release | head -2'
```
**Sample Output:**
```text
web1 | CHANGED | rc=0 >>
PRETTY_NAME="Debian GNU/Linux 12 (bookworm)"
NAME="Debian GNU/Linux"
```

> Use a **real module** whenever one exists. Use `command` next, and `shell` only when you need the shell.

---

## 4. Real modules, and the magic of running twice

### 4.1 Install a package

Without `--become` it fails, because only root may install.

**Command:**
```bash
ansible web -m apt -a 'name=tree state=present update_cache=true'
```
**Sample Output** (shortened, one server shown):
```text
web1 | FAILED! => {
    "changed": false,
    "msg": "Failed to lock apt for exclusive operation: ... (13: Permission denied)"
}
```

**Command:**
```bash
ansible web -m apt -a 'name=tree state=present update_cache=true' --become
```
**Sample Output** (shortened, one server shown):
```text
web1 | CHANGED => {
    ...
    "changed": true,
    ...
}
```

Now run it again, without refreshing the package list:

**Command:**
```bash
ansible web -m apt -a 'name=tree state=present' --become
```
**Sample Output** (shortened, one server shown):
```text
web1 | SUCCESS => {
    ...
    "changed": false
}
```

**This is idempotency.** The first run installed `tree`. The second run saw it was there and did nothing.

| Argument | Meaning |
|----------|---------|
| `state=present` | The package must be installed. Any version will do |
| `state=latest` | The package must be at the newest version, as on page [01](01-why-ansible.md) |
| `update_cache=true` | Refresh the package list first, like `apt-get update` |

### 4.2 Copy a file

**Command** (make the file, then send it):
```bash
echo 'Welcome to our shop' > motd.txt
ansible web -m copy -a 'src=motd.txt dest=/etc/motd mode=0644' --become
ansible web -a 'cat /etc/motd'
```
**Sample Output** (of the last command):
```text
web1 | CHANGED | rc=0 >>
Welcome to our shop
web2 | CHANGED | rc=0 >>
Welcome to our shop
```

Run the `copy` line once more. This time it says `"changed": false`.

### 4.3 Ask a server about itself

The `setup` module collects **facts**.

**Command:**
```bash
ansible web1 -m setup -a 'filter=ansible_distribution*'
```
**Sample Output** (shortened):
```text
web1 | SUCCESS => {
    "ansible_facts": {
        "ansible_distribution": "Debian",
        ...
        "ansible_distribution_release": "bookworm",
        "ansible_distribution_version": "12.15",
        ...
    },
    "changed": false
}
```

Both of your manager's requests are done.

---

## 5. Read the colours

| Colour | Word | Meaning |
|--------|------|---------|
| Green | `SUCCESS` | Fine, nothing changed |
| Yellow | `CHANGED` | Fine, something changed |
| Red | `FAILED` | Connected, but the task did not work |
| Red | `UNREACHABLE` | Could not even connect |

**Command** (log in with a user that does not exist):
```bash
ansible web1 -m ping -e ansible_user=nobody_here
```
**Sample Output** (shortened):
```text
web1 | UNREACHABLE! => {
    "changed": false,
    "msg": "Task failed: Failed to connect to the host via ssh: nobody_here@web1: Permission denied (publickey,password).",
    "unreachable": true
}
```

**Read the diagram from left to right.** It tells you where to look when something is red.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    R["Red result"] --> Q{"Which word?"}
    Q -- "UNREACHABLE" --> U["Check name, network,<br/>user and SSH key"]
    Q -- "FAILED" --> F["Read msg, then check<br/>arguments and become"]
    classDef r fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    class R r
    class Q,U,F a
```

---

## 6. Clean up

```bash
ansible web -m apt -a 'name=tree state=absent' --become
ansible web -m file -a 'path=/etc/motd state=absent' --become
rm motd.txt
```

`state=absent` means "this must not exist". To look up any module's arguments, run `ansible-doc` with its name, for example `ansible-doc apt`.

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Forgetting `--become` | `Permission denied` | Add `--become` |
| Using `command` with a pipe or `>` | Strange errors | Use `-m shell`, or a real module |
| Writing `!` without quotes | The shell changes your command | `'all:!db'` |
| Testing on `all` first | A mistake reaches every server | Try one server, then the group |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Inventory** | The list of servers |
| **Group** | A named set of servers |
| **Pattern** | How you choose servers |
| **Ad-hoc command** | A single task without a file |
| **Become** | Switch to root for the task |
| **Facts** | Information Ansible collects about a server |

---

## 9. Try it yourself

1. Which command lists every server except `web1`, without doing anything?
2. Show the free disk space of the database server.
3. Make sure a folder `/opt/shop` exists on both web servers. Use the `file` module. Run it twice.
4. Remove that folder.

<details>
<summary>Answers</summary>

```bash
ansible 'all:!web1' --list-hosts
ansible db -a 'df -h /'
ansible web -m file -a 'path=/opt/shop state=directory' --become
ansible web -m file -a 'path=/opt/shop state=absent' --become
```

In question 3 the first run says `"changed": true` and the second `"changed": false`.

</details>

---

## 10. Quick recap

- The **inventory** lists servers in **groups**.
- `ansible PATTERN -m MODULE -a "ARGS"` runs one task. Add `--become` for root.
- Real modules are **idempotent**. `command` and `shell` cannot know what they changed.
- `UNREACHABLE` is a connection problem. `FAILED` is a task problem.

**Next page:** [05 The settings file, `ansible.cfg`](05-ansible-cfg.md)
