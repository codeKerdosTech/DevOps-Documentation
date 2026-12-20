# Modules and ansible-doc

> **Before this page:** page [07](07-first-playbook.md). You have run a playbook.
>
> **By the end of this page** you can find the right module for any job and read how to use it, without searching the internet.

Nobody remembers thousands of modules. Experienced people remember about twenty and **look up the rest**. This page teaches you to look things up, which is the skill that makes you independent.

---

## 1. The full name of a module

```text
ansible.builtin.apt
^^^^^^^ ^^^^^^^ ^^^
 who     pack   module
```

A pack of modules is called a **collection**. `ansible.builtin` is the collection that always comes with Ansible. Others have names like `community.general`.

You may see the short name `apt` in other people's files. It works, but the full name says exactly which module you mean, so use it in playbooks.

The package you installed in the lab brings **over 9,000 modules**. About 70 of them are in `ansible.builtin`.

---

## 2. The modules you will use most

| Job | Module |
|-----|--------|
| Install software on Debian or Ubuntu | `apt` |
| Install software on Red Hat family | `dnf` |
| Start and stop services | `service`, `systemd_service` |
| Copy a file to servers | `copy` |
| Make a file from a template | `template` |
| Folders, permissions, links | `file` |
| Change one line in a file | `lineinfile` |
| Users and groups | `user`, `group` |
| Download from a web address | `get_url` |
| Get code with Git | `git` |
| Check whether a file exists | `stat` |
| Print a message | `debug` |
| Run a command | `command`, `shell` |

All of these are in `ansible.builtin`.

---

## 3. Find a module

**Command:**
```bash
ansible-doc -l ansible.builtin | grep -i file
```
**Sample Output:**
```text
ansible.builtin.assemble               Assemble configuration files from fr...
ansible.builtin.blockinfile            Insert/update/remove a text block su...
ansible.builtin.copy                   Copy files to remote locations      
ansible.builtin.fetch                  Fetch files from remote nodes       
ansible.builtin.file                   Manage files and file properties    
ansible.builtin.find                   Return a list of files based on spec...
ansible.builtin.get_url                Downloads files from HTTP, HTTPS, or...
ansible.builtin.git                    Deploy software (or files) from git ...
ansible.builtin.include_vars           Load variables from files, dynamical...
ansible.builtin.lineinfile             Manage lines in text files          
ansible.builtin.slurp                  Slurps a file from remote nodes     
ansible.builtin.stat                   Retrieve file or file system status 
ansible.builtin.tempfile               Creates temporary files and director...
ansible.builtin.template               Template a file out to a target host
```

`-l` means **list**. Without `ansible.builtin` it lists every module you have. You may see a harmless warning about a collection called `_protomatter`.

---

## 4. Read its manual

**Read the diagram from left to right.** This is the habit to build.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    A["I need to<br/>do a job"] --> B["ansible-doc -l<br/>find it"]
    B --> C["ansible-doc NAME<br/>jump to EXAMPLES"]
    C --> D["Copy, adapt<br/>and test"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C a
    class D b
```

**Command:**
```bash
ansible-doc ansible.builtin.lineinfile
```

A long page opens. Move with the arrow keys, type `/EXAMPLES` and press Enter to jump to the examples, and press `q` to leave.

**Sample Output** (part of the `EXAMPLES` section):
```text
- name: Ensure SELinux is set to enforcing mode
  ansible.builtin.lineinfile:
    path: /etc/selinux/config
    regexp: '^SELINUX='
    line: SELINUX=enforcing
```

**Start with the examples.** They are ready to copy and change.

For a short list of the arguments only, use `-s`:

**Command:**
```bash
ansible-doc -s ansible.builtin.service
```
**Sample Output** (shortened):
```text
- name: Manage services
  service:
      arguments:             # Additional arguments provided on the command line.
      ...
      name:                  # (required) Name of the service.
      ...
```

---

## 5. Three argument words worth knowing

| Argument | Meaning |
|----------|---------|
| `state: present` | It must exist |
| `state: absent` | It must not exist |
| `state: latest` | It must exist in the newest version. For packages |

In `ansible-doc`, a **required** argument is marked `(required)` in the short form and with `=` in the long form.

---

## 6. When there is no built-in module

| Situation | What to do |
|-----------|------------|
| The job needs a database, a cloud or a network device | Look for a collection, such as `community.postgresql` or `amazon.aws` |
| You only have the small `ansible-core` package | Install the collection, as page 23 shows |
| Truly nothing exists | Use `command` or `shell`, carefully. See page [09](09-idempotency.md) |

Online, every module has a page at [docs.ansible.com](https://docs.ansible.com). `ansible-doc` on your machine always matches **your** version.

---

## 7. Common mistakes

| Mistake | Fix |
|---------|-----|
| Using `shell` for something a module does | Search with `ansible-doc -l` first |
| Copying an argument from an old blog post | Check it in `ansible-doc` |
| Guessing an argument name | Ansible rejects unknown arguments. Look it up |

---

## 8. Try it yourself

1. Which module downloads a file from a web address?
2. Use `ansible-doc` to find how to **remove** a user.
3. Write a task that makes sure the folder `/opt/shop/logs` exists.

<details>
<summary>Answers</summary>

1. `ansible.builtin.get_url`
2. In `ansible-doc ansible.builtin.user`, set `state: absent`.
3. Put it under `tasks:` in a play with `become: true`:

```yaml
- name: The logs folder exists
  ansible.builtin.file:
    path: /opt/shop/logs
    state: directory
    mode: "0755"
```

</details>

---

## 9. Quick recap

- A module's full name is `namespace.collection.module`.
- `ansible-doc -l` finds modules, `ansible-doc NAME` explains them, `-s` gives the short form.
- Read the **EXAMPLES** first.
- `state` usually says whether something must exist.

**Next page:** [09 Idempotency](09-idempotency.md)
