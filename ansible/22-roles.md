# Roles

> **Before this page:** page [21](21-include-and-import.md), and templates and handlers from pages [14](14-handlers.md) and [15](15-templates.md).
>
> **By the end of this page** you can package everything about a web server into one folder that any playbook can use in one line.

Your web server setup is now tasks, handlers, templates, files and variables. A colleague asks for it. What do you send them? A **role** is the answer: one folder with everything in its proper place.

---

## 1. The folder

**Command:**
```bash
ansible-galaxy role init roles/demo
find roles/demo | sort
```
**Sample Output** (shortened):
```text
- Role roles/demo was created successfully
roles/demo
...
roles/demo/defaults/main.yml
...
roles/demo/handlers/main.yml
...
roles/demo/tasks/main.yml
```

**Read the diagram from left to right.** Ansible finds each part by its folder name. You do not write any paths.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 8, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    R["roles/webserver"] --> T["tasks<br/>the work"]
    R --> H["handlers"]
    R --> P["templates and files"]
    R --> D["defaults and vars"]
    R --> M["meta<br/>needs and checks"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class R a
    class T,H,P,D,M b
```

---

## 2. Build a web server role

**Input file** (`project/roles/webserver/defaults/main.yml`):
```yaml
# Values that the user of the role is expected to change
shop_name: My Shop
max_upload_mb: 1
```

**Input file** (`project/roles/webserver/vars/main.yml`):
```yaml
# Values the role needs and the user should leave alone
web_root: /var/www/html
```

**Input file** (`project/roles/webserver/tasks/main.yml`):
```yaml
- name: Install nginx
  ansible.builtin.apt:
    name: nginx
    state: present
    update_cache: true

- name: Set the upload limit
  ansible.builtin.template:
    src: upload.conf.j2
    dest: /etc/nginx/conf.d/upload.conf
    mode: "0644"
  notify: Reload nginx

- name: Make the home page
  ansible.builtin.template:
    src: index.html.j2
    dest: "{{ web_root }}/index.html"
    mode: "0644"

- name: Make sure nginx is running
  ansible.builtin.service:
    name: nginx
    state: started

- name: Show what was used
  ansible.builtin.debug:
    msg: "{{ shop_name }} in {{ web_root }}"
```

**Input file** (`project/roles/webserver/handlers/main.yml`):
```yaml
- name: Reload nginx
  ansible.builtin.service:
    name: nginx
    state: reloaded
```

**Input file** (`project/roles/webserver/templates/index.html.j2`):
```text
<h1>{{ shop_name }}</h1>
<p>Served by {{ inventory_hostname }}</p>
```
**Input file** (`project/roles/webserver/templates/upload.conf.j2`):
```text
client_max_body_size {{ max_upload_mb }}m;
```

### Needs and checks

`meta/main.yml` lists roles that must run first. `meta/argument_specs.yml` describes the values the role accepts, and Ansible checks them.

**Input file** (`project/roles/webserver/meta/main.yml`):
```yaml
dependencies:
  - role: common
```

**Input file** (`project/roles/webserver/meta/argument_specs.yml`):
```yaml
argument_specs:
  main:
    short_description: Set up the shop web server
    options:
      shop_name:
        type: str
        description: Name shown on the home page
      max_upload_mb:
        type: int
        description: Biggest upload in megabytes
```

**Input file** (`project/roles/common/tasks/main.yml`):
```yaml
- name: Put a notice on every server
  ansible.builtin.copy:
    content: "This server is managed by Ansible\n"
    dest: /etc/motd
    mode: "0644"
```

---

## 3. Use it

**Input file** (`project/site.yml`):
```yaml
---
- name: Set up the web servers
  hosts: web
  become: true

  roles:
    - role: webserver
      vars:
        shop_name: Green Store
```

**Command:**
```bash
ansible-playbook site.yml
ansible web1 -a 'curl -s localhost'
```
**Sample Output** (shortened):
```text
TASK [common : Put a notice on every server] ***********************************
...
TASK [webserver : Validating arguments against arg spec 'main' - Set up the shop web server] ***
...
RUNNING HANDLER [webserver : Reload nginx] *************************************
...
web1 | CHANGED | rc=0 >>
<h1>Green Store</h1>
<p>Served by web1</p>
```

The dependency `common` ran first, the values were checked, and each task shows its role's name. A second run shows `changed=0`.

A wrong value is stopped before any work is done:

**Command:**
```bash
ansible-playbook site.yml -e max_upload_mb=lots --limit web1
```
**Sample Output** (the message):
```text
argument 'max_upload_mb' is of type str and we were unable to convert to int: "'lots'" cannot be converted to an int
```

---

## 4. defaults or vars?

| | `defaults/main.yml` | `vars/main.yml` |
|--|---------------------|-----------------|
| Meant for | Values users change | The role's own fixed values |
| Strength | **Weakest** of all | Stronger than play `vars` |

**Input file** (`project/priority.yml`):
```yaml
---
- name: Who wins, the play or the role?
  hosts: web1
  become: true
  vars:
    shop_name: Name from the play
    web_root: /tmp

  roles:
    - webserver
```

**Command:**
```bash
ansible-playbook priority.yml
```
**Sample Output** (the last message):
```text
    "msg": "Name from the play in /var/www/html"
```

The play changed `shop_name`, which is a **default**. It could not change `web_root`, which is a role **var**. A value given directly to the role, as in `site.yml`, beats the play's `vars`.

---

## 5. When a role runs

**Input file** (`project/order.yml`):
```yaml
---
- name: The order inside a play
  hosts: web1
  gather_facts: false

  post_tasks:
    - ansible.builtin.debug: { msg: "4 post_tasks" }
  tasks:
    - ansible.builtin.debug: { msg: "3 tasks" }
  roles:
    - hello
  pre_tasks:
    - ansible.builtin.debug: { msg: "1 pre_tasks" }
```

**Input file** (`project/roles/hello/tasks/main.yml`):
```yaml
- name: Say hello
  ansible.builtin.debug:
    msg: "2 roles"
```

**Command:**
```bash
ansible-playbook order.yml
```
**Sample Output** (the messages, in the order they ran):
```text
    "msg": "1 pre_tasks"
    "msg": "2 roles"
    "msg": "3 tasks"
    "msg": "4 post_tasks"
```

The order of the run is fixed, however you write the sections. To run a role **in the middle** of tasks, use `include_role`, or `import_role`:

**Input file** (`project/use-role.yml`):
```yaml
---
- name: Use a role in the middle of the tasks
  hosts: web1
  gather_facts: false

  tasks:
    - name: Run the hello role here
      ansible.builtin.include_role:
        name: hello
```

**Command:**
```bash
ansible-playbook use-role.yml
```
**Sample Output**:
```text
TASK [hello : Say hello] *******************************************************
ok: [web1] => {
    "msg": "2 roles"
}
```

---

## 6. Common mistakes

| Mistake | Fix |
|---------|-----|
| A setting users change, placed in `vars/` | Move it to `defaults/` |
| `src: templates/index.html.j2` inside a role | Just `src: index.html.j2` |
| Generic names such as `port` | Start with the role name: `webserver_port` |
| One giant role | One role, one job |

---

## 7. Try it yourself

1. Which folder holds the values users are expected to change?
2. In which order do `tasks`, `roles` and `pre_tasks` run?
3. Which file makes another role run first?

<details>
<summary>Answers</summary>

1. `defaults/`
2. `pre_tasks`, then `roles`, then `tasks`.
3. `meta/main.yml`

</details>

---

## 8. Quick recap

- A **role** is a folder with a fixed layout.
- `defaults` are easy to override, `vars` are not.
- `meta` adds dependencies and checks the input.
- Use it with `roles:`, `include_role` or `import_role`.

**Next page:** [23 Galaxy and collections](23-galaxy-and-collections.md)
