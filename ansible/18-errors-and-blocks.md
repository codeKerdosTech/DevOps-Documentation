# Errors and Blocks

> **Before this page:** page [17](17-lookups.md).
>
> **By the end of this page** your playbook can decide what counts as failure, and can clean up after itself.

A bad setting goes out on Friday evening. nginx refuses it. A plain playbook stops at that point and **leaves the broken file behind**, ready to take the website down at the next restart. A good playbook notices and undoes it.

---

## 1. Decide what failure means

**Input file** (`project/errors.yml`):
```yaml
---
- name: Control what failure means
  hosts: web1
  gather_facts: false

  tasks:
    - name: This may fail, carry on
      ansible.builtin.command: ls /nothing
      register: result
      changed_when: false
      ignore_errors: true

    - name: Fail only when the disk is nearly full
      ansible.builtin.command: df --output=pcent /
      register: disk
      changed_when: false
      failed_when: disk.stdout_lines[1] | replace('%', '') | int > 90

    - name: Check the settings before doing anything
      ansible.builtin.assert:
        that:
          - shop_port | int > 1024
        fail_msg: "shop_port must be above 1024"
```

| Line | Meaning |
|------|---------|
| `ignore_errors: true` | Report the failure, then carry on |
| `failed_when:` | **You** define when the task has failed |
| `assert` | Stop early if something you require is not true |

**Command** (a good port, then a bad one):
```bash
ansible-playbook errors.yml -e shop_port=8080
ansible-playbook errors.yml -e shop_port=80
```
**Sample Output** (first run, shortened):
```text
...ignoring
...
    "msg": "All assertions passed"
...
web1                       : ok=3    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=1   
```
**Sample Output** (second run, shortened):
```text
    "assertion": "shop_port | int > 1024",
    "changed": false,
    "evaluated_to": false,
    "msg": "shop_port must be above 1024"
```

Use `ignore_errors` rarely. It hides real problems. `failed_when` is usually better because it says exactly what is acceptable.

---

## 2. block, rescue, always

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 20, "padding": 6}}}%%
flowchart LR
    B["block<br/>try the change"] --> Q{"failed?"}
    Q -- "yes" --> R["rescue<br/>undo it"]
    Q -- "no" --> A["always<br/>check the website"]
    R --> A
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef c fill:#D5F5E3,stroke:#1E8449,color:#000
    class B,Q a
    class R b
    class A c
```

**Input file** (`project/safe.yml`):
```yaml
---
- name: Change nginx safely
  hosts: web
  become: true
  gather_facts: false

  tasks:
    - name: Try the new setting
      block:
        - name: Put the setting in place
          ansible.builtin.copy:
            content: "this_is_wrong on;\n"
            dest: /etc/nginx/conf.d/new.conf
            mode: "0644"

        - name: Test the whole nginx config
          ansible.builtin.command: nginx -t
          changed_when: false

      rescue:
        - name: Remove the broken setting
          ansible.builtin.file:
            path: /etc/nginx/conf.d/new.conf
            state: absent

        - name: Report
          ansible.builtin.debug:
            msg: "'{{ ansible_failed_task.name }}' failed, so the change was removed"

      always:
        - name: Confirm the website still answers
          ansible.builtin.uri:
            url: http://localhost
```

**Command:**
```bash
ansible-playbook safe.yml
```
**Sample Output** (shortened):
```text
TASK [Put the setting in place] ************************************************
changed: [web1]
changed: [web2]

TASK [Test the whole nginx config] *********************************************
...
TASK [Remove the broken setting] ***********************************************
changed: [web1]
changed: [web2]

TASK [Report] ******************************************************************
ok: [web1] => {
    "msg": "'Test the whole nginx config' failed, so the change was removed"
}
...
TASK [Confirm the website still answers] ***************************************
ok: [web2]
ok: [web1]

PLAY RECAP *********************************************************************
web1                       : ok=4    changed=2    unreachable=0    failed=0    skipped=0    rescued=1    ignored=0   
web2                       : ok=4    changed=2    unreachable=0    failed=0    skipped=0    rescued=1    ignored=0   
```

`failed=0` and `rescued=1`: something went wrong and it was handled. Inside `rescue`, `ansible_failed_task.name` tells you which task failed.

This rescue removes a **new** file. If you change an existing file, save a copy first (`copy` has `backup: true`) and restore it in `rescue`.

---

## 3. Other controls

| Setting | Effect |
|---------|--------|
| `ansible.builtin.fail` | Stop with your own message |
| `any_errors_fatal: true` | One server's failure stops **all** servers |
| `ignore_unreachable: true` | Carry on when a server cannot be reached |

`rescue` catches a task that **failed**. It does not catch an unreachable server or a YAML mistake.

---

## 4. Common mistakes

| Mistake | Fix |
|---------|-----|
| `ignore_errors` everywhere | Use `failed_when` |
| A `rescue` that only prints | The play counts as successful. Undo the change, or end with `fail` |
| No check after a config change | Test it in the block |

---

## 5. Try it yourself

1. `grep -c zebra /etc/hosts` exits with code 1 when it finds nothing. Stop that from failing the task.
2. Which part of a block runs whether or not there was an error?
3. What does `rescued=1` mean?

<details>
<summary>Answers</summary>

1.

```yaml
---
- name: Exercise
  hosts: web1
  gather_facts: false

  tasks:
    - name: Look for a word, finding nothing is fine
      ansible.builtin.command: grep -c zebra /etc/hosts
      register: search
      changed_when: false
      failed_when: search.rc not in [0, 1]
```

2. `always`
3. A task failed and the `rescue` part handled it.

</details>

---

## 6. Quick recap

- `failed_when` and `assert` let you define failure.
- `block` tries, `rescue` repairs, `always` runs in both cases.
- Test a config before trusting it.

**Next page:** [19 Tags, check mode, diff and debugging](19-tags-check-debug.md)
