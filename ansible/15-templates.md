# Templates

> **Before this page:** page [14](14-handlers.md).
>
> **By the end of this page** one file of yours produces the right config or web page for every server.

Two web servers need the same home page, except that each must show its own name. Two copies of the file? With twenty servers, twenty? Write it **once**, with gaps, and let Ansible fill them. That file is a **template**.

---

## 1. How it works

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 35, "padding": 6}}}%%
flowchart LR
    T["Template<br/>index.html.j2"] --> E["template<br/>module"]
    V["Variables<br/>and facts"] --> E
    E --> A["web1 page"]
    E --> B["web2 page"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    class T,V,E a
    class A,B b
```

The template language is called **Jinja2**.

| Writing | Meaning |
|---------|---------|
| `{{ x }}` | Put the value here |
| `{% for ... %}` `{% endfor %}` | Repeat these lines |
| `{% if ... %}` `{% endif %}` | Include these lines only if true |
| `{# ... #}` | A comment that does not appear in the result |

Keep templates in a folder called `templates/`. Their names usually end in `.j2`.

---

## 2. Your first template

**Input file** (`project/templates/index.html.j2`):
```text
<h1>{{ shop_name }}</h1>
<p>Served by {{ inventory_hostname }}</p>
<ul>
{% for item in products %}
  <li>{{ item.name }}: Rs {{ item.price }}</li>
{% endfor %}
</ul>
{% if sale %}
<p>Sale is on!</p>
{% endif %}
```

**Input file** (`project/page.yml`):
```yaml
---
- name: Build the shop home page
  hosts: web
  become: true
  gather_facts: false

  vars:
    shop_name: Green Store
    sale: true
    products:
      - name: Apple
        price: 30
      - name: Mango
        price: 60

  tasks:
    - name: Make the page from the template
      ansible.builtin.template:
        src: index.html.j2
        dest: /var/www/html/index.html
        mode: "0644"
```

**Command:**
```bash
ansible-playbook page.yml
ansible web -a 'cat /var/www/html/index.html'
```
**Sample Output** (of the second command):
```text
web1 | CHANGED | rc=0 >>
<h1>Green Store</h1>
<p>Served by web1</p>
<ul>
  <li>Apple: Rs 30</li>
  <li>Mango: Rs 60</li>
</ul>
<p>Sale is on!</p>
web2 | CHANGED | rc=0 >>
<h1>Green Store</h1>
<p>Served by web2</p>
<ul>
  <li>Apple: Rs 30</li>
  <li>Mango: Rs 60</li>
</ul>
<p>Sale is on!</p>
```

Open ports 8081 and 8082 in your browser. **One file, two different pages.**

---

## 3. Preview, and a trap

`--check --diff` shows what a template would change. Try switching the sale off:

**Command:**
```bash
ansible-playbook page.yml --check --diff -e sale=false
```
**Sample Output** (the task):
```text
ok: [web2]
ok: [web1]
```

No change. `-e sale=false` sends the **text** `false`, and text that is not empty counts as true in `{% if %}`. No error warns you. Give a real true or false with JSON:

**Command:**
```bash
ansible-playbook page.yml --check --diff -e '{"sale": false}'
```
**Sample Output** (one server):
```text
   <li>Apple: Rs 30</li>
   <li>Mango: Rs 60</li>
 </ul>
-<p>Sale is on!</p>
changed: [web2]
```

In a template that must accept either form, write `{% if sale | bool %}`.

---

## 4. Refuse a broken file: `validate`

A mistake in a `sudo` rule file can stop `sudo` working for everyone. `validate` tests the new file **before** it replaces the old one. `%s` stands for the temporary new file.

**Input file** (`project/templates/shop-sudoers.j2`):
```text
# Managed by Ansible. Do not edit by hand.
{{ admin_user }} ALL=(root) NOPASSWD: /usr/sbin/service nginx *
```

**Input file** (`project/sudoers.yml`):
```yaml
---
- name: Let one user control nginx
  hosts: web1
  become: true
  gather_facts: false
  vars:
    admin_user: asha

  tasks:
    - name: Write the sudo rule, but only if it is valid
      ansible.builtin.template:
        src: shop-sudoers.j2
        dest: /etc/sudoers.d/shop
        mode: "0440"
        validate: /usr/sbin/visudo -cf %s
```

**Command** (a good value, then a bad one):
```bash
ansible-playbook sudoers.yml
ansible-playbook sudoers.yml -e '{"admin_user": "two words"}'
ansible web1 -a 'cat /etc/sudoers.d/shop' --become
```
**Sample Output** (the failure, shortened, then the file):
```text
[ERROR]: Task failed: Module failed: failed to validate
...
web1 | CHANGED | rc=0 >>
# Managed by Ansible. Do not edit by hand.
asha ALL=(root) NOPASSWD: /usr/sbin/service nginx *
```

**The good file is still there.** Use `validate` whenever a program can check its own config.

---

## 5. Common mistakes

| Mistake | Fix |
|---------|-----|
| Using `copy` for a file with `{{ }}` | `copy` sends it unchanged. Use `template` |
| Editing the file on the server | The next run overwrites it. Edit the template |
| Forgetting `{% endfor %}` or `{% endif %}` | Close every block |
| Trusting `-e x=false` | Use JSON, or `\| bool` |

Start generated files with a comment such as `Managed by Ansible`, so that people know not to edit them.

---

## 6. Try it yourself

1. Change the template so that only products costing more than 50 are listed.
2. Which module fills in `{{ }}`: `copy` or `template`?
3. What does `validate` do when the check fails?

<details>
<summary>Answers</summary>

1. Add a condition to the loop line:

```text
<h1>{{ shop_name }}</h1>
<p>Served by {{ inventory_hostname }}</p>
<ul>
{% for item in products if item.price > 50 %}
  <li>{{ item.name }}: Rs {{ item.price }}</li>
{% endfor %}
</ul>
{% if sale %}
<p>Sale is on!</p>
{% endif %}
```

2. `template`
3. The task fails and the old file stays.

</details>

---

## 7. Quick recap

- A **template** is a file with gaps, filled for each server.
- `{{ }}` prints, `{% %}` loops and decides.
- `--check --diff` previews the result.
- `validate` keeps a broken file from being installed.

**Next page:** [16 Jinja2 filters and tests](16-filters-and-tests.md)
