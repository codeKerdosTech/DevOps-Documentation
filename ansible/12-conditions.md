# Conditions

> **Before this page:** page [11](11-facts-magic-register.md). Your lab is running and `web.yml` from page [07](07-first-playbook.md) has been run.
>
> **By the end of this page** a task runs only on the servers, and at the times, where it should.

"Restart the service, but only on the web servers. Install this, but only on Debian. Clean up, but only if I ask." Real work is full of **only if**. In Ansible that is one word: `when`.

---

## 1. `when`

**Read the diagram from left to right.** Ansible asks the question separately for **each server**.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    T["Task with<br/>when"] --> Q{"True for<br/>this server?"}
    Q -- "yes" --> R["run it"]
    Q -- "no" --> S["skipping"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef c fill:#EAECEE,stroke:#707B7C,color:#000
    class T,Q a
    class R b
    class S c
```

**Input file** (`project/cond.yml`):
```yaml
---
- name: Do different things on different servers
  hosts: all

  tasks:
    - name: Only on web servers
      ansible.builtin.debug:
        msg: "I serve web pages"
      when: "'web' in group_names"

    - name: Only on Debian with enough memory
      ansible.builtin.debug:
        msg: "Debian with over 1 GB"
      when:
        - ansible_facts['distribution'] == "Debian"
        - ansible_facts['memtotal_mb'] > 1000

    - name: Only on the Red Hat family
      ansible.builtin.debug:
        msg: "you will not see this here"
      when: ansible_facts['os_family'] == "RedHat"
```

**Command:**
```bash
ansible-playbook cond.yml
```
**Sample Output** (the second task left out):
```text
TASK [Only on web servers] *****************************************************
ok: [web1] => {
    "msg": "I serve web pages"
}
ok: [web2] => {
    "msg": "I serve web pages"
}
skipping: [db1]
...
TASK [Only on the Red Hat family] **********************************************
skipping: [web1]
skipping: [web2]
skipping: [db1]
```

**Do not put `{{ }}` in `when`.** The line is already read as an expression.

---

## 2. Writing conditions

| You want | Write |
|----------|-------|
| Equal, not equal | `x == "Debian"`, `x != "Debian"` |
| Bigger, smaller | `x > 1000`, `x <= 80` |
| **Both** true | A list under `when:`, or `a and b` |
| **Either** true | `a or b` |
| Opposite | `not a` |
| Contained in | `"'web' in group_names"` |
| A variable exists | `x is defined` |

A line that starts with a quote character needs quotes around the whole condition, as in `"'web' in group_names"`.

---

## 3. Decide from what you found

Combine `register` with `when`.

**Input file** (`project/closed.yml`):
```yaml
---
- name: Is the shop open?
  hosts: web
  gather_facts: false

  tasks:
    - name: Look for the maintenance flag
      ansible.builtin.stat:
        path: /opt/maintenance
      register: flag

    - name: Say we are closed
      ansible.builtin.debug:
        msg: "{{ inventory_hostname }} is closed"
      when: flag.stat.exists

    - name: Say we are open
      ansible.builtin.debug:
        msg: "{{ inventory_hostname }} is open"
      when: not flag.stat.exists
```

**Command** (run it, put a flag file on web2, run it again):
```bash
ansible-playbook closed.yml
ansible web2 -m file -a 'path=/opt/maintenance state=touch' --become
ansible-playbook closed.yml
```
**Sample Output** (the last run):
```text
TASK [Say we are closed] *******************************************************
skipping: [web1]
ok: [web2] => {
    "msg": "web2 is closed"
}

TASK [Say we are open] *********************************************************
ok: [web1] => {
    "msg": "web1 is open"
}
skipping: [web2]
```

### React to a change

`is changed`, `is failed`, `is succeeded` and `is skipped` ask about a registered result.

**Input file** (`project/changed.yml`):
```yaml
---
- name: React to what just happened
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Write a notice
      ansible.builtin.copy:
        content: "Open from 9 to 6\n"
        dest: /opt/notice.txt
        mode: "0644"
      register: notice

    - name: Only when the notice changed
      ansible.builtin.debug:
        msg: "Tell the staff about the new hours"
      when: notice is changed
```

**Command:**
```bash
ansible-playbook changed.yml
ansible-playbook changed.yml
```
**Sample Output** (the second task, first run and then second run):
```text
    "msg": "Tell the staff about the new hours"
skipping: [web1]
```

---

## 4. The answer must be true or false

**Input file** (`project/not-boolean.yml`):
```yaml
---
- name: A condition that is not true or false
  hosts: web1
  gather_facts: false
  vars:
    shop_name: Green Store

  tasks:
    - name: Greet if there is a name
      ansible.builtin.debug:
        msg: "hello"
      when: shop_name
```

**Command:**
```bash
ansible-playbook not-boolean.yml
```
**Sample Output** (shortened):
```text
[ERROR]: Task failed: A 'when' expression failed: Conditional result (True) was derived from value of type 'str' at '/work/not-boolean.yml:6:16'. Conditionals must have a boolean result.
```

`shop_name` is **text**, not a yes-or-no. Older Ansible versions accepted this, so you will see it in old playbooks. Say what you mean instead: `when: shop_name | length > 0`.

### The command line trap

A value from `-e name=value` is **always text**. The `bool` filter turns it into true or false.

**Input file** (`project/clean.yml`):
```yaml
---
- name: A switch from the command line
  hosts: web1
  gather_facts: false

  tasks:
    - name: Clean up, only when asked
      ansible.builtin.debug:
        msg: "cleaning"
      when: do_cleanup | default(false) | bool
```

**Command:**
```bash
ansible-playbook clean.yml -e do_cleanup=true
ansible-playbook clean.yml -e do_cleanup=false
```
**Sample Output** (first run, then second):
```text
    "msg": "cleaning"
skipping: [web1]
```

Without `| bool`, both runs stop with the error above. `default(false)` covers the case where nobody gives the value.

---

## 5. Common mistakes

| Mistake | Fix |
|---------|-----|
| `when: "{{ x }} == 1"` | `when: x == 1` |
| `when: x == Debian` | `when: x == "Debian"`. Without quotes it is a variable name |
| Using a text value as yes or no | `when: x \| bool` |
| Comparing a number given by `-e` | `when: x \| int > 5` |

---

## 6. Try it yourself

1. Write a task that runs only on `web2`.
2. What is wrong with `when: ansible_facts['distribution'] == Debian`?
3. In section 3, how do you open web2 again?

<details>
<summary>Answers</summary>

1.

```yaml
---
- name: Exercise
  hosts: web
  gather_facts: false

  tasks:
    - name: Only web2 speaks
      ansible.builtin.debug:
        msg: "I am web2"
      when: inventory_hostname == "web2"
```

2. `Debian` needs quotes. Without them Ansible looks for a variable called `Debian`.
3. Remove the flag file: `ansible web2 -m file -a 'path=/opt/maintenance state=absent' --become`

</details>

---

## 7. Quick recap

- `when` is checked for each server. No `{{ }}`.
- A list means **and**. Use `or` and `not` as words.
- Use `register` with `when` to decide from what you found.
- The result must be **true or false**. Use `| bool` for values from `-e`.

**Next page:** [13 Loops](13-loops.md)
