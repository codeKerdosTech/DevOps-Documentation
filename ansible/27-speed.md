# Speed and Execution Control

> **Before this page:** page [26](26-delegation-and-run-once.md).
>
> **By the end of this page** you know why a playbook is slow and which settings make it faster.

A playbook that takes one minute on three servers can take an hour on three hundred. Do not guess. **Measure**, then change one thing.

---

## 1. Forks: how many at once

Ansible works on **5 servers at a time** unless told otherwise.

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    T["One task<br/>many servers"] --> B1["first batch<br/>up to forks"]
    B1 --> B2["next servers<br/>as slots free up"]
    B2 --> N["next task"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class T,N a
    class B1,B2 b
```

**Input file** (`project/slow.yml`):
```yaml
---
- name: Every server takes three seconds
  hosts: all
  gather_facts: false

  tasks:
    - name: Pretend to work
      ansible.builtin.command: sleep 3
      changed_when: false
```

**Command:**
```bash
time ansible-playbook slow.yml -f 1
time ansible-playbook slow.yml -f 5
```
**Sample Output** (only the time, yours will differ):
```text
real 11.3 seconds
real 4.6 seconds
```

One at a time, three 3-second jobs add up. All together, they take about as long as one. Set it for a project with `forks = 20` under `[defaults]`. More forks need more memory and processor on the control machine.

`throttle: 1` does the opposite for a single task: `throttle.yml`, the same play with that line, took 12.3 seconds here.

---

## 2. Strategies

By default (`linear`), **all** servers finish a task before any starts the next. With `free`, each server runs ahead on its own.

**Input file** (`project/strategy.yml`):
```yaml
---
- name: One server is much slower than the others
  hosts: all
  gather_facts: false
  strategy: linear

  tasks:
    - name: Step one, slow on web1
      ansible.builtin.command: "sleep {{ 5 if inventory_hostname == 'web1' else 0 }}"
      changed_when: false

    - name: Step two
      ansible.builtin.command: "true"
      changed_when: false
```

`strategy-free.yml` is the same with `strategy: free`.

**Input file** (`project/strategy-free.yml`):
```yaml
---
- name: One server is much slower than the others
  hosts: all
  gather_facts: false
  strategy: free

  tasks:
    - name: Step one, slow on web1
      ansible.builtin.command: "sleep {{ 5 if inventory_hostname == 'web1' else 0 }}"
      changed_when: false

    - name: Step two
      ansible.builtin.command: "true"
      changed_when: false
```

**Command:**
```bash
ansible-playbook strategy-free.yml
```
**Sample Output:**
```text
TASK [Step one, slow on web1] **************************************************
ok: [web2]
ok: [db1]

TASK [Step two] ****************************************************************
ok: [web2]
ok: [db1]

TASK [Step one, slow on web1] **************************************************
ok: [web1]

TASK [Step two] ****************************************************************
ok: [web1]
```

`web2` and `db1` did not wait for the slow `web1`. Use `free` only when the servers do not depend on each other.

---

## 3. Long jobs: async

A long task holds the connection open, and may be cut off. `async` sets the longest time allowed, and `poll` how often to look.

**Input file** (`project/async.yml`), where `poll: 0` means "start it and move on":
```yaml
---
- name: Start a long job and come back for it
  hosts: web1
  gather_facts: false

  tasks:
    - name: Start the job and do not wait
      ansible.builtin.command: sleep 10
      async: 60
      poll: 0
      register: job

    - name: Do something else meanwhile
      ansible.builtin.debug:
        msg: "The job is running in the background"

    - name: Now wait for it to finish
      ansible.builtin.async_status:
        jid: "{{ job.ansible_job_id }}"
      register: result
      until: result is finished
      retries: 15
      delay: 2
```

**Command:**
```bash
ansible-playbook async.yml
```
**Sample Output** (shortened, the number of retries will differ):
```text
    "msg": "The job is running in the background"
...
FAILED - RETRYING: [web1]: Now wait for it to finish (14 retries left).
...
changed: [web1]
```

**Input file** (`project/too-slow.yml`):
```yaml
---
- name: A job that takes longer than allowed
  hosts: web1
  gather_facts: false

  tasks:
    - name: Give it at most 3 seconds
      ansible.builtin.command: sleep 10
      async: 3
      poll: 1
```

**Command:**
```bash
ansible-playbook too-slow.yml
```
**Sample Output** (shortened):
```text
ASYNC FAILED on web1: jid=j702334695511.516
```

The message with it varies from run to run: `Timeout exceeded`, or the unclear `async task produced unparsable results`. **If you see either, check whether your `async` time is long enough.**

---

## 4. Pipelining and facts

**Pipelining** sends the module over one SSH connection, without copying a file first.

**Input file** (`project/many.yml`):
```yaml
---
- name: Many small tasks
  hosts: all
  gather_facts: false

  tasks:
    - name: A tiny job, fifteen times
      ansible.builtin.command: "true"
      changed_when: false
      loop: "{{ range(15) | list }}"
```

**Command:**
```bash
time ansible-playbook many.yml
time ANSIBLE_PIPELINING=True ansible-playbook many.yml
```
**Sample Output** (only the time):
```text
real 6.6 seconds
real 5.2 seconds
```

The gain is bigger over a real network. Switch it on with `pipelining = True` under `[ssh_connection]`.

### Cache facts

Gathering facts takes time on every run. Ansible can remember them.

**Input file** (`project/facts-twice.yml`):
```yaml
---
- name: Uses a fact
  hosts: all

  tasks:
    - name: Show it
      ansible.builtin.debug:
        msg: "{{ ansible_facts['distribution'] }}"
```

**Command** (run the playbook twice):
```bash
export ANSIBLE_GATHERING=smart ANSIBLE_CACHE_PLUGIN=jsonfile ANSIBLE_CACHE_PLUGIN_CONNECTION=/tmp/factcache
ansible-playbook facts-twice.yml
ansible-playbook facts-twice.yml
```

The second run has **no `Gathering Facts` task**, and still knows the answer. The danger: the facts may be **old**. Run `unset` on the three variables when you finish.

---

## 5. Find the slow task

**Command:**
```bash
ANSIBLE_CALLBACKS_ENABLED=ansible.posix.profile_tasks ansible-playbook lb-setup.yml
```
**Sample Output** (the end):
```text
Both web servers start as active ---------------------------------------- 0.61s
A folder with one file for each active server --------------------------- 0.43s
```

The slowest tasks come first. Fix those.

---

## 6. A checklist

| Step | Change |
|------|--------|
| 1 | Measure with `profile_tasks` |
| 2 | Give `apt` a list instead of a loop |
| 3 | `gather_facts: false` where facts are not used |
| 4 | Raise `forks` |
| 5 | Turn on `pipelining` |

---

## 7. Try it yourself

1. What is the default number of forks?
2. With `poll: 0`, how do you find out whether the job finished?
3. Which strategy lets a fast server run ahead?

<details>
<summary>Answers</summary>

1. 5
2. `ansible.builtin.async_status` with the job id.
3. `free`

</details>

---

## 8. Quick recap

- `forks` sets how many servers run at once.
- `free` lets servers run ahead. `async` handles long jobs.
- `pipelining` and fact caching save time.
- **Measure first.**

**Next page:** [28 Dynamic inventory](28-dynamic-inventory.md)
