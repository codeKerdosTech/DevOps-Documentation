# Lookups

> **Before this page:** page [16](16-filters-and-tests.md).
>
> **By the end of this page** you can bring data from outside into a playbook, and you know **which machine** it comes from.

Your SSH key is in a file. A token is in an environment variable. A list of config files sits in a folder. A **lookup** fetches such things. But there is one surprise that catches almost everyone.

---

## 1. Lookups run on the control machine

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 40, "padding": 6}}}%%
flowchart LR
    F["Files and variables<br/>on control"] -- "lookup" --> P["Playbook"]
    P -- "modules" --> S["web1"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class F,P a
    class S b
```

**Input file** (`project/welcome.txt`):
```text
Welcome to our shop
```

**Input file** (`project/lookups.yml`):
```yaml
---
- name: Where does a lookup run?
  hosts: web1
  gather_facts: false

  tasks:
    - name: Ask with lookups
      ansible.builtin.debug:
        msg:
          - "{{ lookup('ansible.builtin.file', 'welcome.txt') }}"
          - "{{ lookup('ansible.builtin.env', 'HOME') }}"
          - "{{ lookup('ansible.builtin.pipe', 'hostname') }}"

    - name: Ask the server itself
      ansible.builtin.command: hostname
      register: server
      changed_when: false

    - name: Compare
      ansible.builtin.debug:
        msg: "The server says {{ server.stdout }}"
```

**Command:**
```bash
ansible-playbook lookups.yml
```
**Sample Output** (shortened):
```text
    "msg": [
        "Welcome to our shop",
        "/root",
        "control"
    ]
...
    "msg": "The server says web1"
```

The playbook runs **for web1**, yet the lookup of `hostname` says `control`. A lookup always reads from **your** machine. To read something on the server, use a module and `register`.

| Lookup | Gets |
|--------|------|
| `file` | The text of a file |
| `env` | An environment variable |
| `pipe` | The output of a command |
| `template` | A template, filled in |
| `fileglob` | The names of matching files |
| `password` | A random password, saved in a file |

---

## 2. Many files at once

`lookup` gives back text. `query` gives back a **list**, which is what `loop` needs.

**Input file** (`project/configs/cache.conf`):
```text
# cache settings
```

**Input file** (`project/configs/logs.conf`):
```text
# log settings
```

**Input file** (`project/configs.yml`):
```yaml
---
- name: Copy every config file
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: A folder for them
      ansible.builtin.file:
        path: /opt/configs
        state: directory
        mode: "0755"

    - name: Copy all .conf files from the control machine
      ansible.builtin.copy:
        src: "{{ item }}"
        dest: /opt/configs/
        mode: "0644"
      loop: "{{ query('ansible.builtin.fileglob', 'configs/*.conf') }}"
      loop_control:
        label: "{{ item | basename }}"
```

**Command:**
```bash
ansible-playbook configs.yml
```
**Sample Output:**
```text
TASK [Copy all .conf files from the control machine] ***************************
changed: [web1] => (item=cache.conf)
changed: [web1] => (item=logs.conf)
```

---

## 3. A password that is created once

The `password` lookup makes a random password the first time and reads the same one afterwards.

**Input file** (`project/password.yml`):
```yaml
---
- name: A password that is made once
  hosts: web1
  gather_facts: false

  vars:
    db_password: "{{ lookup('ansible.builtin.password', 'secrets/db_password length=16 chars=ascii_letters,digits') }}"

  tasks:
    - name: Use it without showing it
      ansible.builtin.debug:
        msg: "The password has {{ db_password | length }} characters"
```

**Command** (run twice, and compare the stored file):
```bash
ansible-playbook password.yml
md5sum secrets/db_password
ansible-playbook password.yml
md5sum secrets/db_password
```
**Sample Output** (the message, then the checksum, which was the same both times):
```text
    "msg": "The password has 16 characters"
6f94addb86ccfbd32acf1c11fd91d0f9  secrets/db_password
```

Your checksum will differ, because your password is different.

> `secrets/db_password` holds the password in **plain text**. Never commit it to Git. Page 24 shows how to protect secrets with Vault. Also do not print a password with `debug`.

---

## 4. Common mistakes

| Mistake | Fix |
|---------|-----|
| Using a lookup to read a **server's** file | Use `slurp` or `command`, then `register` |
| `loop: "{{ lookup('fileglob', ...) }}"` | Use `query`, which returns a list |
| A wrong relative path | Paths start from the playbook's folder |

---

## 5. Try it yourself

1. Where does `lookup('ansible.builtin.env', 'HOME')` read from?
2. Which gives a list, `lookup` or `query`?
3. What happens to the password on the second run?

<details>
<summary>Answers</summary>

1. The control machine.
2. `query`
3. It is read from the file, so it stays the same.

</details>

---

## 6. Quick recap

- A **lookup** fetches data on the **control machine**.
- `query` returns a list for loops.
- The `password` lookup creates a secret once. Keep that file out of Git.

**Next page:** [18 Errors and blocks](18-errors-and-blocks.md)
