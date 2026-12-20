# Tags, Check Mode, Diff and Debugging

> **Before this page:** page [18](18-errors-and-blocks.md).
>
> **By the end of this page** you can run just a part of a playbook, preview changes and find out why something happens.

Your playbook has grown to eighty tasks. You changed one line of the home page. Must you wait for all eighty? And when something odd happens, how do you look inside?

---

## 1. Tags

A **tag** is a label on a task.

**Input file** (`project/site.yml`):
```yaml
---
- name: The shop, with tags
  hosts: web
  become: true
  gather_facts: false

  tasks:
    - name: Install nginx
      ansible.builtin.apt:
        name: nginx
        state: present
      tags: [install]

    - name: Copy the home page
      ansible.builtin.copy:
        src: index.html
        dest: /var/www/html/index.html
        mode: "0644"
      tags: [content]

    - name: Check the website answers
      ansible.builtin.uri:
        url: http://localhost
      tags: [always]

    - name: Delete the home page
      ansible.builtin.file:
        path: /var/www/html/index.html
        state: absent
      tags: [never, wipe]
```

Two tags are special. A task tagged `always` runs even when you choose other tags. A task tagged `never` runs **only when you ask for it**.

**Command:**
```bash
ansible-playbook site.yml --list-tags
ansible-playbook site.yml --tags content
```
**Sample Output:**
```text
      TASK TAGS: [always, content, install, never, wipe]
...
TASK [Copy the home page] ******************************************************
changed: [web1]
changed: [web2]

TASK [Check the website answers] ***********************************************
ok: [web1]
ok: [web2]
```

| You want | Option |
|----------|--------|
| Only some tags | `--tags content` |
| Everything except some | `--skip-tags install` |
| Only some servers | `--limit web2` |
| Begin at a certain task | `--start-at-task 'Copy the home page'` |
| Confirm each task by hand | `--step` |

**Command** (delete the page on web2 only, then put it back):
```bash
ansible-playbook site.yml --tags wipe --limit web2
ansible-playbook site.yml --tags content
```

---

## 2. Check and diff

You met `--check --diff` on page [09](09-idempotency.md): preview, change nothing.

A preview has a limit. If a task needs the result of a task that was **skipped**, the preview can fail. `check_mode: false` makes a task that only **reads** run even during a preview.

---

## 3. Look inside: verbosity

**Input file** (`project/detail.yml`):
```yaml
---
- name: Find out what is happening
  hosts: web1
  gather_facts: false

  tasks:
    - name: Read the version, even in check mode
      ansible.builtin.command: cat /etc/debian_version
      register: version
      changed_when: false
      check_mode: false

    - name: Only shown with -v
      ansible.builtin.debug:
        msg: "Version is {{ version.stdout }}"
        verbosity: 1
```

**Command:**
```bash
ansible-playbook detail.yml
ansible-playbook detail.yml -v
```
**Sample Output** (the second task, first without and then with `-v`):
```text
skipping: [web1]
    "msg": "Version is 12.15"
```

| Option | Shows |
|--------|-------|
| `-v` | What each task returned |
| `-vv` | Also where each task comes from |
| `-vvv` | Also the SSH connection details. Use it for connection problems |

`debug` with `verbosity: 1` stays quiet until you add `-v`. Leave such lines in your playbooks.

---

## 4. A method for finding faults

**Read the diagram from top to bottom.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 18, "padding": 6}}}%%
flowchart TD
    A["Read the task name and msg"] --> B["Check syntax and the line after Origin"]
    B --> C["Run with -v and limit to one server"]
    C --> D["Print the variables with debug"]
    D --> E["Try the same thing as an ad-hoc command"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    class A,B,C,D,E a
```

---

## 5. Common mistakes

| Mistake | Fix |
|---------|-----|
| A tag that does not exist | Ansible does nothing for it. Check with `--list-tags` |
| Using `--start-at-task` when an earlier task sets a variable | That variable will be missing |
| Trusting `--check` completely | It is a preview, not a promise |
| `-vvv` output with secrets pasted into a chat | Read it before sharing |

---

## 6. Try it yourself

1. How do you run the delete task in `site.yml`?
2. How do you see which tasks run without the `install` tag, without running them?
3. Which option previews changes and shows the differing lines?

<details>
<summary>Answers</summary>

1. `ansible-playbook site.yml --tags wipe`. This deletes the home page on **both** web servers. Run `--tags content` to put it back.
2. `ansible-playbook site.yml --skip-tags install --list-tasks`
3. `--check --diff`

</details>

---

## 7. Quick recap

- **Tags** run part of a playbook. `never` protects dangerous tasks.
- `--limit` narrows the servers.
- `--check --diff` previews, `-v` explains.
- Find faults one step at a time, on one server.

**Next page:** [20 Inventory groups and variable priority](20-inventory-and-precedence.md)
