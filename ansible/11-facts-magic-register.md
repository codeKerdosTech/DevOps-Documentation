# Facts, Magic Variables and register

> **Before this page:** page [10](10-variables.md).
>
> **By the end of this page** your playbooks can find out things for themselves: about the server, about other servers, and about what a task just did.

Your web servers must know the database's address. You could type it in by hand, and it would be wrong the day the database moves. Ansible can **ask** instead.

---

## 1. Three sources of information

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    F["Facts<br/>about a server"] --> P["Your<br/>playbook"]
    M["Magic variables<br/>about the inventory"] --> P
    R["register<br/>result of a task"] --> P
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class F,M,R a
    class P b
```

---

## 2. Facts

`Gathering Facts`, the first task you saw in every playbook, collects details about each server.

**Input file** (`project/facts.yml`):
```yaml
---
- name: What do we know about each server?
  hosts: all

  tasks:
    - name: Show a few facts
      ansible.builtin.debug:
        msg: >-
          {{ ansible_facts['distribution'] }} {{ ansible_facts['distribution_version'] }},
          {{ ansible_facts['processor_vcpus'] }} CPUs,
          {{ ansible_facts['memtotal_mb'] }} MB of memory
```

**Command:**
```bash
ansible-playbook facts.yml
```
**Sample Output** (one server, your numbers will differ):
```text
ok: [web1] => {
    "msg": "Debian 12.15, 16 CPUs, 7609 MB of memory"
}
```

To see all the facts, run `ansible web1 -m setup`. It is over a thousand lines, so filter it:

**Command:**
```bash
ansible web1 -m setup -a 'filter=ansible_default_ipv4'
```
**Sample Output** (shortened, your addresses will differ):
```text
web1 | SUCCESS => {
    "ansible_facts": {
        "ansible_default_ipv4": {
            "address": "172.19.0.4",
            "alias": "eth0",
            ...
        },
```

In a playbook, write `ansible_facts['default_ipv4']['address']`: the same name **without** the `ansible_` at the front. Older playbooks use `ansible_distribution` and the like. Newer Ansible versions are moving away from that, so use `ansible_facts[...]`.

If a playbook needs no facts, `gather_facts: false` makes it faster.

---

## 3. Facts of your own

A server can describe itself. Put a file ending in `.fact` in `/etc/ansible/facts.d/`, and Ansible reads it.

**Input file** (`project/shop.fact`):
```ini
[general]
role=frontend
tier=gold
```

**Input file** (`project/custom-facts.yml`):
```yaml
---
- name: Give a server facts of our own
  hosts: web1
  become: true

  tasks:
    - name: The facts folder exists
      ansible.builtin.file:
        path: /etc/ansible/facts.d
        state: directory
        mode: "0755"

    - name: Put our fact file there
      ansible.builtin.copy:
        src: shop.fact
        dest: /etc/ansible/facts.d/shop.fact
        mode: "0644"

    - name: Collect facts again
      ansible.builtin.setup:

    - name: Read our fact
      ansible.builtin.debug:
        msg: "{{ ansible_facts['ansible_local']['shop']['general']['role'] }}"
```

**Command:**
```bash
ansible-playbook custom-facts.yml
```
**Sample Output** (the message):
```text
    "msg": "frontend"
```

`setup` collects the facts again, because the file did not exist when the play started. Your facts appear under `ansible_local`.

---

## 4. register: keep a task's answer

**Input file** (`project/peek.yml`):
```yaml
---
- name: Look inside a registered variable
  hosts: web1
  gather_facts: false

  tasks:
    - name: Read the Debian version
      ansible.builtin.command: cat /etc/debian_version
      register: version_result
      changed_when: false

    - name: Show everything we got
      ansible.builtin.debug:
        var: version_result
```

**Command:**
```bash
ansible-playbook peek.yml
```
**Sample Output** (shortened):
```text
    "version_result": {
        ...
        "changed": false,
        ...
        "rc": 0,
        ...
        "stdout": "12.15",
        "stdout_lines": [
            "12.15"
        ]
    }
```

| Key | Meaning |
|-----|---------|
| `stdout` | What the command printed, as one text |
| `stdout_lines` | The same, as a list of lines |
| `rc` | Exit code. 0 means success |
| `changed` | Whether the task changed something |

**Each module returns different keys.** When unsure, print the whole variable with `debug` and `var:`.

### Use the answer

**Input file** (`project/register.yml`):
```yaml
---
- name: Keep an answer and use it
  hosts: web
  gather_facts: false

  tasks:
    - name: Look for the home page
      ansible.builtin.stat:
        path: /var/www/html/index.html
      register: home_page

    - name: Say what we found
      ansible.builtin.debug:
        msg: "Home page exists: {{ home_page.stat.exists }}"

    - name: Read the list of accounts
      ansible.builtin.command: getent passwd
      register: accounts
      changed_when: false

    - name: Count them
      ansible.builtin.set_fact:
        account_count: "{{ accounts.stdout_lines | length }}"

    - name: Report
      ansible.builtin.debug:
        msg: "{{ inventory_hostname }} has {{ account_count }} accounts"
```

**Command:**
```bash
ansible-playbook register.yml
```
**Sample Output** (the messages for web1):
```text
    "msg": "Home page exists: True"
    "msg": "web1 has 21 accounts"
```

`set_fact` creates a new variable while the playbook runs. Each server gets **its own** copy.

---

## 5. Magic variables

Ansible always provides these.

| Variable | Holds |
|----------|-------|
| `inventory_hostname` | This server's name in the inventory |
| `group_names` | The groups this server is in |
| `groups` | All groups and their servers |
| `hostvars` | The variables and facts of **every** server |

**Input file** (`project/magic.yml`):
```yaml
---
- name: Learn about the database server
  hosts: db

- name: Tell the web servers where the database is
  hosts: web

  tasks:
    - name: Use magic variables
      ansible.builtin.debug:
        msg: >-
          I am {{ inventory_hostname }} in {{ group_names }}.
          Database {{ groups['db'][0] }} is at
          {{ hostvars['db1']['ansible_facts']['default_ipv4']['address'] }}
```

**Command:**
```bash
ansible-playbook magic.yml
```
**Sample Output** (the messages, your address will differ):
```text
    "msg": "I am web1 in ['web']. Database db1 is at 172.19.0.3"
    "msg": "I am web2 in ['web']. Database db1 is at 172.19.0.3"
```

**Why is there a play with no tasks?** `hostvars` only knows the facts of a server after they have been gathered. The first play does nothing except gather the facts of `db1`.

---

## 6. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Using another server's facts before gathering them | An error saying the value does not exist | Add a play for that group first |
| `gather_facts: false`, then using `ansible_facts` | The fact is missing | Remove that line |
| Printing `result.stdout` of a module that has none | An error | Print the whole variable first |

---

## 7. Try it yourself

1. Print each server's short host name from the facts.
2. Find out whether `/etc/motd` exists on the web servers, and print the answer.
3. Which magic variable lists the groups of the current server?

<details>
<summary>Answers</summary>

1.

```yaml
---
- name: Print the host names
  hosts: all

  tasks:
    - name: Show the name
      ansible.builtin.debug:
        msg: "{{ ansible_facts['hostname'] }}"
```

2.

```yaml
---
- name: Is there a welcome message?
  hosts: web
  gather_facts: false

  tasks:
    - name: Look for the file
      ansible.builtin.stat:
        path: /etc/motd
      register: motd

    - name: Show the answer
      ansible.builtin.debug:
        msg: "{{ motd.stat.exists }}"
```

3. `group_names`

</details>

---

## 8. Quick recap

- **Facts** describe a server. Use `ansible_facts['...']`.
- **register** saves a task's result. **set_fact** makes a new variable.
- **hostvars** and **groups** let one server use information about another.

**Next page:** [12 Conditions](12-conditions.md)
