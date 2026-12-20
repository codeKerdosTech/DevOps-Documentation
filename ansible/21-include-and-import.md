# include and import

> **Before this page:** page [20](20-inventory-and-precedence.md).
>
> **By the end of this page** you can split a long playbook into small files and choose correctly between `include` and `import`.

A playbook of 500 lines is hard to read and hard to share. You split it into files. Ansible then offers two ways to bring them back, `import` and `include`, and they behave differently.

---

## 1. Split into files

A file of tasks is just a list of tasks, with no `hosts`.

**Input file** (`project/tasks/install.yml`):
```yaml
- name: Install nginx
  ansible.builtin.apt:
    name: nginx
    state: present
    update_cache: true

- name: Make sure nginx is running
  ansible.builtin.service:
    name: nginx
    state: started
```

**Input file** (`project/tasks/content.yml`):
```yaml
- name: Copy the home page
  ansible.builtin.copy:
    src: index.html
    dest: /var/www/html/index.html
    mode: "0644"
```

**Input file** (`project/main.yml`):
```yaml
---
- name: A playbook split into files
  hosts: web
  become: true

  tasks:
    - name: Installation steps
      ansible.builtin.import_tasks: tasks/install.yml

    - name: Content steps
      ansible.builtin.include_tasks: tasks/content.yml
```

**Command:**
```bash
ansible-playbook main.yml --list-tasks
```
**Sample Output** (the tasks):
```text
      Install nginx	TAGS: []
      Make sure nginx is running	TAGS: []
      Content steps	TAGS: []
```

There is the difference. The **imported** tasks are listed one by one. The **included** file shows only as one line.

---

## 2. Before or during

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    R["Ansible reads<br/>the playbook"] --> I["import<br/>file is pasted in now"]
    I --> S["Play runs"]
    S --> N["include<br/>file is read when reached"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class R,S a
    class I,N b
```

| | `import_tasks` | `include_tasks` |
|--|----------------|-----------------|
| When the file is read | Before the play starts | When the task is reached |
| `--list-tasks` shows inner tasks | Yes | No |
| Can loop | **No** | Yes |
| File name can use facts | No | Yes |
| `when` on the statement | Checked before **each** inner task | Checked **once** |
| `tags` on the statement | Apply to all inner tasks | Apply only to the include itself |

---

## 3. Loops need include

**Input file** (`project/tasks/make-page.yml`):
```yaml
- name: Create the page
  ansible.builtin.copy:
    content: "<h1>{{ page_name }}</h1>\n"
    dest: "/var/www/html/{{ page_name }}.html"
    mode: "0644"
```

**Input file** (`project/pages.yml`):
```yaml
---
- name: Repeat a whole file of tasks
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Make each page
      ansible.builtin.include_tasks: tasks/make-page.yml
      loop:
        - about
        - contact
      loop_control:
        loop_var: page_name
```

**Command:**
```bash
ansible-playbook pages.yml
```
**Sample Output:**
```text
included: /work/tasks/make-page.yml for web1 => (item=about)
included: /work/tasks/make-page.yml for web1 => (item=contact)
```

`loop_var` renames `item`, so that a loop inside the file cannot clash with this one. Change `include_tasks` to `import_tasks` and you get:

**Sample Output** (with `import_tasks`):
```text
[ERROR]: You cannot use loops on 'import_tasks' statements. You should use 'include_tasks' instead.
```

A file name can also come from a fact, which only `include_tasks` can do:

```yaml
    - name: Load the steps for this system
      ansible.builtin.include_tasks: "tasks/{{ ansible_facts['os_family'] }}.yml"
```

---

## 4. The `when` difference

**Input file** (`project/tasks/flip.yml`):
```yaml
- name: First step turns the switch off
  ansible.builtin.set_fact:
    switch: false

- name: "Second step of the {{ kind }} file"
  ansible.builtin.debug:
    msg: "still here"
```

**Input file** (`project/when.yml`):
```yaml
---
- name: when on import and on include
  hosts: web1
  gather_facts: false

  tasks:
    - name: Imported
      ansible.builtin.import_tasks: tasks/flip.yml
      when: switch | default(true)
      vars:
        kind: imported

    - name: Switch on again
      ansible.builtin.set_fact:
        switch: true

    - name: Included
      ansible.builtin.include_tasks: tasks/flip.yml
      when: switch | default(true)
      vars:
        kind: included
```

**Command:**
```bash
ansible-playbook when.yml
```
**Sample Output** (shortened):
```text
TASK [Second step of the imported file] ****************************************
skipping: [web1]
...
TASK [Second step of the included file] ****************************************
ok: [web1] => {
    "msg": "still here"
}
```

The first step turns the switch off. With **import**, the condition is checked again before the second step, which is therefore skipped. With **include**, it was checked once, at the door.

---

## 5. The `tags` surprise

**Input file** (`project/tagged.yml`):
```yaml
---
- name: Tags and include
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Content steps
      ansible.builtin.include_tasks: tasks/content.yml
      tags: [content]
```

**Command:**
```bash
ansible-playbook tagged.yml --tags content
```
**Sample Output** (the recap):
```text
web1                       : ok=1    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
```

The file was included, and **nothing inside it ran**, because those tasks have no tag. Pass the tag down with `apply`:

**Input file** (`project/tagged-apply.yml`):
```yaml
---
- name: Tags and include, fixed
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Content steps
      ansible.builtin.include_tasks:
        file: tasks/content.yml
        apply:
          tags: [content]
      tags: [content]
```

**Command:**
```bash
ansible-playbook tagged-apply.yml --tags content
```
**Sample Output** (the inner task now runs; it may say `ok`):
```text
TASK [Copy the home page] ******************************************************
changed: [web1]
```

---

## 6. Whole playbooks

`import_playbook` joins complete playbooks. It goes at the top level, not under `tasks`.

**Input file** (`project/everything.yml`):
```yaml
---
- name: The web servers
  ansible.builtin.import_playbook: web.yml

- name: The database server
  ansible.builtin.import_playbook: database.yml
```

`web.yml` is from page [07](07-first-playbook.md). `database.yml` can be any playbook for `db`, such as this one.

**Input file** (`project/database.yml`):
```yaml
---
- name: The database server
  hosts: db
  gather_facts: false

  tasks:
    - name: Say hello
      ansible.builtin.debug:
        msg: "The database play ran"
```

**Command:**
```bash
ansible-playbook everything.yml --list-tasks
```
**Sample Output** (shortened):
```text
playbook: everything.yml
  play #1 (web): Set up the shop website	TAGS: []
...
  play #2 (db): The database server	TAGS: []
```

---

## 7. Try it yourself

1. Which one can use `loop`?
2. You want `--list-tasks` to show every step. Which do you use?
3. Why did the tagged include run nothing inside?

<details>
<summary>Answers</summary>

1. `include_tasks`
2. `import_tasks`
3. The tag was on the include only. The inner tasks had no tag. Use `apply`, or `import_tasks`.

</details>

---

## 8. Quick recap

- **import** is read before the run, **include** during it.
- Use **import** for fixed structure, and **include** for loops and choices made at run time.
- Check how `when` and `tags` behave.

**Next page:** [22 Roles](22-roles.md)
