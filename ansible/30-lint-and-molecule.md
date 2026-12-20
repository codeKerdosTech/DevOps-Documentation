# Lint and Molecule

> **Before this page:** page [29](29-own-module-and-plugins.md) and roles from page [22](22-roles.md). The control machine needs internet access.
>
> **By the end of this page** tools catch your mistakes before your servers do.

`--syntax-check` only asks whether the YAML makes sense. It says nothing about a missing file mode, or a task that changes something on every run. Two tools do.

---

## 1. Two kinds of checking

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    C["Your code"] --> L["ansible-lint<br/>reads it"]
    L --> M["Molecule<br/>runs it"]
    M --> S["safe to share"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class C,L,M a
    class S b
```

Install both inside the control machine:

**Command:**
```bash
pip install ansible-lint==26.11.1 molecule==26.12.0
```

They disappear if you remove the lab with `docker compose down -v`. Run the command again then. `pip` may print warnings about running as root, which is fine in the lab.

---

## 2. ansible-lint

**Input file** (`project/messy.yml`), which works but is poorly written:
```yaml
- hosts: web
  tasks:
    - apt: name=nginx state=latest
      become: yes

    - name: get the code
      command: git clone https://github.com/ansible/ansible-examples.git /opt/examples

    - name: Copy page
      ansible.builtin.copy:
        src: index.html
        dest: /var/www/html/index.html
```

**Command:**
```bash
ansible-lint messy.yml
```
**Sample Output** (shortened):
```text
name[play]: All plays should be named.
messy.yml:1:3
...
package-latest: Package installs should not use latest.
...
risky-file-permissions: File permissions unset or incorrect.
...
Failed: 11 failure(s), 0 warning(s) in 1 files processed of 1 encountered. Last profile that met the validation criteria was 'min'.
```

Each line names a **rule** and the line number. You may also see harmless warnings about `DSA`.

**Input file** (`project/tidy.yml`), written properly:
```yaml
---
- name: Install the web server and the code
  hosts: web
  become: true

  tasks:
    - name: Install nginx
      ansible.builtin.apt:
        name: nginx
        state: present

    - name: Get the code
      ansible.builtin.git:
        repo: https://github.com/ansible/ansible-examples.git
        dest: /opt/examples
        version: master

    - name: Copy the page
      ansible.builtin.copy:
        src: index.html
        dest: /var/www/html/index.html
        mode: "0644"
```

**Command:**
```bash
ansible-lint tidy.yml
```
**Sample Output:**
```text
Passed: 0 failure(s), 0 warning(s) in 1 files processed of 1 encountered. Last profile that met the validation criteria was 'production'.
```

### Let it fix the easy ones

**Command:**
```bash
cp messy.yml fixme.yml
ansible-lint --fix fixme.yml
```
**Sample Output** (the end):
```text
Failed: 6 failure(s), 0 warning(s) in 1 files processed of 1 encountered. Last profile that met the validation criteria was 'min'.
```

It corrected module names, `yes` and a capital letter. The other six need a person to decide. **Look at what it changed** before you commit.

### Disagree on purpose

A comment silences one rule in one place:

```yaml
      ansible.builtin.apt: # noqa: package-latest
```

To skip a rule everywhere, list it under `skip_list:` in a file called `.ansible-lint`.

---

## 3. Molecule

**Molecule** tests a role: apply it, apply it **again** and expect no change, then check the result.

**Input file** (`project/roles/webpage/tasks/main.yml`), the role to test:
```yaml
---
- name: Install nginx
  ansible.builtin.apt:
    name: nginx
    state: present
    update_cache: true

- name: Put the home page in place
  ansible.builtin.copy:
    content: "<h1>Tested by Molecule</h1>\n"
    dest: /var/www/html/index.html
    mode: "0644"

- name: Make sure nginx is running
  ansible.builtin.service:
    name: nginx
    state: started
```

**Input file** (`project/molecule/default/molecule.yml`):
```yaml
---
ansible:
  executor:
    args:
      ansible_playbook:
        - --inventory=${MOLECULE_PROJECT_DIRECTORY}/inventory.ini
  env:
    ANSIBLE_ROLES_PATH: ${MOLECULE_PROJECT_DIRECTORY}/roles

scenario:
  test_sequence:
    - syntax
    - converge
    - idempotence
    - verify
```

**Input file** (`project/molecule/default/converge.yml`):
```yaml
---
- name: Apply the role
  hosts: web
  become: true

  tasks:
    - name: Run the role under test
      ansible.builtin.include_role:
        name: webpage
```

**Input file** (`project/molecule/default/verify.yml`):
```yaml
---
- name: Check the result
  hosts: web
  gather_facts: false

  tasks:
    - name: Ask the website
      ansible.builtin.uri:
        url: http://localhost
        return_content: true
      register: page

    - name: The right page is served
      ansible.builtin.assert:
        that:
          - "'Tested by Molecule' in page.content"
```

**Command:**
```bash
molecule test
```
**Sample Output** (the end):
```text
default > syntax: Executed: Successful
default > converge: Executed: Successful
default > idempotence: Executed: Successful
default > verify: Executed: Successful
```

| Step | What happens |
|------|--------------|
| `syntax` | Is the playbook readable? |
| `converge` | Apply the role |
| `idempotence` | Apply again. **Any `changed` fails the test** |
| `verify` | Your own checks |

### Catch a bad task

Add this to the end of the role and run `molecule test` again:

```yaml
- name: Record the time of this run
  ansible.builtin.shell: date > /tmp/last_run
```

**Sample Output** (shortened):
```text
CRITICAL Idempotence test failed because of the following tasks:
*  => webpage : Record the time of this run
```

**The tool found what a single successful run hides.** Remove the task again.

> Here Molecule uses the lab's own web servers. In a real project it usually **creates throwaway machines** first and destroys them afterwards, with `create.yml` and `destroy.yml`, so that every test starts clean. Older tutorials use a `driver` and `platforms` layout, which looks different.

---

## 4. Common mistakes

| Mistake | Fix |
|---------|-----|
| Silencing rules until it passes | Understand each rule first |
| Testing only the first run | Always check idempotence |
| Running tests against live servers | Use throwaway machines |

---

## 5. Try it yourself

1. Which tool reads code without running it?
2. What does the idempotence step expect?
3. How do you silence one rule for one task?

<details>
<summary>Answers</summary>

1. `ansible-lint`
2. No task reports `changed` on the second run.
3. A `# noqa: rule-name` comment.

</details>

---

## 6. Quick recap

- `ansible-lint` checks style and risky habits.
- `molecule test` runs a role twice and verifies the result.
- Run both before sharing code. Page 33 puts them in a pipeline.

**Next page:** [31 The full project](31-full-project.md)
