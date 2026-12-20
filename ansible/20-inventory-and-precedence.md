# Inventory Groups and Variable Priority

> **Before this page:** page [19](19-tags-check-debug.md). You know inventories from page [04](04-inventory-and-ad-hoc.md) and variables from page [10](10-variables.md).
>
> **By the end of this page** you can organise many servers into groups, keep testing and live apart, and say which value wins.

Three servers fit in your head. Three hundred do not. Some are web servers, some are databases, some are live, some are for testing, and each needs slightly different values. The inventory is where this order comes from.

---

## 1. Groups inside groups

An inventory can also be written in YAML. A group can contain other groups with `children`.

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    P["production"] --> W["web"]
    P --> D["db"]
    W --> W1["web1"]
    W --> W2["web2"]
    D --> D1["db1"]
    classDef g fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef h fill:#D6EAF8,stroke:#2874A6,color:#000
    class P,W,D g
    class W1,W2,D1 h
```

**Input file** (`project/inv/shop.yml`):
```yaml
all:
  vars:
    ansible_user: deploy
    colour: white
  children:
    web:
      hosts:
        web[1:2]:
      vars:
        colour: blue
    db:
      hosts:
        db1:
    production:
      children:
        web:
        db:
      vars:
        colour: red
```

`web[1:2]` means `web1` and `web2`. The range saves typing when you have `web[1:50]`.

**Command:**
```bash
ansible-inventory -i inv/shop.yml --graph
ansible all -i inv/shop.yml -m debug -a 'var=colour'
```
**Sample Output** (of the second command):
```text
web1 | SUCCESS => {
    "colour": "blue"
}
web2 | SUCCESS => {
    "colour": "blue"
}
db1 | SUCCESS => {
    "colour": "red"
}
```

`colour` is set in three places. **The deeper group wins:** `web` (blue) is inside `production` (red), which is inside `all` (white). `db` sets nothing, so `db1` gets red from `production`.

---

## 2. Two groups at the same level

**Input file** (`project/inv/teams.ini`):
```ini
[blue_team]
web1

[red_team]
web1

[blue_team:vars]
team_colour=blue

[red_team:vars]
team_colour=red
```

**Command:**
```bash
ansible web1 -i inv/teams.ini -m debug -a 'var=team_colour'
```
**Sample Output:**
```text
web1 | SUCCESS => {
    "team_colour": "red"
}
```

Neither group is inside the other, so Ansible takes them in **alphabetical order** and the later one wins. To choose yourself, give a group a higher `ansible_group_priority`.

**Input file** (`project/inv/priority.ini`):
```ini
[blue_team]
web1

[red_team]
web1

[blue_team:vars]
team_colour=blue
ansible_group_priority=10

[red_team:vars]
team_colour=red
```

With this file the same command gives `blue`. It is better still not to set the same variable in two such groups.

---

## 3. Names and addresses

The inventory name need not be the real address.

**Input file** (`project/inv/alias.ini`):
```ini
shop-front ansible_host=web1 ansible_user=deploy
```

**Command:**
```bash
ansible shop-front -i inv/alias.ini -a hostname
```
**Sample Output:**
```text
shop-front | CHANGED | rc=0 >>
web1
```

| Setting | Means |
|---------|-------|
| `ansible_host` | The real name or IP address |
| `ansible_port` | SSH port, if not 22 |
| `ansible_user` | User to log in as |
| `ansible_connection=local` | Do not use SSH, run on this machine |

---

## 4. Testing and live

Give each environment **its own folder**, with its own servers and values. Then a test run cannot reach live servers by accident.

```text
project/inventories/
├── staging/
│   ├── hosts.ini
│   └── group_vars/all.yml
└── production/
    ├── hosts.ini
    └── group_vars/all.yml
```

**Input files:**

`project/inventories/staging/hosts.ini`
```ini
[web]
web1

[all:vars]
ansible_user=deploy
```

`project/inventories/staging/group_vars/all.yml`
```yaml
shop_name: Test Shop
```

`project/inventories/production/hosts.ini`
```ini
[web]
web2

[all:vars]
ansible_user=deploy
```

`project/inventories/production/group_vars/all.yml`
```yaml
shop_name: Green Store
```

**Input file** (`project/env.yml`):
```yaml
---
- name: Which environment is this?
  hosts: web
  gather_facts: false

  tasks:
    - name: Show the shop name
      ansible.builtin.debug:
        msg: "{{ shop_name }} on {{ inventory_hostname }}"
```

**Command:**
```bash
ansible-playbook -i inventories/staging/hosts.ini env.yml
ansible-playbook -i inventories/production/hosts.ini env.yml
```
**Sample Output** (the message of each run):
```text
    "msg": "Test Shop on web1"
    "msg": "Green Store on web2"
```

One playbook, and `-i` decides where it goes.

---

## 5. The full order of variables

From **weakest** to **strongest**. You do not need to learn it by heart. Come back when a value surprises you.

| Order | Where the value is set |
|-------|------------------------|
| 1 | Role defaults (page [22](22-roles.md)) |
| 2 | Group variables written in the inventory file |
| 3 | `group_vars/all`, then `group_vars/` of parent and child groups |
| 4 | Host variables in the inventory file, then `host_vars/` |
| 5 | Facts |
| 6 | Play `vars`, `vars_prompt`, `vars_files` |
| 7 | Role `vars` |
| 8 | Block `vars`, then task `vars` |
| 9 | `include_vars`, `set_fact`, `register` |
| 10 | Values given to a role or an include |
| 11 | `-e` on the command line |

---

## 6. Common mistakes

| Mistake | Fix |
|---------|-----|
| A group and a server with the same name | Give them different names |
| One inventory holding test and live servers | Separate folders |
| Same variable in many groups | Set it once, at the right level |
| Guessing what a server gets | `ansible-inventory -i FILE --host NAME` |

---

## 7. Try it yourself

1. In `shop.yml`, which value of `colour` would `db1` get if you removed the `production` variables?
2. Which option chooses the inventory?
3. What does `web[1:3]` mean?

<details>
<summary>Answers</summary>

1. `white`, from `all`.
2. `-i`
3. `web1`, `web2` and `web3`.

</details>

---

## 8. Quick recap

- Groups can hold groups. **Child beats parent.**
- Same level: later in the alphabet wins, unless a priority says otherwise.
- Use one inventory folder per environment.
- `-e` is strongest, role defaults are weakest.

**Next page:** [21 include and import](21-include-and-import.md)
