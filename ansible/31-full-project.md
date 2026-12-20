# The Full Project

> **Before this page:** pages [22](22-roles.md) and [24](24-vault.md). This project uses almost everything before them.
>
> **By the end of this page** one command builds the whole Green Store: two web servers and a password-protected database, then proves that it works.

This is where the pieces become one thing. Type it yourself. When something breaks, page [34](34-troubleshooting.md) helps.

---

## 1. What we are building

**Read the diagram from left to right.** It is the order of the four plays in `site.yml`.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    A["Every server<br/>role common"] --> B["db1<br/>role database"]
    B --> C["web1 and web2<br/>role webserver"]
    C --> D["Prove that<br/>it works"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C a
    class D b
```

Make a folder `project/shop` with these files:

```text
shop/
├── ansible.cfg
├── site.yml
├── inventories/production/
│   ├── hosts.ini
│   └── group_vars/all/
│       ├── vars.yml
│       └── vault.yml
└── roles/
    ├── common/tasks/main.yml
    ├── database/tasks/main.yml
    ├── database/handlers/main.yml
    ├── webserver/tasks/main.yml
    └── webserver/templates/index.html.j2
```

If your lab is older than this page, check that `db1` in `lab/compose.yaml` has the `cap_add` lines shown on page [03](03-build-the-lab.md), then run `docker compose up -d`. Without them Redis cannot be restarted inside a container.

---

## 2. Settings and inventory

**Input file** (`project/shop/ansible.cfg`):
```ini
[defaults]
inventory = inventories/production/hosts.ini
# Lab only: keep host key checking on for real servers
host_key_checking = False
interpreter_python = auto_silent
```

**Input file** (`project/shop/inventories/production/hosts.ini`):
```ini
[web]
web1
web2

[db]
db1

[all:vars]
ansible_user=deploy
```

**Input file** (`project/shop/inventories/production/group_vars/all/vars.yml`):
```yaml
shop_name: Green Store
products:
  - { name: Apple, price: 30 }
  - { name: Mango, price: 60 }

# The real value is encrypted in vault.yml
redis_password: "{{ vault_redis_password }}"
```

**Input file** (`project/shop/inventories/production/group_vars/all/vault.yml`), before encryption:
```yaml
vault_redis_password: Shop-Lab-Pass-42
```

A staging copy later is just a second folder, `inventories/staging`.

---

## 3. The roles

**Input file** (`project/shop/roles/common/tasks/main.yml`):
```yaml
---
- name: Refresh the package list
  ansible.builtin.apt:
    update_cache: true
  changed_when: false

- name: Put a notice on the server
  ansible.builtin.copy:
    content: "{{ shop_name }}. Managed by Ansible.\n"
    dest: /etc/motd
    mode: "0644"
```

**Input file** (`project/shop/roles/database/tasks/main.yml`):
```yaml
---
- name: Install Redis
  ansible.builtin.apt:
    name: redis-server
    state: present

- name: Listen on the network and ask for a password
  ansible.builtin.lineinfile:
    path: /etc/redis/redis.conf
    regexp: "{{ item.regexp }}"
    line: "{{ item.line }}"
  loop:
    - { regexp: '^bind ', line: 'bind 0.0.0.0' }
    - { regexp: '^(# )?requirepass ', line: "requirepass {{ redis_password }}" }
  no_log: true
  notify: Restart Redis

- name: Make sure Redis is running
  ansible.builtin.service:
    name: redis-server
    state: started
```

**Input file** (`project/shop/roles/database/handlers/main.yml`):
```yaml
---
- name: Restart Redis
  ansible.builtin.service:
    name: redis-server
    state: restarted
```

**Input file** (`project/shop/roles/webserver/tasks/main.yml`):
```yaml
---
- name: Install nginx and the Redis client
  ansible.builtin.apt:
    name:
      - nginx
      - redis-tools
    state: present

- name: Make the home page
  ansible.builtin.template:
    src: index.html.j2
    dest: /var/www/html/index.html
    mode: "0644"

- name: Make sure nginx is running
  ansible.builtin.service:
    name: nginx
    state: started
```

**Input file** (`project/shop/roles/webserver/templates/index.html.j2`):
```jinja
<h1>{{ shop_name }}</h1>
<p>Served by {{ inventory_hostname }}</p>
<ul>
{% for product in products %}
  <li>{{ product.name }}: Rs {{ product.price }}</li>
{% endfor %}
</ul>
```

---

## 4. The playbook

**Input file** (`project/shop/site.yml`):
```yaml
---
- name: Prepare every server
  hosts: all
  become: true
  roles:
    - common

- name: Set up the database
  hosts: db
  become: true
  roles:
    - database

- name: Set up the web servers
  hosts: web
  become: true
  roles:
    - webserver

- name: Prove that the shop works
  hosts: web
  gather_facts: false

  tasks:
    - name: Test the running shop
      when: not ansible_check_mode   # nothing is really there in a check run
      block:
        - name: Ask the website
          ansible.builtin.uri:
            url: http://localhost
            return_content: true
          register: page

        - name: The shop name is on the page
          ansible.builtin.assert:
            that:
              - shop_name in page.content
            quiet: true

        - name: This web server can reach the database
          ansible.builtin.command: "redis-cli -h {{ groups['db'][0] }} ping"
          environment:
            REDISCLI_AUTH: "{{ redis_password }}"
          register: reply
          changed_when: false
          failed_when: "'PONG' not in reply.stdout"
          no_log: true
```

The last play matters most. A playbook that finishes without errors is not the same as a shop that works.

---

## 5. Run it

Inside the control machine, point Ansible at this project's settings, save a vault password outside the project, and encrypt the secret.

**Command:**
```bash
cd /work/shop
export ANSIBLE_CONFIG=$PWD/ansible.cfg
echo 'lab-vault-password' > ~/.vault_pass
ansible-vault encrypt inventories/production/group_vars/all/vault.yml --vault-password-file ~/.vault_pass
ansible-playbook site.yml --vault-password-file ~/.vault_pass
```
**Sample Output** (the end):
```text
db1                        : ok=8    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web1                       : ok=10   changed=4    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web2                       : ok=10   changed=4    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
```

Run the last command again.

**Sample Output** (the end):
```text
db1                        : ok=7    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web1                       : ok=10   changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
web2                       : ok=10   changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
```

**`changed=0` everywhere. That is the goal of every project.**

On the first run your `changed` numbers may be lower than shown, because earlier pages already installed nginx.

---

## 6. Look at the result

**Command:**
```bash
python3 -c "import urllib.request as u; print(u.urlopen('http://web1').read().decode())"
ansible web1 -a 'redis-cli -h db1 ping' --vault-password-file ~/.vault_pass
```
**Sample Output:**
```text
<h1>Green Store</h1>
<p>Served by web1</p>
<ul>
  <li>Apple: Rs 30</li>
  <li>Mango: Rs 60</li>
</ul>
...
web1 | CHANGED | rc=0 >>
NOAUTH Authentication required.
```

The page is served, and the database **refuses** anyone without the password. In your browser, <http://localhost:8081> shows the same page.

---

## 7. Preview a change

**Command:**
```bash
ansible-playbook site.yml --vault-password-file ~/.vault_pass --check --diff -e shop_name=Blue
```
**Sample Output** (one part):
```text
-<h1>Green Store</h1>
+<h1>Blue</h1>
 <p>Served by web1</p>
```

Nothing was changed. The test tasks were skipped, because of the `when: not ansible_check_mode` line. Without it, check mode **fails** there: `uri` does not run, so there is no page to check.

When you finish, go back to the lab's own settings:

**Command:**
```bash
cd /work
export ANSIBLE_CONFIG=/work/ansible.cfg
```

---

## 8. Try it yourself

1. Add a product to `vars.yml`. Which servers change?
2. Why is the password in a variable called `vault_redis_password`, and then copied to `redis_password`?
3. Change the password with `-e vault_redis_password=Another-Pass-7`. Which handler runs?

<details>
<summary>Answers</summary>

1. `web1` and `web2`, since only their page uses the list.
2. So that you can search for `redis_password` and find where it comes from, although `vault.yml` is encrypted.
3. `Restart Redis`, on `db1` only.

</details>

---

## 9. Quick recap

- One `site.yml`, one role for each job, one inventory for each environment.
- Secrets live in an encrypted file.
- Finish with tasks that **prove** it works, and expect `changed=0` on the second run.

**Next page:** [32 Rolling updates](32-rolling-updates.md)
