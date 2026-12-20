# Handlers

> **Before this page:** page [13](13-loops.md). nginx runs on your web servers.
>
> **By the end of this page** a service is reloaded only when its configuration really changed.

You change an nginx setting. nginx does not notice until it is **reloaded**. Reload on every run and you disturb a busy server for nothing. Forget to reload and the new setting does nothing. A **handler** solves both.

---

## 1. notify and handlers

A **handler** is a task that runs only when another task **notifies** it, and only if that task **changed** something.

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    T["Task copies<br/>config"] --> Q{"changed?"}
    Q -- "yes" --> N["handler is<br/>noted"]
    N --> E["runs after<br/>all tasks"]
    Q -- "no" --> S["nothing<br/>happens"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef c fill:#EAECEE,stroke:#707B7C,color:#000
    class T,Q a
    class N,E b
    class S c
```

**Input file** (`project/security.conf`), which stops nginx from telling strangers its version:
```text
server_tokens off;
```

**Input file** (`project/nginx-settings.yml`):
```yaml
---
- name: Configure nginx
  hosts: web
  become: true
  gather_facts: false

  tasks:
    - name: Hide the nginx version
      ansible.builtin.copy:
        src: security.conf
        dest: /etc/nginx/conf.d/security.conf
        mode: "0644"
      notify: Reload nginx

    - name: A later task
      ansible.builtin.debug:
        msg: "the handler has not run yet"

  handlers:
    - name: Reload nginx
      ansible.builtin.service:
        name: nginx
        state: reloaded
```

**Command** (look, change, look again):
```bash
ansible web1 -a 'curl -sI localhost'
ansible-playbook nginx-settings.yml
ansible web1 -a 'curl -sI localhost'
```
**Sample Output** (the `Server` line before the run):
```text
Server: nginx/1.22.1
```
**Sample Output** (the playbook):
```text
TASK [Hide the nginx version] **************************************************
changed: [web1]
changed: [web2]

TASK [A later task] ************************************************************
ok: [web1] => {
    "msg": "the handler has not run yet"
}
ok: [web2] => {
    "msg": "the handler has not run yet"
}

RUNNING HANDLER [Reload nginx] *************************************************
changed: [web2]
changed: [web1]
```
**Sample Output** (the `Server` line after the run):
```text
Server: nginx
```

Run the playbook again and there is **no** `RUNNING HANDLER`. Nothing changed, so nothing is reloaded.

| Rule | |
|------|-|
| A handler runs **after** all the tasks of the play | |
| Notified five times, it runs **once** | |
| The name in `notify` must match exactly | |

---

## 2. The trap: a failure after a change

**Input file** (`project/lost.yml`):
```yaml
---
- name: A failure after a change
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Allow bigger uploads
      ansible.builtin.copy:
        content: "client_max_body_size 5m;\n"
        dest: /etc/nginx/conf.d/upload.conf
        mode: "0644"
      notify: Reload nginx

    - name: Something goes wrong
      ansible.builtin.command: /bin/false

  handlers:
    - name: Reload nginx
      ansible.builtin.service:
        name: nginx
        state: reloaded
```

**Command** (run it **twice**):
```bash
ansible-playbook lost.yml
ansible-playbook lost.yml
```
**Sample Output** (the recap of the first run, then the second):
```text
web1                       : ok=1    changed=1    unreachable=0    failed=1    skipped=0    rescued=0    ignored=0   
web1                       : ok=1    changed=0    unreachable=0    failed=1    skipped=0    rescued=0    ignored=0   
```

There was **no handler** in either run. The first run changed the file and then failed, so the reload was thrown away. The second run sees a correct file, reports no change and never notifies. **The file on disk is new, but nginx still runs the old setting.**

`--force-handlers` runs the noted handlers even when a later task fails.

**Command** (remove the file first, so that there is a change again):
```bash
ansible web1 -m file -a 'path=/etc/nginx/conf.d/upload.conf state=absent' --become
ansible-playbook lost.yml --force-handlers
```
**Sample Output** (the end):
```text
RUNNING HANDLER [Reload nginx] *************************************************
changed: [web1]
```

The play setting `force_handlers: true` does the same.

---

## 3. Run handlers early, and several at once

`meta: flush_handlers` runs the waiting handlers **now**, so the next task can check the result. `listen` lets one `notify` start several handlers.

**Input file** (`project/flush.yml`):
```yaml
---
- name: Run handlers early
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Change the timeout
      ansible.builtin.copy:
        content: "keepalive_timeout 30s;\n"
        dest: /etc/nginx/conf.d/timeout.conf
        mode: "0644"
      notify: nginx changed

    - name: Run the waiting handlers now
      ansible.builtin.meta: flush_handlers

    - name: Check the website with the new setting
      ansible.builtin.uri:
        url: http://localhost

  handlers:
    - name: Test the config
      ansible.builtin.command: nginx -t
      changed_when: false
      listen: nginx changed

    - name: Reload nginx
      ansible.builtin.service:
        name: nginx
        state: reloaded
      listen: nginx changed
```

**Command:**
```bash
ansible-playbook flush.yml
```
**Sample Output:**
```text
TASK [Change the timeout] ******************************************************
changed: [web1]

TASK [Run the waiting handlers now] ********************************************

RUNNING HANDLER [Test the config] **********************************************
ok: [web1]

RUNNING HANDLER [Reload nginx] *************************************************
changed: [web1]

TASK [Check the website with the new setting] **********************************
ok: [web1]
```

Handlers run in the order they are **written** under `handlers:`. Here the config is tested before the reload.

---

## 4. Common mistakes

| Mistake | Fix |
|---------|-----|
| `notify` and handler name differ | Copy the name exactly |
| Expecting the handler right after its task | Use `flush_handlers` |
| Restarting with a normal task on every run | Make it a handler |
| Forgetting the failed run that lost a handler | Reload by hand, or use `--force-handlers` |

---

## 5. Try it yourself

1. You run `nginx-settings.yml` a second time. Does the handler run?
2. Three tasks notify `Reload nginx` and all change. How many reloads?
3. Which statement runs waiting handlers immediately?

<details>
<summary>Answers</summary>

1. No. The file did not change.
2. One.
3. `ansible.builtin.meta: flush_handlers`

</details>

---

## 6. Quick recap

- A **handler** runs only after a task that **changed** and notified it.
- It runs once, after the tasks.
- A later failure can lose a handler. Know `--force-handlers` and `flush_handlers`.

**Next page:** [15 Templates](15-templates.md)
