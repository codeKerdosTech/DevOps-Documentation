# Beyond the Lab

> **Before this page:** the earlier parts.
>
> **By the end of this page** you know the names you will meet at work, and what each one is for.

This is a **map, not a lesson**. **Nothing on this page was run in the lab.** Read the official documentation before using any of it.

---

## 1. A web interface for teams

With many people, you want logins, permissions, schedules and a history of who ran what.

| Product | What it is |
|---------|------------|
| Red Hat Ansible Automation Platform | The paid, supported product |
| AWX | The free project behind it. Releases have been **paused** during a large rewrite, with the last one in July 2024. Check the [project page](https://github.com/ansible/awx) before choosing it |
| Semaphore UI | A separate, lighter open-source interface |

---

## 2. Execution environments and navigator

"It needs a different Python library on every laptop" is a real problem. An **execution environment** is a container image with `ansible-core`, the collections and the libraries already inside.

| Tool | Does |
|------|------|
| `ansible-builder` | Builds the image |
| `ansible-navigator` | Runs playbooks inside it, with a text interface for the results |

---

## 3. ansible-pull

Normally Ansible **pushes**. With `ansible-pull`, each server **fetches** the playbook from Git and runs it on itself.

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 25, "rankSpacing": 40, "padding": 6}}}%%
flowchart LR
    C["Control"] -- "push" --> S1["Server"]
    S2["Server"] -- "pull" --> G["Git repository"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class C,G b
    class S1,S2 a
```

```bash
ansible-pull -U https://example.com/shop.git local.yml
```

Run it from a timer. It suits very many servers, or servers that appear by themselves. Each one needs Ansible and Git installed.

---

## 4. Windows

Ansible manages Windows too, but the **control machine must not be Windows**. Use Linux or WSL.

| Topic | Windows |
|-------|---------|
| Connection | SSH, officially supported since `ansible-core` 2.18, or WinRM |
| Modules | Names begin with `win_`, from the `ansible.windows` collection |
| Scripting on the server | PowerShell, not Python |

```yaml
- name: Check the connection
  ansible.windows.win_ping:

- name: Make sure the web server role is installed
  ansible.windows.win_feature:
    name: Web-Server
    state: present
```

---

## 5. Network devices

Routers and switches usually cannot run Python. The module runs on the **control machine** and sends commands to the device.

```ini
[switches:vars]
ansible_connection=ansible.netcommon.network_cli
ansible_network_os=cisco.ios.ios
```

Each vendor has a collection, such as `cisco.ios` or `arista.eos`.

---

## 6. Where to go next

| Want | Do |
|------|----|
| A module you have not met | `ansible-doc -l`, then `ansible-doc name` |
| Clouds | Their collections: `amazon.aws`, `azure.azcollection`, `google.cloud` |
| Kubernetes | The `kubernetes.core` collection |
| Events that trigger playbooks | Read about **Event-Driven Ansible** |
| A certificate | Red Hat's Ansible exam |

No course can show every module. You now know how to **find and read** any of them, which matters more.

---

**Next page:** [36 Run on a real server](36-real-server.md)
