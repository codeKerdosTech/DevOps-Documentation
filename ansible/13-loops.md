# Loops

> **Before this page:** page [12](12-conditions.md).
>
> **By the end of this page** one task can do a job for many items, and a task can keep trying until something is ready.

Ten folders and twenty user accounts do not need thirty tasks. They need **one task and a list**.

---

## 1. `loop`

**Read the diagram from left to right.** One task, repeated for each item.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    L["loop<br/>orders, invoices, reports"] --> T["One task<br/>uses item"]
    T --> A["folder orders"]
    T --> B["folder invoices"]
    T --> C["folder reports"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class L,T a
    class A,B,C b
```

**Input file** (`project/loops.yml`):
```yaml
---
- name: Loops
  hosts: web1
  become: true
  gather_facts: false

  vars:
    staff:
      - name: asha
        team: sales
      - name: ravi
        team: support
    limits:
      cpu: 2
      memory: 512

  tasks:
    - name: Create the shop folders
      ansible.builtin.file:
        path: "/opt/{{ item }}"
        state: directory
        mode: "0755"
      loop:
        - orders
        - invoices
        - reports

    - name: Create staff accounts
      ansible.builtin.user:
        name: "{{ item.name }}"
        comment: "{{ item.team }}"
      loop: "{{ staff }}"
      loop_control:
        label: "{{ item.name }}"

    - name: Go through a dictionary
      ansible.builtin.debug:
        msg: "{{ item.key }} = {{ item.value }}"
      loop: "{{ limits | dict2items }}"
```

**Command:**
```bash
ansible-playbook loops.yml
```
**Sample Output** (shortened):
```text
TASK [Create the shop folders] *************************************************
changed: [web1] => (item=orders)
changed: [web1] => (item=invoices)
changed: [web1] => (item=reports)

TASK [Create staff accounts] ***************************************************
changed: [web1] => (item=asha)
changed: [web1] => (item=ravi)
...
ok: [web1] => (item={'key': 'cpu', 'value': 2}) => {
    "msg": "cpu = 2"
}
```

| Part | Meaning |
|------|---------|
| `item` | The current item |
| `item.name` | A value inside it, when items are dictionaries |
| `loop_control.label` | What to show on screen, instead of the whole item |
| `dict2items` | Turns a dictionary into a list of `key` and `value` |

---

## 2. When you do not need a loop

Some modules accept a list directly. `apt` does, and one call is much faster than one per package.

**Input file** (`project/packages.yml`):
```yaml
---
- name: Several packages
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Install the tools in one go
      ansible.builtin.apt:
        name:
          - tree
          - nano
        state: present
        update_cache: true
```

**Command:**
```bash
ansible-playbook packages.yml
```
**Sample Output:**
```text
TASK [Install the tools in one go] *********************************************
changed: [web1]
```

---

## 3. Loop with `register`

In a loop, the registered variable holds a list called `results`, one for each item.

**Input file** (`project/missing.yml`):
```yaml
---
- name: A loop with register
  hosts: web1
  gather_facts: false

  tasks:
    - name: Check two files
      ansible.builtin.stat:
        path: "{{ item }}"
      loop:
        - /etc/hosts
        - /etc/nothing
      register: checks

    - name: Report the missing ones
      ansible.builtin.debug:
        msg: "{{ item.item }} is missing"
      loop: "{{ checks.results }}"
      loop_control:
        label: "{{ item.item }}"
      when: not item.stat.exists
```

**Command:**
```bash
ansible-playbook missing.yml
```
**Sample Output** (the second task):
```text
skipping: [web1] => (item=/etc/hosts) 
ok: [web1] => (item=/etc/nothing) => {
    "msg": "/etc/nothing is missing"
}
```

Inside `results`, `item.item` is the original item and `item.stat` is what the module found. A `when` on a loop is checked **for each item**.

---

## 4. Keep trying: `until`

A service may need a few seconds to start. Do not guess with a fixed pause. **Ask until the answer is good.**

**Input file** (`project/wait.yml`):
```yaml
---
- name: Wait for a slow start
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Stop nginx
      ansible.builtin.service:
        name: nginx
        state: stopped

    - name: Start it again in 4 seconds, in the background
      ansible.builtin.shell: nohup sh -c 'sleep 4; service nginx start' > /dev/null 2>&1 &

    - name: Wait until the website answers
      ansible.builtin.uri:
        url: http://localhost
      register: page
      until: page.status == 200
      retries: 10
      delay: 2
```

**Command:**
```bash
ansible-playbook wait.yml
```
**Sample Output** (the last task, the number of tries will differ):
```text
FAILED - RETRYING: [web1]: Wait until the website answers (9 retries left).
FAILED - RETRYING: [web1]: Wait until the website answers (8 retries left).
ok: [web1]
```

`until` is the goal, `retries` how many more times to try, and `delay` the seconds between tries. The `uri` module asks a web address. The background line is only there to make nginx slow, so that you can see the retries.

---

## 5. Older playbooks

You will meet `with_items`, `with_dict` and similar. They still work. In new playbooks use `loop`.

---

## 6. Common mistakes

| Mistake | Fix |
|---------|-----|
| `loop: staff` | `loop: "{{ staff }}"` |
| Looping over `apt` for many packages | Give `name:` the whole list |
| Huge output from large items | Set `loop_control.label` |
| `result.stat` after a loop | Use `result.results` |

---

## 7. Try it yourself

1. Create the groups `sales`, `support` and `billing` with one task.
2. Inside `results`, what is `item.item`?
3. A check has `retries: 10` and `delay: 2`. Roughly how long can it wait?

<details>
<summary>Answers</summary>

1.

```yaml
---
- name: Exercise
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Create three groups
      ansible.builtin.group:
        name: "{{ item }}"
      loop:
        - sales
        - support
        - billing
```

2. The original item of the loop, such as `/etc/hosts`.
3. About 20 seconds, plus the time the checks themselves take.

</details>

---

## 8. Quick recap

- `loop` repeats a task, and `item` is the current value.
- Give a list straight to modules that accept one.
- After a loop, look in `results`.
- `until`, `retries` and `delay` wait for something to be ready.

**Next page:** [14 Handlers](14-handlers.md)
