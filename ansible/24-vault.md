# Ansible Vault

> **Before this page:** page [23](23-galaxy-and-collections.md).
>
> **By the end of this page** you can keep passwords and tokens in Git safely, and use them in playbooks.

A password typed into a playbook is soon in Git, on every laptop and in the history for ever. **Vault** encrypts it. The file can be shared, but only someone with the vault password can read it.

---

## 1. Encrypt a file

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    S["secrets.yml<br/>readable"] -- "encrypt" --> E["secrets.yml<br/>scrambled"]
    E --> G["safe to commit"]
    E -- "vault password" --> P["playbook<br/>can read it"]
    classDef a fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    class S a
    class E,G b
    class P c
```

**Input file** (`project/vars/secrets.yml`), before encryption:
```yaml
vault_db_password: Sup3r-Secret-Pass
```

Create a vault password file **outside** the project, so that it can never be committed with it.

**Command:**
```bash
echo 'lab-vault-password' > ~/.vault_pass
ansible-vault encrypt vars/secrets.yml --vault-password-file ~/.vault_pass
head -3 vars/secrets.yml
```
**Sample Output:**
```text
$ANSIBLE_VAULT;1.1;AES256
38393031336435623131393430326332633062393534383538346161613033396261386666343962
3834656230656264303038393166393135663661343435330a303733623864353036633530316439
```

Your letters will differ. In real life, use a long random password and keep it in a password manager.

> An **executable** password file is treated as a script and run. Files in folders shared from Windows often look executable, which is one more reason to keep it in your home folder.

---

## 2. The commands

| Command | Does |
|---------|------|
| `ansible-vault view FILE` | Show the contents |
| `ansible-vault edit FILE` | Change it safely in an editor |
| `ansible-vault encrypt FILE` | Encrypt a plain file |
| `ansible-vault decrypt FILE` | Make it plain again |
| `ansible-vault rekey FILE` | Change the vault password |
| `ansible-vault create FILE` | Make a new encrypted file |

**Command:**
```bash
ansible-vault view vars/secrets.yml --vault-password-file ~/.vault_pass
```
**Sample Output:**
```text
vault_db_password: Sup3r-Secret-Pass
```

`edit` and `create` open the editor **nano** in this lab. Save with `Ctrl+O` then Enter, and leave with `Ctrl+X`. The file is never left readable on disk.

---

## 3. Use it in a playbook

**Input file** (`project/vault.yml`):
```yaml
---
- name: Use a secret
  hosts: db
  gather_facts: false

  vars_files:
    - vars/secrets.yml
  vars:
    db_password: "{{ vault_db_password }}"

  tasks:
    - name: Prove we have the secret, without showing it
      ansible.builtin.debug:
        msg: "Password length is {{ db_password | length }}"

    - name: A task that handles the secret
      ansible.builtin.command: echo {{ db_password }}
      changed_when: false
      no_log: true
```

**A good habit:** name encrypted values `vault_...`, then give them a plain name in the playbook. Readers can see which variable exists, without opening the secret.

**Command** (without the password, then with it):
```bash
ansible-playbook vault.yml
ansible-playbook vault.yml --vault-password-file ~/.vault_pass
```
**Sample Output** (shortened):
```text
[ERROR]: Invalid vars_files file '/work/vars/secrets.yml': Attempting to decrypt but no vault secrets found.
...
    "msg": "Password length is 17"
```

| Way to give the password | How |
|--------------------------|-----|
| Type it | `--ask-vault-pass` |
| A file | `--vault-password-file ~/.vault_pass` |
| A variable, handy in CI | `ANSIBLE_VAULT_PASSWORD_FILE=~/.vault_pass` |

---

## 4. Hide it in the output too

Encrypting the file is not enough if the playbook prints the secret. `no_log: true` hides a task's details.

**Command:**
```bash
ansible-playbook vault.yml --vault-password-file ~/.vault_pass -v
```
**Sample Output** (the second task):
```text
ok: [db1] => {"censored": "the output has been hidden due to the fact that 'no_log: true' was specified for this result", "changed": false}
```

---

## 5. One secret, not a whole file

**Command:**
```bash
ansible-vault encrypt_string 'token-abc-123' --name api_token --vault-password-file ~/.vault_pass
```
**Sample Output** (shortened):
```text
api_token: !vault |
...
```

Paste the whole result into a variables file. The rest of the file stays readable.

---

## 6. Separate passwords for test and live

A **vault id** is a label.

**Command** (decrypt first, then encrypt with a label):
```bash
ansible-vault decrypt vars/secrets.yml --vault-password-file ~/.vault_pass
ansible-vault encrypt vars/secrets.yml --vault-id prod@~/.vault_pass
head -1 vars/secrets.yml
ansible-playbook vault.yml --vault-id prod@~/.vault_pass
```
**Sample Output** (the header):
```text
$ANSIBLE_VAULT;1.2;AES256;prod
```

---

## 7. Common mistakes

| Mistake | Fix |
|---------|-----|
| Committing the password file | Keep it outside the project |
| Running `decrypt`, then committing | Use `edit` instead |
| Encrypting **after** the secret was already committed | It is in the history. **Change the secret** |
| Forgetting `no_log` | Add it to tasks that handle secrets |
| Losing the vault password | It cannot be recovered |

---

## 8. Try it yourself

1. Which command changes the vault password?
2. Which setting hides a task's output?
3. You committed a password last week and encrypted it today. Is it safe?

<details>
<summary>Answers</summary>

1. `ansible-vault rekey`
2. `no_log: true`
3. No. It is still in the Git history, so change the password itself.

</details>

---

## 9. Quick recap

- **Vault** encrypts files or single values.
- Give the password with a prompt, a file or a variable.
- Use `no_log` so that secrets stay out of the output.
- Never commit the vault password.

**Next page:** [25 SSH and privilege escalation](25-ssh-and-become.md)
