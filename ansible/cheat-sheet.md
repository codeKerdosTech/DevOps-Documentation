# Ansible Cheat Sheet

One page to keep open while you work. The page numbers lead to the full explanation.

---

## Commands

| Command | Does |
|---------|------|
| `ansible all -m ping` | Can Ansible reach every server? [04](04-inventory-and-ad-hoc.md) |
| `ansible web -a 'uptime'` | Run a command |
| `ansible web -b -m apt -a 'name=nginx state=present'` | One module, as root |
| `ansible web1 -m setup` | Show facts [11](11-facts-magic-register.md) |
| `ansible-playbook site.yml` | Run a playbook [07](07-first-playbook.md) |
| `ansible-doc ansible.builtin.copy` | Read a module's manual [08](08-modules-and-ansible-doc.md) |
| `ansible-inventory --graph` | Show groups and servers [20](20-inventory-and-precedence.md) |
| `ansible-config dump --only-changed` | Show active settings [05](05-ansible-cfg.md) |
| `ansible-galaxy init roles/name` | Make an empty role [22](22-roles.md) |
| `ansible-galaxy install -r requirements.yml` | Install what a project needs [23](23-galaxy-and-collections.md) |
| `ansible-vault create`, `edit`, `view`, `encrypt`, `rekey` | Work with secrets [24](24-vault.md) |
| `ansible-lint` | Check the code [30](30-lint-and-molecule.md) |

---

## Playbook options

| Option | Does |
|--------|------|
| `-i hosts.ini` | Choose the inventory |
| `--limit web1` | Only these servers |
| `--tags a`, `--skip-tags b` | Only, or not, these tags |
| `--check --diff` | Preview the changes |
| `--syntax-check` | Check the file |
| `--list-hosts`, `--list-tasks`, `--list-tags` | Show without running |
| `--start-at-task "Name"`, `--step` | Continue from a task, or confirm each one |
| `-e name=value` | Set a variable, which beats all others |
| `-K`, `-k` | Ask for the sudo password, or the SSH password |
| `--ask-vault-pass`, `--vault-password-file f` | Unlock secrets |
| `-f 20` | Servers at a time |
| `-v`, `-vvv` | More detail |

---

## A playbook

```yaml
---
- name: Set up web servers
  hosts: web
  become: true
  vars:
    packages: [nginx, curl]

  tasks:
    - name: Install packages
      ansible.builtin.apt:
        name: "{{ packages }}"
        state: present
        update_cache: true

    - name: Make the home page
      ansible.builtin.template:
        src: index.html.j2
        dest: /var/www/html/index.html
        mode: "0644"
      notify: Reload nginx

  handlers:
    - name: Reload nginx
      ansible.builtin.service:
        name: nginx
        state: reloaded
```

---

## Task keywords

| Keyword | Does | Page |
|---------|------|------|
| `when` | Run only if true | [12](12-conditions.md) |
| `loop` | Repeat for each item | [13](13-loops.md) |
| `register` | Keep the result | [11](11-facts-magic-register.md) |
| `notify` | Call a handler if changed | [14](14-handlers.md) |
| `block`, `rescue`, `always` | Handle errors | [18](18-errors-and-blocks.md) |
| `changed_when`, `failed_when` | Decide the result yourself | [18](18-errors-and-blocks.md) |
| `tags` | Label tasks | [19](19-tags-check-debug.md) |
| `become`, `become_user` | Switch user | [25](25-ssh-and-become.md) |
| `delegate_to`, `run_once` | Run elsewhere, or once per batch | [26](26-delegation-and-run-once.md) |
| `serial` | Update in batches | [32](32-rolling-updates.md) |
| `no_log` | Hide secret values | [24](24-vault.md) |

---

## Common modules

| Job | Module |
|-----|--------|
| Packages | `ansible.builtin.apt`, `ansible.builtin.dnf`, `ansible.builtin.package` |
| Services | `ansible.builtin.service`, `ansible.builtin.systemd_service` |
| Files | `ansible.builtin.copy`, `template`, `file`, `lineinfile`, `get_url`, `unarchive` |
| Users | `ansible.builtin.user`, `group`, `ansible.posix.authorized_key` |
| Commands | `ansible.builtin.command`, `shell`, `script` |
| Checks | `ansible.builtin.debug`, `assert`, `stat`, `uri`, `wait_for` |

---

## Who wins, from weakest to strongest

```text
role defaults
inventory and group_vars
host_vars
facts
play vars
role vars and task vars
set_fact and register
-e on the command line
```

This is the short form. The full list is in the official documentation, and page [20](20-inventory-and-precedence.md) explains it.

---

Back to the [contents](README.md).
