# Dynamic Inventory

> **Before this page:** page [20](20-inventory-and-precedence.md). A little Python helps, but is not required.
>
> **By the end of this page** Ansible can ask which servers exist, instead of reading a list that you keep up to date by hand.

In the cloud, servers appear and disappear every hour. A hand-written inventory is wrong by lunchtime. A **dynamic inventory** asks the source, every time.

---

## 1. The idea

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    C["Cloud or database<br/>knows the servers"] --> P["Plugin or script<br/>asks it"]
    P --> I["Inventory<br/>groups and hosts"]
    I --> R["Playbook"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class C a
    class P,I,R b
```

---

## 2. Write a tiny one

Our "cloud" is a file.

**Input file** (`project/servers.json`):
```json
[
  { "name": "web1", "role": "web", "env": "production" },
  { "name": "web2", "role": "web", "env": "staging" },
  { "name": "db1",  "role": "db",  "env": "production" }
]
```

An inventory script is a program that prints JSON when called with `--list`.

**Input file** (`project/cloud_inventory.py`):
```python
#!/usr/bin/env python3
"""A tiny dynamic inventory.

A real one would ask a cloud for its servers. This one reads servers.json.
"""
import json
import pathlib
import sys


def build():
    servers = json.loads(pathlib.Path(__file__).with_name("servers.json").read_text())
    inventory = {"_meta": {"hostvars": {}}}
    for server in servers:
        for group in (server["role"], server["env"]):
            inventory.setdefault(group, {"hosts": []})["hosts"].append(server["name"])
        inventory["_meta"]["hostvars"][server["name"]] = {"ansible_user": "deploy"}
    return inventory


if len(sys.argv) > 1 and sys.argv[1] == "--host":
    print("{}")          # all host variables are already in _meta
else:
    print(json.dumps(build(), indent=2))
```

It must be **executable**: `chmod +x cloud_inventory.py`. Save it with Linux line endings, or the first line will not work.

**Command:**
```bash
ansible-inventory -i cloud_inventory.py --graph
ansible production -i cloud_inventory.py -m ping
```
**Sample Output** (of the first command):
```text
@all:
  |--@ungrouped:
  |--@web:
  |  |--web1
  |  |--web2
  |--@production:
  |  |--web1
  |  |--db1
  |--@staging:
  |  |--web2
  |--@db:
  |  |--db1
```

Now move `web2` to production in `servers.json` and ask again.

**Sample Output:**
```text
@all:
  |--@ungrouped:
  |--@web:
  |  |--web1
  |  |--web2
  |--@production:
  |  |--web1
  |  |--web2
  |  |--db1
  |--@db:
  |  |--db1
```

**Nobody edited an inventory.** The groups followed the data.

---

## 3. Plugins: the usual way

For real clouds you do not write a script. A **plugin** reads a short YAML file. The `constructed` plugin is useful everywhere: it builds groups from variables you already have.

**Input file** (`project/inv_built/01-hosts`):
```ini
web1 server_env=production server_role=web
web2 server_env=staging    server_role=web
db1  server_env=production server_role=db
```

**Input file** (`project/inv_built/02-groups.yml`):
```yaml
plugin: ansible.builtin.constructed
strict: true

keyed_groups:
  - key: server_env
    prefix: env

groups:
  frontend: server_role == 'web'
```

**Command:**
```bash
ansible-inventory -i inv_built --graph
```
**Sample Output:**
```text
@all:
  |--@ungrouped:
  |--@frontend:
  |  |--web1
  |  |--web2
  |--@env_production:
  |  |--web1
  |  |--db1
  |--@env_staging:
  |  |--web2
```

A **folder** used with `-i` combines its files, in name order. Leave the hosts file without an extension, because files ending in `.ini` are skipped inside an inventory folder.

---

## 4. A cloud example

This is what an AWS inventory file looks like. **It was not run in this lab**, which has no cloud account. The file name must end in `aws_ec2.yml`, and it needs the `boto3` Python package and AWS credentials.

```yaml
plugin: amazon.aws.aws_ec2
regions:
  - ap-south-1
filters:
  instance-state-name: running
keyed_groups:
  - key: tags.Role
    prefix: role
```

Read its manual with `ansible-doc -t inventory amazon.aws.aws_ec2`. List every inventory plugin with `ansible-doc -t inventory -l`.

---

## 5. Common mistakes

| Mistake | Fix |
|---------|-----|
| Script not executable | `chmod +x` |
| Cloud keys written in the YAML file | Use environment variables or a cloud role |
| Asking the cloud on every command, slowly | Switch on the plugin's `cache` setting |
| Running on all hosts of a live account | Check with `--graph` first and use `--limit` |

---

## 6. Try it yourself

1. Which option must an inventory script answer?
2. Which plugin makes groups from existing variables?
3. Why is a fixed list a poor choice in the cloud?

<details>
<summary>Answers</summary>

1. `--list`
2. `constructed`
3. Servers change often, so the list is soon wrong.

</details>

---

## 7. Quick recap

- A **dynamic inventory** asks for the servers at run time.
- Use a **plugin** when one exists, a script when not.
- Always check the result with `ansible-inventory --graph`.

**Next page:** [29 Write your own module, filter and test](29-own-module-and-plugins.md)
