# Run on a Real Server

> **Optional.** **Before this page:** page [31](31-full-project.md). You need a virtual machine you can afford to break, running Ubuntu or Debian.
>
> **By the end of this page** you have used the three things containers cannot show: services that start at boot, a firewall and a restart.

> **This page was not run on a real virtual machine.** The playbook passed `--syntax-check` and `ansible-lint`, nothing more. Command output on a real server is not shown, because it was not collected.

Use a new virtual machine, on your computer or with a cloud provider. Make sure you can reach its **console** without SSH, in case a mistake locks you out.

---

## 1. Connect

Replace the address and user with your own.

```bash
ssh-keygen -t ed25519
ssh-copy-id ubuntu@192.0.2.10
ssh ubuntu@192.0.2.10
```

**Input file** (`project/vm/hosts.ini`):
```ini
[vm]
shop-vm ansible_host=192.0.2.10 ansible_user=ubuntu
```

```bash
cd /work/vm
ansible -i hosts.ini vm -m ping
```

The address `192.0.2.10` is reserved for examples, so it reaches nothing until you replace it.

---

## 2. The playbook

The order in the firewall tasks is the important part.

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    A["Allow SSH"] --> B["Allow web"]
    B --> C["Switch the<br/>firewall on"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class A,B a
    class C b
```

**Input file** (`project/vm/vm.yml`):
```yaml
---
- name: Finish a real server
  hosts: vm
  become: true

  tasks:
    - name: Install nginx and the firewall
      ansible.builtin.apt:
        name:
          - nginx
          - ufw
        state: present
        update_cache: true

    - name: Start nginx now and at every boot
      ansible.builtin.systemd_service:
        name: nginx
        state: started
        enabled: true

    - name: Allow SSH first, or you lock yourself out
      community.general.ufw:
        rule: allow
        port: "22"
        proto: tcp

    - name: Allow web visitors
      community.general.ufw:
        rule: allow
        port: "80"
        proto: tcp

    - name: Switch the firewall on and refuse the rest
      community.general.ufw:
        state: enabled
        policy: deny
        direction: incoming

    - name: Is a restart needed?
      ansible.builtin.stat:
        path: /var/run/reboot-required
      register: reboot_flag

    - name: Restart and wait for the server to return
      ansible.builtin.reboot:
        reboot_timeout: 600
      when: reboot_flag.stat.exists
```

If your SSH server listens on a port other than 22, **change that number first**, or you will be locked out.

**Command:**
```bash
ansible-playbook -i hosts.ini vm.yml --syntax-check
ansible-lint vm.yml
```
**Sample Output:**
```text
playbook: vm.yml
Passed: 0 failure(s), 0 warning(s) in 1 files processed of 1 encountered. Last profile that met the validation criteria was 'production'.
```

Then run it. `-K` asks for the `sudo` password, if your user has one.

```bash
ansible-playbook -i hosts.ini vm.yml -K
```

---

## 3. What to check

| Check | Command on the server |
|-------|-----------------------|
| nginx starts at boot | `systemctl is-enabled nginx` |
| Firewall rules | `sudo ufw status` |
| Time since the last start | `uptime` |

Cloud providers usually have their **own** firewall too. Port 80 must be open in both.

`reboot` waits for the server to come back, which is why you do not use `command: reboot`.

---

## 4. Clean up

Delete the virtual machine when you finish, so that it does not cost money.

---

**Next page:** [Cheat sheet](cheat-sheet.md)
