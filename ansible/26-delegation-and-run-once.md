# Delegation and run_once

> **Before this page:** page [25](25-ssh-and-become.md).
>
> **By the end of this page** a task can work **for** one server but run **on** another, and a job can happen exactly once.

Before you update a web server, you must tell the load balancer to stop sending it visitors. The task is **about** web1, but it must happen **on the load balancer**. That is **delegation**.

---

## 1. delegate_to

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 40, "padding": 6}}}%%
flowchart LR
    P["Play for web1"] -- "normal task" --> W["web1"]
    P -- "delegated task" --> L["db1<br/>acts as load balancer"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class P a
    class W,L b
```

The lab has no load balancer, so `db1` plays the part. It keeps one file for each active web server.

**Input file** (`project/lb-setup.yml`):
```yaml
---
- name: db1 plays the load balancer in this lesson
  hosts: db
  become: true
  gather_facts: false

  tasks:
    - name: A folder with one file for each active server
      ansible.builtin.file:
        path: /opt/lb
        state: directory
        mode: "0755"

    - name: Both web servers start as active
      ansible.builtin.file:
        path: "/opt/lb/{{ item }}"
        state: touch
        mode: "0644"
      loop: "{{ groups['web'] }}"
```

**Input file** (`project/delegate.yml`):
```yaml
---
- name: Update the web servers one at a time
  hosts: web
  become: true
  gather_facts: false
  serial: 1

  tasks:
    - name: Take this server out of the load balancer
      ansible.builtin.file:
        path: "/opt/lb/{{ inventory_hostname }}"
        state: absent
      delegate_to: db1

    - name: Update the server
      ansible.builtin.debug:
        msg: "Updating {{ inventory_hostname }}"

    - name: Put it back
      ansible.builtin.file:
        path: "/opt/lb/{{ inventory_hostname }}"
        state: touch
        mode: "0644"
      delegate_to: db1
```

**Command:**
```bash
ansible-playbook lb-setup.yml
ansible-playbook delegate.yml
```
**Sample Output** (the first server):
```text
TASK [Take this server out of the load balancer] *******************************
changed: [web1 -> db1]

TASK [Update the server] *******************************************************
ok: [web1] => {
    "msg": "Updating web1"
}

TASK [Put it back] *************************************************************
changed: [web1 -> db1]
```

`[web1 -> db1]` means: for web1, on db1. `serial: 1` finishes one server completely before the next, so there is always one left to serve visitors. Page 32 builds on this.

---

## 2. Whose variables?

**Input file** (`project/where.yml`):
```yaml
---
- name: Whose task, and where does it run?
  hosts: web
  gather_facts: false

  tasks:
    - name: Ask for the host name, on db1
      ansible.builtin.command: hostname
      delegate_to: db1
      register: answer
      changed_when: false

    - name: Show both
      ansible.builtin.debug:
        msg: "Task for {{ inventory_hostname }} ran on {{ answer.stdout }}"
```

**Command:**
```bash
ansible-playbook where.yml
```
**Sample Output** (the messages):
```text
    "msg": "Task for web1 ran on db1"
    "msg": "Task for web2 ran on db1"
```

The **place** changes. The variables still belong to the original server: `inventory_hostname` stays `web1`.

---

## 3. Delegate to your own machine

`delegate_to: localhost` runs a task on the control machine. It suits calls to a web address or a cloud service.

**Input file** (`project/from-control.yml`):
```yaml
---
- name: Check each website from the control machine
  hosts: web
  gather_facts: false

  tasks:
    - name: Ask the website
      ansible.builtin.uri:
        url: "http://{{ inventory_hostname }}"
      delegate_to: localhost
      register: page

    - name: Show the status
      ansible.builtin.debug:
        msg: "{{ inventory_hostname }} answered {{ page.status }}"
```

The web servers need nginx running first, for example with `web.yml` from page [07](07-first-playbook.md).

**Command:**
```bash
ansible-playbook from-control.yml
```
**Sample Output** (shortened):
```text
ok: [web2 -> localhost]
ok: [web1 -> localhost]
...
    "msg": "web1 answered 200"
```

> If your play has `become: true`, a task delegated to `localhost` also tries to become root **on your own computer**, and may ask for your password. Add `become: false` to that task. The lab cannot show this, because its control machine already runs as root.

---

## 4. run_once

Some jobs belong to the whole group, such as changing a database layout.

**Input file** (`project/once.yml`):
```yaml
---
- name: A job that must happen only once
  hosts: web
  gather_facts: false

  tasks:
    - name: Change the database layout
      ansible.builtin.debug:
        msg: "Migrating, started by {{ inventory_hostname }}"
      run_once: true
```

**Command:**
```bash
ansible-playbook once.yml
```
**Sample Output** (the task):
```text
TASK [Change the database layout] **********************************************
ok: [web1] => {
    "msg": "Migrating, started by web1"
}
```

### The trap

`once-serial.yml` is the same play with one more line, `serial: 1`.

**Input file** (`project/once-serial.yml`):
```yaml
---
- name: A job that must happen only once
  hosts: web
  gather_facts: false
  serial: 1

  tasks:
    - name: Change the database layout
      ansible.builtin.debug:
        msg: "Migrating, started by {{ inventory_hostname }}"
      run_once: true
```

**Command:**
```bash
ansible-playbook once-serial.yml
```
**Sample Output** (the two messages):
```text
    "msg": "Migrating, started by web1"
    "msg": "Migrating, started by web2"
```

**`run_once` means once per batch.** With `serial`, it ran twice. To run something truly once, give it its own play, or add `when: inventory_hostname == groups['web'][0]`.

---

## 5. Two helpers

| Keyword | Use |
|---------|-----|
| `throttle: 1` | Only one server at a time for **this task**. Use it when many servers write to one delegated file |
| `delegate_facts: true` | Facts gathered by a delegated task are stored under the server they describe |

**Input file** (`project/dfacts.yml`):
```yaml
---
- name: Gather the facts of another server
  hosts: web1
  gather_facts: false

  tasks:
    - name: Collect facts about db1 and keep them under db1
      ansible.builtin.setup:
      delegate_to: db1
      delegate_facts: true

    - name: Read them
      ansible.builtin.debug:
        msg: "db1 runs {{ hostvars['db1']['ansible_facts']['distribution'] }}"
```

**Command:**
```bash
ansible-playbook dfacts.yml
```
**Sample Output** (the message):
```text
    "msg": "db1 runs Debian"
```

---

## 6. Try it yourself

1. What does `[web2 -> db1]` mean?
2. In a delegated task, whose `inventory_hostname` do you get?
3. A play has `serial: 2`, four servers and a `run_once` task. How often does it run?

<details>
<summary>Answers</summary>

1. The task is for web2 and runs on db1.
2. The original server's.
3. Twice, once per batch.

</details>

---

## 7. Quick recap

- `delegate_to` changes **where** a task runs, not whom it is about.
- `localhost` is the control machine.
- `run_once` runs once **per batch**.

**Next page:** [27 Speed and execution control](27-speed.md)
