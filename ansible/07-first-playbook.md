# Your First Playbook

> **Before this page:** page [06](06-yaml-from-zero.md). Your lab is running.
>
> **By the end of this page** your two web servers show a real website, built by a file you wrote.

Ad-hoc commands are good for a quick question. But next week somebody asks you to set up the same web server again. Which commands did you type, and in which order? A **playbook** is those steps written down, so that anyone can run them, any time, with the same result.

---

## 1. What we are building

**Read the diagram from left to right.** Three tasks turn an empty server into a website.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    A["Empty<br/>web server"] --> B["1. Install<br/>nginx"]
    B --> C["2. Copy<br/>home page"]
    C --> D["3. Start<br/>nginx"]
    D --> E["Website<br/>is live"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C,D a
    class E b
```

---

## 2. The two files

Create both in `project/`.

**Input file** (`project/index.html`):
```html
<h1>Welcome to our shop</h1>
```

**Input file** (`project/web.yml`):
```yaml
---
- name: Set up the shop website
  hosts: web
  become: true

  tasks:
    - name: Install nginx
      ansible.builtin.apt:
        name: nginx
        state: present
        update_cache: true

    - name: Put our home page in place
      ansible.builtin.copy:
        src: index.html
        dest: /var/www/html/index.html
        mode: "0644"

    - name: Make sure nginx is running
      ansible.builtin.service:
        name: nginx
        state: started
```

| Line | Meaning |
|------|---------|
| `---` | Start of a YAML document |
| `- name: Set up the shop website` | A **play**, with a name you choose |
| `hosts: web` | Which servers, using the same patterns as page [04](04-inventory-and-ad-hoc.md) |
| `become: true` | Do every task as root |
| `tasks:` | The list of jobs, **run from top to bottom** |
| `- name: Install nginx` | A **task**. The name appears on screen |
| `ansible.builtin.apt:` | The **module** |
| `name:`, `state:` | The module's **arguments** |

---

## 3. Check, then run

**Command:**
```bash
ansible-playbook web.yml --syntax-check
ansible-playbook web.yml --list-tasks
```
**Sample Output:**
```text
playbook: web.yml

playbook: web.yml

  play #1 (web): Set up the shop website	TAGS: []
    tasks:
      Install nginx	TAGS: []
      Put our home page in place	TAGS: []
      Make sure nginx is running	TAGS: []
```

Neither command touched a server. Now run it.

**Command:**
```bash
ansible-playbook web.yml
```
**Sample Output:**
```text
PLAY [Set up the shop website] *************************************************

TASK [Gathering Facts] *********************************************************
ok: [web1]
ok: [web2]

TASK [Install nginx] ***********************************************************
changed: [web1]
changed: [web2]

TASK [Put our home page in place] **********************************************
changed: [web2]
changed: [web1]

TASK [Make sure nginx is running] **********************************************
changed: [web1]
changed: [web2]

PLAY RECAP *********************************************************************
web1                       : ok=4    changed=3    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web2                       : ok=4    changed=3    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
```

**Open http://localhost:8081 in your browser.** That is web1. Port 8082 is web2.

---

## 4. Read the output

| Part | Meaning |
|------|---------|
| `PLAY [...]` | A play is starting |
| `TASK [Gathering Facts]` | Ansible looks at each server first. You did not write this task |
| `ok` | Already correct, or only looked |
| `changed` | Ansible changed something |
| `PLAY RECAP` | The score for each server. `ok` **includes** the changed ones |

**Ansible finishes one task on all servers before it starts the next.**

---

## 5. Run it again

**Command:**
```bash
ansible-playbook web.yml
```
**Sample Output** (the recap):
```text
web1                       : ok=4    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web2                       : ok=4    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
```

`changed=0`: everything is already as you described it. Now change the page and run once more.

**Command:**
```bash
echo '<h1>Big sale today</h1>' > index.html
ansible-playbook web.yml
ansible web -a 'curl -s localhost'
```
**Sample Output** (the recap and the last command):
```text
web1                       : ok=4    changed=1    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web2                       : ok=4    changed=1    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web2 | CHANGED | rc=0 >>
<h1>Big sale today</h1>
web1 | CHANGED | rc=0 >>
<h1>Big sale today</h1>
```

`changed=1`: only the page was different, so only the page was copied.

> If you stop and start the lab, nginx does not start by itself, because these containers are simpler than real servers. Run `web.yml` again and the third task starts it. On a real server you would also add `enabled: true` to the service task, so that nginx starts at boot. The lab cannot show that.

---

## 6. When a task fails

**Input file** (`project/typo.yml`):
```yaml
---
- name: A play with a mistake
  hosts: web
  become: true

  tasks:
    - name: Install a package that does not exist
      ansible.builtin.apt:
        name: nginxx
        state: present

    - name: This task never runs
      ansible.builtin.debug:
        msg: you will not see this
```

**Command:**
```bash
ansible-playbook typo.yml
```
**Sample Output** (shortened):
```text
TASK [Install a package that does not exist] ***********************************
[ERROR]: Task failed: Module failed: No package matching 'nginxx' is available
Origin: /work/typo.yml:7:7

fatal: [web2]: FAILED! => {"changed": false, "msg": "No package matching 'nginxx' is available"}
fatal: [web1]: FAILED! => {"changed": false, "msg": "No package matching 'nginxx' is available"}

PLAY RECAP *********************************************************************
web1                       : ok=1    changed=0    unreachable=0    failed=1    skipped=0    rescued=0    ignored=0   
web2                       : ok=1    changed=0    unreachable=0    failed=1    skipped=0    rescued=0    ignored=0   
```

The second task **never ran**. A server that fails a task is dropped from the rest of the play.

**To fix any failure:** read `msg`, open the file at the line shown after `Origin`, correct it and run again. Running again is safe.

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Forgetting `become: true` | `Permission denied` | Add it to the play |
| No `name` on tasks | The output is hard to follow | Name every task |
| Running `ansible web.yml` | An error | Playbooks need `ansible-playbook` |
| Tasks in the wrong order | Starting a program before installing it | Put them in the order a person would do them |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Playbook** | A YAML file of plays |
| **Play** | Tasks for a group of servers |
| **Task** | One module with its arguments |
| **Recap** | The final score per server |

---

## 9. Try it yourself

1. Add a fourth task to `web.yml` that installs the package `tree`.
2. Run the playbook twice. What is `changed` the second time?
3. Which option shows the tasks without running them?

<details>
<summary>Answers</summary>

1. Add this under the other tasks, with the same indentation:

```yaml
    - name: Install tree
      ansible.builtin.apt:
        name: tree
        state: present
```

2. `changed=0`
3. `--list-tasks`

</details>

---

## 10. Quick recap

- A **playbook** is your steps written down: plays, then tasks, then modules.
- `ansible-playbook web.yml` runs it. `--syntax-check` and `--list-tasks` look without touching.
- Run it again and only real differences are changed.
- A failed server stops at the failed task.

**Next page:** [08 Modules and ansible-doc](08-modules-and-ansible-doc.md)
