# Variables

> **Before this page:** page [09](09-idempotency.md).
>
> **By the end of this page** one playbook can behave differently for each server, and you know which value wins when there are several.

You have a test server and a live server. They are almost the same: only the name and the port differ. Would you keep two copies of the playbook? Then every fix must be made twice. A **variable** lets you keep one playbook and change only the values.

---

## 1. Define and use

**Input file** (`project/vars.yml`):
```yaml
---
- name: Meet variables
  hosts: web
  gather_facts: false

  vars:
    shop_name: Green Store
    shop_port: 80
    products:
      - apple
      - mango
    owner:
      name: Asha
      city: Pune

  tasks:
    - name: One value
      ansible.builtin.debug:
        msg: "Welcome to {{ shop_name }} on port {{ shop_port }}"

    - name: From a list and a dictionary
      ansible.builtin.debug:
        msg: "{{ products | length }} products, first is {{ products[0] }}. Owner is {{ owner.name }}"
```

| Writing | Gets |
|---------|------|
| `{{ shop_name }}` | The value |
| `{{ products[0] }}` | The **first** item of a list. Counting starts at 0 |
| `{{ owner.name }}` | A value inside a dictionary |
| `{{ products \| length }}` | How many items. The `\|` here is a **filter**, see page 16 |

`debug` only prints. `gather_facts: false` skips the facts task, to make the run shorter.

**Command:**
```bash
ansible-playbook vars.yml
```
**Sample Output** (shortened):
```text
ok: [web1] => {
    "msg": "Welcome to Green Store on port 80"
}
...
ok: [web1] => {
    "msg": "2 products, first is apple. Owner is Asha"
}
```

**Names** may use letters, numbers and `_`, and must not start with a number. `shop_name` is good, `shop-name` is not.

---

## 2. The quoting rule

A value that **starts** with `{{` must be in quotes. Otherwise YAML thinks a dictionary begins.

**Input file** (`project/bad-quote.yml`):
```yaml
---
- name: Broken on purpose
  hosts: web
  gather_facts: false
  vars:
    name: shop
    title: {{ name }}
  tasks:
    - ansible.builtin.debug:
        var: title
```

**Command:**
```bash
ansible-playbook bad-quote.yml
```
**Sample Output** (shortened):
```text
[ERROR]: YAML parsing failed: This may be an issue with missing quotes around a template block.
Origin: /work/bad-quote.yml:7:12
```

**Fix:** `title: "{{ name }}"`

And a name that was never defined stops the task:

**Input file** (`project/undefined.yml`):
```yaml
---
- name: Uses a variable nobody defined
  hosts: web1
  gather_facts: false

  tasks:
    - name: Show it
      ansible.builtin.debug:
        msg: "{{ shop_colour }}"
```

**Command:**
```bash
ansible-playbook undefined.yml
```
**Sample Output** (the important part):
```text
Error while resolving value for 'msg': 'shop_colour' is undefined
```

---

## 3. Where can variables live?

| Place | Who gets the value |
|-------|--------------------|
| `vars:` in a play | That play |
| `vars_files:` | That play, read from a file |
| `group_vars/all.yml` | Every server |
| `group_vars/web.yml` | Servers in the group `web` |
| `host_vars/web2.yml` | Only `web2` |
| `-e name=value` | This one run |

`group_vars` and `host_vars` are folders next to your inventory. **The file name must match the group or server name.**

### A file of variables

**Input file** (`project/shop_vars.yml`):
```yaml
shop_name: File Store
shop_city: Delhi
```

**Input file** (`project/vars-file.yml`):
```yaml
---
- name: Variables from a file
  hosts: web1
  gather_facts: false
  vars_files:
    - shop_vars.yml

  tasks:
    - name: Use them
      ansible.builtin.debug:
        msg: "{{ shop_name }} in {{ shop_city }}"
```

**Command:**
```bash
ansible-playbook vars-file.yml
```
**Sample Output** (the message):
```text
    "msg": "File Store in Delhi"
```

---

## 4. One playbook, different answers

**Input files:**

`project/greet.yml`
```yaml
---
- name: Where does the value come from?
  hosts: web
  gather_facts: false

  tasks:
    - name: Show the greeting
      ansible.builtin.debug:
        msg: "{{ greeting }} from {{ inventory_hostname }}"
```

`project/group_vars/all.yml`
```yaml
greeting: Hello
```

`project/group_vars/web.yml`
```yaml
greeting: Welcome
```

`project/host_vars/web2.yml`
```yaml
greeting: Namaste
```

**Command:**
```bash
ansible-playbook greet.yml
```
**Sample Output** (the messages):
```text
    "msg": "Welcome from web1"
    "msg": "Namaste from web2"
```

Both are web servers, so `web.yml` beats `all.yml`. web2 also has its own file, which beats both. `inventory_hostname` is a ready-made variable: the server's name in the inventory.

---

## 5. Which value wins?

The rule of thumb: **the more specific place wins.**

**Read the diagram from left to right.** Each box beats the boxes before it.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 15, "rankSpacing": 18, "padding": 6}}}%%
flowchart LR
    A["group_vars<br/>all"] --> B["group_vars<br/>web"]
    B --> C["host_vars<br/>web2"]
    C --> D["vars in<br/>the play"]
    D --> E["-e on the<br/>command line"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class A,B,C,D a
    class E b
```

A variable in the play even beats `host_vars`:

**Input file** (`project/who-wins.yml`):
```yaml
---
- name: A play variable against host_vars
  hosts: web
  gather_facts: false
  vars:
    greeting: Good morning

  tasks:
    - name: Show the greeting
      ansible.builtin.debug:
        msg: "{{ greeting }} from {{ inventory_hostname }}"
```

**Command:**
```bash
ansible-playbook who-wins.yml
ansible-playbook greet.yml -e greeting=Hi
```
**Sample Output** (the messages of both runs):
```text
    "msg": "Good morning from web1"
    "msg": "Good morning from web2"
    "msg": "Hi from web1"
    "msg": "Hi from web2"
```

**`-e` always wins.** Page 20 shows the full list of places. To see what the inventory gives one server:

**Command:**
```bash
ansible-inventory --host web2
```
**Sample Output:**
```text
{
    "ansible_user": "deploy",
    "greeting": "Namaste"
}
```

---

## 6. Common mistakes

| Mistake | Fix |
|---------|-----|
| `key: {{ x }}` without quotes | `key: "{{ x }}"` |
| The same variable set in many places | Set each value in **one** place |
| `group_vars/webservers.yml` when the group is `web` | The names must match exactly |
| A name with a hyphen | Use `_` |

---

## 7. Try it yourself

1. In `greet.yml`, change `hosts: web` to `hosts: all`. What does `db1` say?
2. How do you change `shop_name` for one run without editing `vars.yml`?
3. Why is `port: {{ shop_port }}` wrong?

<details>
<summary>Answers</summary>

1. `Hello from db1`. It only gets the value from `group_vars/all.yml`.
2. `ansible-playbook vars.yml -e shop_name=BlueStore`
3. It starts with `{{`, so it needs quotes.

</details>

---

## 8. Quick recap

- A **variable** keeps values separate from steps. Use it with `{{ name }}`.
- Put shared values in `group_vars`, exceptions in `host_vars`.
- More specific beats more general, and `-e` beats everything.
- Quote a value that starts with `{{`.

**Next page:** [11 Facts, magic variables and register](11-facts-magic-register.md)
