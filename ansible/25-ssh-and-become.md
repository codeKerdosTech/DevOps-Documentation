# SSH and Privilege Escalation

> **Before this page:** page [24](24-vault.md).
>
> **By the end of this page** you can set up a proper login for Ansible on a server, and control who it becomes there.

The lab let you in from the first minute, because it was prepared for you. A real new server does not know your key. This page does by hand what the lab did behind your back.

---

## 1. Keys

**Read the diagram from left to right.** The private key never leaves your machine.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 40, "padding": 6}}}%%
flowchart LR
    C["control<br/>private key"] -- "SSH login" --> S["server<br/>public key"]
    S --> D["logged in as<br/>automation"]
    D -- "become" --> R["root"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class C a
    class S,D,R b
```

**Command:**
```bash
ssh-keygen -t ed25519 -f ~/.ssh/automation -N '' -C automation@control
```

This makes `~/.ssh/automation` (**secret**) and `~/.ssh/automation.pub` (safe to share). `-N ''` means no passphrase, which suits a lab. Protect a real key with a passphrase, and use `ssh-agent`.

---

## 2. Create an account for Ansible

You connect with the access you already have, and add the new one.

**Input file** (`project/bootstrap.yml`):
```yaml
---
- name: Create an account for automation
  hosts: web
  become: true

  tasks:
    - name: The automation user exists
      ansible.builtin.user:
        name: automation
        shell: /bin/bash

    - name: Its public key is allowed to log in
      ansible.posix.authorized_key:
        user: automation
        key: "{{ lookup('ansible.builtin.file', '/root/.ssh/automation.pub') }}"

    - name: It may use sudo
      ansible.builtin.copy:
        content: "automation ALL=(ALL) NOPASSWD:ALL\n"
        dest: /etc/sudoers.d/automation
        mode: "0440"
        validate: /usr/sbin/visudo -cf %s
```

**Command** (then log in with the new key):
```bash
ansible-playbook bootstrap.yml
ansible web -a whoami -e ansible_user=automation -e ansible_ssh_private_key_file=~/.ssh/automation
ansible web -a whoami -e ansible_user=automation -e ansible_ssh_private_key_file=~/.ssh/automation --become
```
**Sample Output** (of the two `whoami` commands):
```text
web1 | CHANGED | rc=0 >>
automation
web2 | CHANGED | rc=0 >>
automation
web1 | CHANGED | rc=0 >>
root
web2 | CHANGED | rc=0 >>
root
```

On a brand new server with only password login, run the first playbook with `--ask-pass` or `-k` (and `-K` if `sudo` asks). Recent Ansible versions, including the lab's, need no extra program for this. Older ones need `sshpass` on the control machine.

In a real project, put the settings in the inventory for the servers that have the account, so that you do not type them. **Do not add this to the lab's inventory**, because the later pages log in as `deploy`:

```ini
[web:vars]
ansible_user=automation
ansible_ssh_private_key_file=~/.ssh/automation
```

---

## 3. A connection that fooled us

**Command:**
```bash
ansible web1 -m ping
ansible web1 -a whoami -e ansible_ssh_private_key_file=~/.ssh/automation
```
**Sample Output** (of the second command):
```text
web1 | CHANGED | rc=0 >>
deploy
```

`deploy` does not have the new key, yet it worked. Ansible keeps each SSH connection **open for a minute** to save time, and reused it without logging in again. Close the saved connections and test honestly:

**Command:**
```bash
rm -rf ~/.ansible/cp
ansible web1 -a whoami -e ansible_user=deploy -e ansible_ssh_private_key_file=~/.ssh/automation
```
**Sample Output** (shortened):
```text
web1 | UNREACHABLE! => {
    "changed": false,
    "msg": "Task failed: Failed to connect to the host via ssh: deploy@web1: Permission denied (publickey,password).",
```

---

## 4. Host keys: is this really the server?

Each server has its own key, and SSH remembers it in `~/.ssh/known_hosts`. The lab switches the check off. **Leave it on for real servers.**

**Command:**
```bash
rm -rf ~/.ansible/cp ~/.ssh/known_hosts
ANSIBLE_HOST_KEY_CHECKING=True ansible web1 -m ping
ssh-keyscan -t ed25519 web1 >> ~/.ssh/known_hosts
ssh-keygen -lf ~/.ssh/known_hosts
ANSIBLE_HOST_KEY_CHECKING=True ansible web1 -m ping
```
**Sample Output** (shortened: refused, then the fingerprint, then success):
```text
    "msg": "Task failed: Failed to connect to the host via ssh: Host key verification failed.",
...
256 SHA256:au36fP6AVvlGV8qN1lH3QmlRwNOmei/AB8qz3I9Ijug web1 (ED25519)
...
    "ping": "pong"
```

When you type this yourself, SSH may instead ask whether you trust the new key. **Compare the fingerprint** with one you got from a trusted source, such as the server's console. `ssh-keyscan` alone trusts whatever answers.

If a saved key no longer matches, SSH shouts `REMOTE HOST IDENTIFICATION HAS CHANGED!` Find out why before removing the old key with `ssh-keygen -R web1`.

---

## 5. become: who you turn into

| Setting | Meaning |
|---------|---------|
| `become: true` | Switch user, to `root` by default |
| `become_user: name` | Switch to this user instead |
| `become_method: sudo` | The tool used. `sudo` is the default |
| `--ask-become-pass` or `-K` | Ask for the `sudo` password |

### When sudo wants a password

**Input file** (`project/cautious.yml`):
```yaml
---
- name: A user who must type a sudo password
  hosts: web1
  become: true

  tasks:
    - name: The user exists, with a password
      ansible.builtin.user:
        name: cautious
        shell: /bin/bash
        password: "{{ 'Lab-Pass-1' | password_hash('sha512', 'labsalt12345') }}"

    - name: Allow the same key
      ansible.posix.authorized_key:
        user: cautious
        key: "{{ lookup('ansible.builtin.file', '/root/.ssh/automation.pub') }}"

    - name: sudo asks for the password
      ansible.builtin.copy:
        content: "cautious ALL=(ALL) ALL\n"
        dest: /etc/sudoers.d/cautious
        mode: "0440"
        validate: /usr/sbin/visudo -cf %s
```

The fixed salt in `password_hash` keeps the task idempotent. Use your own random salt, and keep real passwords in Vault.

**Command** (without a password, then asking for it):
```bash
ansible-playbook cautious.yml
ansible web1 -a whoami -e ansible_user=cautious -e ansible_ssh_private_key_file=~/.ssh/automation --become
ansible web1 -a whoami -e ansible_user=cautious -e ansible_ssh_private_key_file=~/.ssh/automation --become -K
```
Type `Lab-Pass-1` when asked.

**Sample Output** (shortened):
```text
[ERROR]: Task failed: Missing sudo password
...
web1 | CHANGED | rc=0 >>
root
```

### Becoming an ordinary user

**Input file** (`project/become-user.yml`):
```yaml
---
- name: Work as another ordinary user
  hosts: web1
  gather_facts: false

  tasks:
    - name: Who am I now?
      ansible.builtin.command: whoami
      become: true
      become_user: automation
      changed_when: false
      register: me

    - name: Show it
      ansible.builtin.debug:
        var: me.stdout
```

**Command:**
```bash
ansible-playbook become-user.yml
```
**Sample Output** (shortened):
```text
[ERROR]: Task failed: Failed to set permissions on the temporary files Ansible needs to create when becoming an unprivileged user (rc: 1, err: chmod: invalid mode: ‘A+user:automation:rx:allow’
```

Ansible logs in as `deploy` and must hand its temporary files to `automation`, neither of them root. Two fixes, both tested:

| Fix | How |
|-----|-----|
| Install the `acl` package on the server | `ansible web -m apt -a 'name=acl state=present update_cache=true' --become` |
| Turn on **pipelining**, which avoids most temporary files | `pipelining = True` under `[ssh_connection]` in `ansible.cfg` |

---

## 6. A server behind another server

Databases are often reachable only through a **jump host**.

**Input file** (`project/inv/jump.ini`):
```ini
db1

[all:vars]
ansible_user=deploy
ansible_ssh_common_args='-o ProxyJump=deploy@web1'
```

**Command:**
```bash
ssh-keyscan -t ed25519 web1 >> ~/.ssh/known_hosts
ansible db1 -i inv/jump.ini -m ping
```
**Sample Output:**
```text
db1 | SUCCESS => {
    "ansible_facts": {
        "discovered_interpreter_python": "/usr/bin/python3.11"
    },
    "changed": false,
    "ping": "pong"
}
```

The hop through `web1` checks `web1`'s host key **even though the lab turns checking off**, so record it first. In the lab `db1` is also directly reachable. On a real network it often is not.

---

## 7. Common mistakes

| Mistake | Fix |
|---------|-----|
| Copying the private key to servers | Only the `.pub` file goes there |
| Turning host key checking off in production | Keep it on |
| Testing a new login while an old connection is open | `rm -rf ~/.ansible/cp` first |
| Giving full passwordless `sudo` to everyone | Only to the accounts that need it |

---

## 8. Try it yourself

1. Which file do you put on a server, the private or the public key?
2. Which option asks for the `sudo` password?
3. A new key "works" even before you installed it. What might be happening?

<details>
<summary>Answers</summary>

1. The public key.
2. `-K`, or `--ask-become-pass`.
3. An SSH connection that was opened earlier is being reused.

</details>

---

## 9. Quick recap

- Ansible logs in with an **SSH key**, then **becomes** another user if asked.
- Keep **host key checking** on outside the lab.
- `-K` supplies a `sudo` password.
- Jump hosts are set with `ansible_ssh_common_args` in the inventory.

**Next page:** [26 Delegation and run_once](26-delegation-and-run-once.md)
