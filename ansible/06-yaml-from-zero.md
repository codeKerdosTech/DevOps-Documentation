# YAML from Zero

> **Before this page:** page [05](05-ansible-cfg.md). No YAML knowledge needed.
>
> **By the end of this page** you can read and write the YAML that Ansible uses, and avoid its famous surprises.

A colleague writes `country: NO` for Norway. The program reads it as **false**. Nothing crashes, the data is just silently wrong. YAML is easy to read, but it has a few traps, and twenty minutes here will save you hours later.

---

## 1. What is YAML?

**YAML** is a way to write data so that people can read it easily. Ansible uses it for playbooks and variables. A YAML file ends in `.yml` or `.yaml`.

It has only **three building blocks**.

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    Y["YAML"] --> V["Value<br/>port: 80"]
    Y --> L["List<br/>lines with a dash"]
    Y --> D["Dictionary<br/>key and value pairs"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class Y a
    class V,L,D b
```

---

## 2. All three in one file

Type this file in `project/`.

**Input file** (`project/server.yml`):
```yaml
# One web server, described as data
name: web1
port: 80
enabled: true

packages:          # a list
  - nginx
  - curl

owner:             # a dictionary
  name: Asha
  team: shop

users:             # a list of dictionaries
  - name: asha
    admin: true
  - name: ravi
    admin: false
```

| You see | It is |
|---------|-------|
| `name: web1` | A **key** and its **value**. Put a space after the colon |
| `- nginx` | One **item** of a list |
| `owner:` with lines below, moved right | A **dictionary** inside the file |
| `- name: asha` then `admin: true` | A list whose items are dictionaries |
| `# ...` | A comment |

**Spaces are the structure.** Lines that belong together start in the same column. Use **two spaces** for each level. **Tabs are not allowed.**

---

## 3. Ask the computer what it read

This is the best way to learn YAML. Python on the control machine can show you what your file really means.

**Command:**
```bash
python3 -c 'import sys,yaml,json; print(json.dumps(yaml.safe_load(sys.stdin), indent=2))' < server.yml
```
**Sample Output** (shortened):
```text
{
  "name": "web1",
  "port": 80,
  "enabled": true,
  "packages": [
    "nginx",
    "curl"
  ],
  "owner": {
    "name": "Asha",
    "team": "shop"
  },
  ...
}
```

`[ ]` marks a list and `{ }` marks a dictionary. Text is in quotes, numbers and `true` or `false` are not.

---

## 4. The surprises

**Input file** (`project/surprises.yml`):
```yaml
country: NO
answer: yes
version: 1.10
mode: 0644
```

**Command:**
```bash
python3 -c 'import sys,yaml,json; print(json.dumps(yaml.safe_load(sys.stdin), indent=2))' < surprises.yml
```
**Sample Output:**
```text
{
  "country": false,
  "answer": true,
  "version": 1.1,
  "mode": 420
}
```

| You wrote | It became | Why |
|-----------|-----------|-----|
| `NO` | `false` | `yes`, `no`, `on`, `off` mean true or false |
| `yes` | `true` | The same rule |
| `1.10` | `1.1` | It is a number, so the last zero is dropped |
| `0644` | `420` | A leading zero means a base-8 number |

**The cure is quotes.** With quotes, a value stays exactly the text you typed.

**Input file** (`project/fixed.yml`):
```yaml
country: "NO"
answer: "yes"
version: "1.10"
mode: "0644"
```

> **Rules for Ansible:** write `true` and `false` for yes-or-no settings. **Always quote** version numbers and file modes: `mode: "0644"`.

---

## 5. Long text

**Input file** (`project/text.yml`):
```yaml
keep_lines: |
  first line
  second line
one_line: >
  this long sentence
  is folded into one
```

**Sample Output** (same command, with `text.yml`):
```text
{
  "keep_lines": "first line\nsecond line\n",
  "one_line": "this long sentence is folded into one\n"
}
```

`|` **keeps** your line breaks. `>` **joins** the lines into one. Use `|` for file contents and scripts, and `>` for a long sentence.

---

## 6. The two errors everyone meets

`--syntax-check` reads a file and reports mistakes without doing anything.

### Wrong indentation

**Input file** (`project/bad-indent.yml`):
```yaml
- name: Broken on purpose
  hosts: web
  tasks:
    - name: Say hello
      ansible.builtin.debug:
        msg: hello
       verbosity: 0
```

**Command:**
```bash
ansible-playbook bad-indent.yml --syntax-check
```
**Sample Output:**
```text
[ERROR]: YAML parsing failed: While parsing a block mapping did not find expected key.
Origin: /work/bad-indent.yml:7:8

5       ansible.builtin.debug:
6         msg: hello
7        verbosity: 0
         ^ column 8
```

`verbosity` is one space short, so it lines up with nothing. **Read the line number and the arrow first.**

### A colon inside text

**Input file** (`project/bad-colon.yml`):
```yaml
- name: Broken on purpose
  hosts: web
  tasks:
    - name: Say hello
      ansible.builtin.debug:
        msg: Warning: disk is full
```

**Command:**
```bash
ansible-playbook bad-colon.yml --syntax-check
```
**Sample Output** (shortened):
```text
[ERROR]: YAML parsing failed: Colons in unquoted values must be followed by a non-space character.
Origin: /work/bad-colon.yml:6:21

6         msg: Warning: disk is full
                      ^ column 21
```

**Fix:** `msg: "Warning: disk is full"`.

---

## 7. Common mistakes

| Mistake | Fix |
|---------|-----|
| Using the Tab key | Set your editor to insert spaces |
| `key:value` without a space | `key: value` |
| `mode: 644` or `mode: 0644` without quotes | `mode: "0644"` |
| Text containing `: ` without quotes | Put the whole value in quotes |

---

## 8. Try it yourself

1. Write a YAML file for a server named `db1`, port `5432`, with a list of two backup days.
2. Is `enabled: "true"` a true-or-false value or text?
3. Fix this line: `msg: Time: now`

<details>
<summary>Answers</summary>

1. One correct answer:

```yaml
name: db1
port: 5432
backup_days:
  - monday
  - friday
```

2. **Text**, because it is in quotes.
3. `msg: "Time: now"`

</details>

---

## 9. Quick recap

- YAML is made of **values**, **lists** and **dictionaries**.
- **Indentation with spaces** shows what belongs together.
- Quote anything that could be misread: `"no"`, `"1.10"`, `"0644"`.
- `ansible-playbook FILE --syntax-check` finds mistakes and points at them.

**Next page:** [07 Your first playbook](07-first-playbook.md)
