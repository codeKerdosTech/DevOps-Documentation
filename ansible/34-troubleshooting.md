# Troubleshooting

> **Before this page:** page [19](19-tags-check-debug.md).
>
> **By the end of this page** you can read an error, find where the fault is and fix it.

Errors are normal. The skill is not avoiding them, it is **reading** them. Ansible usually tells you the server, the task, the file and the line.

---

## 1. Start here

**Read the diagram from top to bottom.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 25, "rankSpacing": 30, "padding": 6}}}%%
flowchart TD
    A{"What do<br/>you see?"}
    A -- "UNREACHABLE" --> B["Cannot connect<br/>check name, user, key"]
    A -- "FAILED" --> C["Connected<br/>read msg and line"]
    A -- "no error,<br/>wrong result" --> D["Check hosts<br/>and variables"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class A a
    class B,C,D b
```

---

Run the commands on this page from `/work`, with the lab's own settings:

```bash
cd /work
export ANSIBLE_CONFIG=/work/ansible.cfg
```

---

## 2. UNREACHABLE

**Command:**
```bash
ansible web1 -m ping -e ansible_user=nobody_here
```
**Sample Output** (shortened):
```text
web1 | UNREACHABLE! => {
...
    "msg": "Task failed: Failed to connect to the host via ssh: nobody_here@web1: Permission denied (publickey,password).",
```

| Message contains | Look at |
|------------------|---------|
| `Could not resolve hostname` | The name or `ansible_host` |
| `Permission denied` | The user and the key |
| `Connection refused` or `timed out` | Is the server up, is port 22 open? |
| `Host key verification failed` | Page [25](25-ssh-and-become.md) |

Try the same login with plain `ssh`, and add `-vvv` to see what Ansible does.

---

## 3. FAILED

### The interpreter

**Command:**
```bash
ansible web1 -m ping -e ansible_python_interpreter=/usr/bin/no-python
```
**Sample Output** (shortened):
```text
    "msg": "The module interpreter '/usr/bin/no-python' was not found.",
```

The server needs Python at the path Ansible uses.

### Permission

**Command:**
```bash
ansible web1 -m apt -a 'name=curl state=latest update_cache=true'
```
**Sample Output** (the message):
```text
    "msg": "Failed to lock apt for exclusive operation: Failed to lock directory /var/lib/apt/lists/: E:Could not open lock file /var/lib/apt/lists/lock - open (13: Permission denied)"
```

`Permission denied` **inside** a task means you forgot `become`.

### A package that "does not exist"

```text
fatal: [db1]: FAILED! => {"changed": false, "msg": "No package matching 'redis-server' is available"}
```

The server's package list is empty or old. Use `update_cache: true`. Adding `cache_valid_time` can **skip** that update on a fresh server.

### A misspelled module or argument

**Input file** (`project/broken/module.yml`):
```yaml
---
- name: A module name with a typo
  hosts: web1
  tasks:
    - name: Install nginx
      ansible.builtin.aptt:
        name: nginx
```

**Command:**
```bash
ansible-playbook broken/module.yml
```
**Sample Output** (shortened):
```text
[ERROR]: couldn't resolve module/action 'ansible.builtin.aptt'. This often indicates a misspelling, missing collection, or incorrect module path.
Origin: /work/broken/module.yml:5:7
```

`/work/broken/module.yml:5:7` is **line 5, column 7**.

**Input file** (`project/broken/argument.yml`):
```yaml
---
- name: An argument name with a typo
  hosts: web1
  become: true
  gather_facts: false
  tasks:
    - name: Install nginx
      ansible.builtin.apt:
        nmae: nginx
```

**Command:**
```bash
ansible-playbook broken/argument.yml
```
The message begins `Unsupported parameters for (ansible.builtin.apt) module: nmae` and then lists the correct names.

### A missing file

**Input file** (`project/broken/missing-file.yml`):
```yaml
---
- name: A file that is not there
  hosts: web1
  gather_facts: false
  tasks:
    - name: Make a page
      ansible.builtin.template:
        src: no-such-page.j2
        dest: /tmp/page.html
        mode: "0644"
```

**Command:**
```bash
ansible-playbook broken/missing-file.yml
```
**Sample Output** (shortened):
```text
[ERROR]: Task failed: Could not find or access 'no-such-page.j2'
Searched in:
	/work/broken/templates/no-such-page.j2
	/work/broken/no-such-page.j2
```

It tells you **every place it looked**.

---

## 4. No error, but nothing happens

**Input file** (`project/broken/no-hosts.yml`):
```yaml
---
- name: The group name is wrong
  hosts: webservers
  tasks:
    - name: Say hello
      ansible.builtin.debug:
        msg: hello
```

**Command:**
```bash
ansible-playbook broken/no-hosts.yml
```
**Sample Output** (shortened):
```text
[WARNING]: Could not match supplied host pattern, ignoring: webservers
...
skipping: no hosts matched
```

The command still **succeeds**. A pipeline would show green while nothing was done. Read the warnings.

For a wrong value, ask where it comes from:

```bash
ansible-inventory --host web1
ansible web1 -m debug -a 'var=ansible_user'
```

---

## 5. The debugger

`debugger: on_failed` stops at a failed task and lets you look.

**Input file** (`project/broken/debugger.yml`):
```yaml
---
- name: Stop and look when a task fails
  hosts: web1
  gather_facts: false
  debugger: on_failed

  vars:
    package: nginxx

  tasks:
    - name: Install a package
      ansible.builtin.apt:
        name: "{{ package }}"
      become: true
```

**Command:**
```bash
ansible-playbook broken/debugger.yml
```

At the `(debug)>` prompt, type these one at a time:

```text
p task_vars["package"]
task_vars["package"] = "nginx"
update_task
redo
```

| Command | Does |
|---------|------|
| `p task.args` | Show the arguments the task used |
| `p task_vars["package"]` | Show a variable, here `'nginxx'` |
| `task_vars[...] = ...` | Change it |
| `update_task` | Build the task again with the new value |
| `redo` | Run it again |
| `c` or `q` | Continue, or quit |

The fix lasts only for this run. **Edit the file afterwards.**

---

## 6. The toolbox

| Option | Use |
|--------|-----|
| `--syntax-check` | Is the file readable? |
| `--list-hosts`, `--list-tasks` | What would run, and where? |
| `--check --diff` | What would change? |
| `--limit web1` | Try one server |
| `--start-at-task "Name"` | Continue from a task |
| `-vvv` | Show the details |
| `ansible-config dump --only-changed` | Which settings are active? |

---

## 7. Try it yourself

1. `UNREACHABLE` or `FAILED`: which one means the login worked?
2. A task fails with `Permission denied`, but `ping` works. What is missing?
3. A playbook succeeds and changes nothing on any server. What do you check first?

<details>
<summary>Answers</summary>

1. `FAILED`
2. `become: true`
3. The `hosts:` line, with `--list-hosts`.

</details>

---

## 8. Quick recap

- `UNREACHABLE` is about the connection, `FAILED` is about the task.
- Read the **message**, then the **file and line**.
- A green run can still do nothing. Read the warnings.

**Next page:** [35 Beyond the lab](35-beyond-the-lab.md)
