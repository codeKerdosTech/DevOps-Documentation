# Rolling Updates

> **Before this page:** pages [14](14-handlers.md) and [26](26-delegation-and-run-once.md).
>
> **By the end of this page** you can release a new version while visitors are still shopping, and stop a bad release after one server.

Stop every web server at once to update them, and the shop is closed. Update them **a few at a time**, and nobody notices.

---

## 1. serial

Normally a play runs each task on all servers before the next task. With `serial: 1`, the **whole play** finishes on one server, then starts on the next.

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    A["Update web1<br/>web2 serves"] --> B{"web1<br/>healthy?"}
    B -- "yes" --> C["Update web2<br/>web1 serves"]
    B -- "no" --> D["Stop<br/>web2 untouched"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef c fill:#FDEBD0,stroke:#B9770E,color:#000
    class A,B a
    class C b
    class D c
```

---

## 2. A real load balancer

This time `db1` runs nginx as a load balancer in front of `web1` and `web2`. Put these four files in `project/rolling`.

**Input file** (`project/rolling/balancer.conf`):
```nginx
upstream shop {
    server web1;
    server web2;
}

server {
    listen 80 default_server;

    location / {
        proxy_pass http://shop;
    }
}
```

**Input file** (`project/rolling/lb.yml`):
```yaml
---
- name: Web servers run nginx
  hosts: web
  become: true

  tasks:
    - name: Install nginx
      ansible.builtin.apt:
        name: nginx
        state: present
        update_cache: true

    - name: Start nginx
      ansible.builtin.service:
        name: nginx
        state: started

- name: db1 plays the load balancer
  hosts: db
  become: true

  tasks:
    - name: Install nginx
      ansible.builtin.apt:
        name: nginx
        state: present
        update_cache: true

    - name: Send visitors to the web servers
      ansible.builtin.copy:
        src: balancer.conf
        dest: /etc/nginx/sites-available/default
        mode: "0644"

    - name: Restart nginx with the new settings
      ansible.builtin.service:
        name: nginx
        state: restarted
```

**Input file** (`project/rolling/deploy.yml`), where stopping and starting nginx plays the part of restarting an application:
```yaml
---
- name: Update the web servers
  hosts: web
  become: true
  gather_facts: false
  serial: "{{ batch | default(1) }}"

  vars:
    version: 2
    broken: false

  tasks:
    - name: Stop the application
      ansible.builtin.service:
        name: nginx
        state: stopped

    - name: Install the new version, which takes a while
      ansible.builtin.command: sleep 3
      changed_when: true

    - name: Put the new page in place
      ansible.builtin.copy:
        content: "{{ 'Oops' if broken | bool else 'Version ' ~ version }}\n"
        dest: /var/www/html/index.html
        mode: "0644"

    - name: Start the application
      ansible.builtin.service:
        name: nginx
        state: started

    - name: Check that the right version answers
      ansible.builtin.uri:
        url: http://localhost
        return_content: true
      register: page
      until: page.status == 200
      retries: 5
      delay: 1

    - name: Stop the whole update if the page is wrong
      ansible.builtin.assert:
        that:
          - "'Version ' ~ version in page.content"
```

**Input file** (`project/rolling/watch.py`), an impatient visitor:
```python
"""Visit the load balancer 100 times, about five times a second."""
import collections
import time
import urllib.request

answers = collections.Counter()
for _ in range(100):
    try:
        with urllib.request.urlopen("http://db1", timeout=2) as reply:
            answers[reply.status] += 1
    except Exception as error:
        answers[getattr(error, "code", "no answer")] += 1
    time.sleep(0.2)

print("answers:", dict(answers))
```

**Command:**
```bash
cd /work/rolling
ansible-playbook -i ../inventory.ini lb.yml
ansible-playbook -i ../inventory.ini deploy.yml -e version=1
```

---

## 3. Watch the difference

Open a **second terminal** into the control machine, with `docker compose exec control bash` and then `cd /work/rolling`. Start the visitor there, then quickly start the update in the first.

**First, both servers at once.**

**Command** (second terminal, then first):
```bash
python3 watch.py
ansible-playbook -i ../inventory.ini deploy.yml -e batch=2
```
**Sample Output** (of the visitor, your numbers will differ):
```text
answers: {200: 66, 502: 34}
```

`502` means the load balancer found no server to ask. **A third of the visitors saw an error.**

**Now one at a time,** which is the default in our playbook.

**Command** (second terminal, then first):
```bash
python3 watch.py
ansible-playbook -i ../inventory.ini deploy.yml -e version=3
```
**Sample Output:**
```text
answers: {200: 100}
```

**Every visitor was served.**

> Here nginx notices a stopped server by itself. In real life, first tell the load balancer to **stop sending visitors** to that server, with a delegated task, and add it back after the check.

---

## 4. A bad release

**Command:**
```bash
ansible-playbook -i ../inventory.ini deploy.yml -e version=4 -e broken=true
ansible web -i ../inventory.ini -a 'cat /var/www/html/index.html'
```
**Sample Output** (shortened):
```text
fatal: [web1]: FAILED! => {
...
web1                       : ok=5    changed=4    unreachable=0    failed=1    skipped=0    rescued=0    ignored=0   
...
web1 | CHANGED | rc=0 >>
Oops
web2 | CHANGED | rc=0 >>
Version 3
```

The play stopped at the first batch. **`web2` never received the bad version.** Note that `web1` is still broken and still answering. Release the good version again to repair it:

**Command:**
```bash
ansible-playbook -i ../inventory.ini deploy.yml -e version=3
```

---

## 5. Choosing the batch size

| Setting | Meaning |
|---------|---------|
| `serial: 2` | Two servers at a time |
| `serial: "25%"` | A quarter of the group at a time |
| `serial: [1, "100%"]` | One first as a trial, called a **canary**, then all the rest |
| `max_fail_percentage: 10` | Give up when more than 10 percent of a batch fails |
| `any_errors_fatal: true` | One failure stops everything |

---

## 6. Try it yourself

1. With 20 servers and `serial: "25%"`, how many batches are there?
2. Why is the health check inside the play and not after it?
3. What does `run_once` do in a play with `serial: 1`?

<details>
<summary>Answers</summary>

1. 4 batches of 5.
2. So that a failure stops the play **before** the next batch.
3. Runs once for **each** batch.

</details>

---

## 7. Quick recap

- `serial` updates servers in batches.
- Check health **inside** the play.
- A canary limits the damage of a bad release.

**Next page:** [33 CI/CD](33-ci-cd.md)
