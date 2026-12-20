# Idempotency

> **Before this page:** page [08](08-modules-and-ansible-doc.md).
>
> **By the end of this page** you can tell whether a playbook is safe to run again, and fix it when it is not.

A playbook runs every night. Each night it adds one line to a config file. After a year the file has 365 identical lines, and one morning the application refuses to start. The playbook never reported an error.

**Idempotent** means: run it once or a hundred times, and the server ends up the same.

---

## 1. The wrong way

**Input file** (`project/wrong-way.yml`):
```yaml
---
- name: The wrong way
  hosts: web1
  become: true

  tasks:
    - name: Add a setting with shell
      ansible.builtin.shell: echo "max_users=100" >> /opt/wrong.conf
```

**Command** (run the playbook **twice**, then look):
```bash
ansible-playbook wrong-way.yml
ansible-playbook wrong-way.yml
ansible web1 -a 'cat /opt/wrong.conf'
```
**Sample Output** (of the last command):
```text
web1 | CHANGED | rc=0 >>
max_users=100
max_users=100
```

Two runs, two lines. `shell` does exactly what you say, every time.

---

## 2. The right way

**Input file** (`project/right-way.yml`):
```yaml
---
- name: The right way
  hosts: web1
  become: true

  tasks:
    - name: The setting is in the file
      ansible.builtin.lineinfile:
        path: /opt/right.conf
        line: "max_users=100"
        create: true
        mode: "0644"

    - name: Build the search index once
      ansible.builtin.shell: date > /opt/search.index
      args:
        creates: /opt/search.index

    - name: Read the Debian version
      ansible.builtin.command: cat /etc/debian_version
      changed_when: false
```

**Command** (twice again):
```bash
ansible-playbook right-way.yml
ansible-playbook right-way.yml
ansible web1 -a 'cat /opt/right.conf'
```
**Sample Output** (the two recaps, then the file):
```text
web1                       : ok=4    changed=2    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web1                       : ok=4    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web1 | CHANGED | rc=0 >>
max_users=100
```

Three different techniques did this:

| Technique | How it works | Use it when |
|-----------|--------------|-------------|
| A **real module** such as `lineinfile` | It looks before it writes | Almost always |
| `creates:` | The command is skipped if that file already exists | A command makes a file |
| `changed_when: false` | Tells Ansible that this command only reads | A command only looks |

`creates` only checks that the file **exists**. It does not check what is inside.

---

## 3. How a module decides

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    W["Wanted<br/>state"] --> Q{"Same as<br/>the server?"}
    S["Look at the<br/>server now"] --> Q
    Q -- "yes" --> OK["ok"]
    Q -- "no" --> CH["change it<br/>then say changed"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef c fill:#FDEBD0,stroke:#B9770E,color:#000
    class W,S,Q a
    class OK b
    class CH c
```

---

## 4. A complete idempotent playbook

**Input file** (`project/shop-user.yml`):
```yaml
---
- name: Prepare a home for the shop application
  hosts: web
  become: true

  tasks:
    - name: A user for the shop exists
      ansible.builtin.user:
        name: shop
        shell: /usr/sbin/nologin

    - name: A folder for shop data exists
      ansible.builtin.file:
        path: /opt/shop
        state: directory
        owner: shop
        group: shop
        mode: "0750"

    - name: The currency is set in the config file
      ansible.builtin.lineinfile:
        path: /opt/shop/shop.conf
        regexp: "^currency="
        line: "currency=INR"
        create: true
        owner: shop
        group: shop
        mode: "0640"
```

**Command:**
```bash
ansible-playbook shop-user.yml
ansible-playbook shop-user.yml
ansible web1 -a 'ls -ld /opt/shop' --become
ansible web1 -a 'cat /opt/shop/shop.conf' --become
```
**Sample Output** (the two recaps for web1, then the checks):
```text
web1                       : ok=4    changed=3    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web1                       : ok=4    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web1 | CHANGED | rc=0 >>
drwxr-x--- 2 shop shop 4096 Dec 20 17:50 /opt/shop
web1 | CHANGED | rc=0 >>
currency=INR
```

`regexp: "^currency="` means: find the line that starts with `currency=` and **replace** it. Without `regexp`, changing `INR` to `USD` later would **add** a second line.

(Those last two ad-hoc commands say `CHANGED` only because ad-hoc commands always do, as on page [04](04-inventory-and-ad-hoc.md).)

---

## 5. Look before you change

`--check` makes a **dry run**: it reports what would change and changes nothing. `--diff` shows the lines that differ.

**Command:**
```bash
echo '<h1>New arrivals</h1>' > index.html
ansible-playbook web.yml --check --diff
ansible web1 -a 'curl -s localhost'
```
**Sample Output** (shortened):
```text
TASK [Put our home page in place] **********************************************
--- before: /var/www/html/index.html
+++ after: /work/index.html
@@ -1 +1 @@
-<h1>Big sale today</h1>
+<h1>New arrivals</h1>

changed: [web1]
...
web1 | CHANGED | rc=0 >>
<h1>Big sale today</h1>
```

It says `changed`, but the website still shows the old page. **It was only a preview.**

`command` and `shell` tasks are **skipped** in check mode, because Ansible cannot know what they would do. More on this in page 19.

---

## 6. Common mistakes

| Mistake | Fix |
|---------|-----|
| `echo ... >> file` in a `shell` task | Use `lineinfile` or `copy` |
| `lineinfile` for a value that changes, without `regexp` | Add `regexp` |
| A command that always shows `changed` | Add `changed_when` or `creates` |
| Never testing the second run | **Run every playbook twice.** The second run should show `changed=0` |

---

## 7. Try it yourself

1. A task runs `mkdir /opt/data` with `shell`. Why does the second run fail? Fix it.
2. Which line stops a command that only reads from showing `changed`?
3. What does `--check` do?

<details>
<summary>Answers</summary>

1. `mkdir` fails because the folder already exists. Describe the folder instead:

```yaml
- name: The data folder exists
  ansible.builtin.file:
    path: /opt/data
    state: directory
    mode: "0755"
```

2. `changed_when: false`
3. It shows what would change, and changes nothing.

</details>

---

## 8. Quick recap

- **Idempotent** means safe to run again.
- Real modules check first. `command` and `shell` do not.
- `creates` and `changed_when` help when you must run a command.
- Test with a second run, and preview with `--check --diff`.

**Next page:** [10 Variables](10-variables.md)
