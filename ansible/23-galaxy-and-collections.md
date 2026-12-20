# Galaxy and Collections

> **Before this page:** page [22](22-roles.md). The control machine needs internet access.
>
> **By the end of this page** you can use other people's roles and modules safely, pin their versions and build a collection of your own.

Someone has already written a role for almost everything. **Ansible Galaxy** at [galaxy.ansible.com](https://galaxy.ansible.com) is where people share them. Using them saves days, if you know exactly what you are installing.

---

## 1. Role or collection?

| | Holds | Name looks like |
|--|-------|-----------------|
| **Role** | One job | `geerlingguy.ntp` |
| **Collection** | A package of modules, plugins and roles | `ansible.posix` |

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    G["Galaxy<br/>or a file"] --> R["requirements.yml<br/>names and versions"]
    R --> C["ansible-galaxy<br/>install"]
    C --> P["your project<br/>folders"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class G,R,C a
    class P b
```

---

## 2. Look first

**Command:**
```bash
ansible-galaxy collection list ansible.posix
ansible-galaxy role info geerlingguy.ntp
```
**Sample Output** (shortened):
```text
# /usr/local/lib/python3.12/site-packages/ansible_collections
Collection    Version
------------- -------
ansible.posix 2.2.2 
...
Role: geerlingguy.ntp
	description: NTP installation and configuration for Linux.
...
	download_count: 7979910
...
	github_repo: ansible-role-ntp
```

> **A role runs on your servers, usually as root.** Before using one, read its tasks, see who maintains it and when it last changed. Downloads alone do not prove safety.

---

## 3. requirements.yml

Write down **what** and **which version**, so that everyone gets the same.

**Input file** (`project/requirements.yml`):
```yaml
collections:
  - name: ansible.posix
    version: "2.0.0"

roles:
  - name: geerlingguy.ntp
    version: "4.0.1"
```

**Command:**
```bash
ansible-galaxy collection install -r requirements.yml -p ./collections
ansible-galaxy role install -r requirements.yml -p ./roles
ansible-galaxy collection list -p ./collections ansible.posix
```
**Sample Output** (shortened):
```text
ansible.posix:2.0.0 was installed successfully
...
- geerlingguy.ntp (4.0.1) was installed successfully
# /usr/local/lib/python3.12/site-packages/ansible_collections
Collection    Version
------------- -------
ansible.posix 2.2.2 
# /work/collections/ansible_collections
Collection    Version
------------- -------
ansible.posix 2.0.0 
```

There are now two versions. Playbooks in this folder use the one in **`collections/` next to them**. The install command warns that other places will not find it, which is what you want here.

Commit `requirements.yml` to Git, not the downloaded folders.

---

## 4. Your own collection

**Command:**
```bash
ansible-galaxy collection init shop.tools --init-path build
```

It creates this layout:

```text
build/shop/tools/
├── galaxy.yml     name, version, author
├── meta/
├── plugins/       your own modules and filters
├── roles/         your roles
├── docs/
└── README.md
```

Add a role to it.

**Input file** (`project/build/shop/tools/roles/hello/tasks/main.yml`):
```yaml
- ansible.builtin.debug:
    msg: "Hello from the collection"
```

**Command:**
```bash
ansible-galaxy collection build build/shop/tools --output-path dist
ansible-galaxy collection install dist/shop-tools-1.0.0.tar.gz -p ./collections
```
**Sample Output** (shortened):
```text
Created collection for shop.tools at /work/dist/shop-tools-1.0.0.tar.gz
...
shop.tools:1.0.0 was installed successfully
```

**Input file** (`project/hello-collection.yml`):
```yaml
---
- name: Use a role from our own collection
  hosts: web1
  gather_facts: false

  roles:
    - shop.tools.hello
```

**Command:**
```bash
ansible-playbook hello-collection.yml
```
**Sample Output** (the task):
```text
TASK [shop.tools.hello : ansible.builtin.debug] ********************************
ok: [web1] => {
    "msg": "Hello from the collection"
}
```

The `.tar.gz` file is what you share. A team can keep it on an internal server, without publishing it to the world.

---

## 5. Common mistakes

| Mistake | Fix |
|---------|-----|
| No version in `requirements.yml` | Pin it, or the next install may differ |
| Installing to your home folder, then wondering why CI fails | Install into the project |
| Running a role you never read | Read the tasks first |

---

## 6. Try it yourself

1. Which file records the roles and versions a project needs?
2. What are the two parts of the name `ansible.posix`?
3. Why should you read a role before using it?

<details>
<summary>Answers</summary>

1. `requirements.yml`
2. The namespace `ansible` and the collection `posix`.
3. It runs on your servers, often as root.

</details>

---

## 7. Quick recap

- A **role** does one job. A **collection** packages many things.
- `requirements.yml` pins versions, and `ansible-galaxy` installs them.
- You can build your own collection and share the file.

**Next page:** [24 Ansible Vault](24-vault.md)
