# Jinja2 Filters and Tests

> **Before this page:** page [15](15-templates.md).
>
> **By the end of this page** you can clean up, search and reshape data inside a playbook.

The data you have is rarely the data you need. A name has extra spaces. A list has duplicates. You want only the products that are in stock. A **filter** changes a value, and a **test** asks a yes-or-no question about it.

---

## 1. The pipe

**Read the diagram from left to right.** Each filter takes the result of the one before.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["green store<br/>with spaces"] --> B["trim"]
    B --> C["title"]
    C --> D["Green Store"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class A,D a
    class B,C b
```

```text
{{ shop | trim | title }}
```

---

## 2. Try them

**Input file** (`project/filters.yml`):
```yaml
---
- name: Filters and tests
  hosts: web1
  gather_facts: false

  vars:
    shop: "  green store  "
    prices: [60, 30, 60]
    products:
      - { name: apple, price: 30, stock: 10 }
      - { name: mango, price: 60, stock: 0 }
    usual: { port: 80, colour: green }
    mine: { colour: blue }

  tasks:
    - name: Text
      ansible.builtin.debug:
        msg:
          - "{{ shop | trim | title }}"
          - "{{ shop | trim | replace(' ', '-') }}"
          - "{{ nickname | default('no nickname') }}"

    - name: Lists
      ansible.builtin.debug:
        msg:
          - "{{ prices | sort }}"
          - "{{ prices | unique }}"
          - "{{ prices | sum }}"
          - "{{ products | map(attribute='name') | join(', ') }}"
          - "{{ products | selectattr('stock', 'gt', 0) | map(attribute='name') | list }}"

    - name: Dictionaries, paths and numbers
      ansible.builtin.debug:
        msg:
          - "{{ usual | combine(mine) }}"
          - "{{ '/etc/nginx/nginx.conf' | basename }}"
          - "{{ '42' | int + 1 }}"

    - name: Tests
      ansible.builtin.debug:
        msg:
          - "{{ nickname is defined }}"
          - "{{ '1.22.1' is version('1.20', '>=') }}"
          - "{{ 'web1' is match('web') }}"
```

**Command:**
```bash
ansible-playbook filters.yml
```

The results, task by task and in the same order:

**Text**

| Expression | Result |
|------------|--------|
| `shop \| trim \| title` | `Green Store` |
| `shop \| trim \| replace(' ', '-')` | `green-store` |
| `nickname \| default('no nickname')` | `no nickname` |

**Lists**, from `prices: [60, 30, 60]`

| Expression | Result |
|------------|--------|
| `prices \| sort` | `[30, 60, 60]` |
| `prices \| unique` | `[60, 30]` |
| `prices \| sum` | `150` |
| `products \| map(attribute='name') \| join(', ')` | `apple, mango` |
| `products \| selectattr('stock', 'gt', 0) \| map(attribute='name') \| list` | `['apple']` |

`map` picks one value out of every item. `selectattr` keeps only the items that pass a test. `gt` means greater than.

**Dictionaries, paths and numbers**

| Expression | Result |
|------------|--------|
| `usual \| combine(mine)` | `{'colour': 'blue', 'port': 80}` |
| `'/etc/nginx/nginx.conf' \| basename` | `nginx.conf` |
| `'42' \| int + 1` | `43` |

`combine` merges two dictionaries, and the second one wins.

**Tests**, written with `is`

| Expression | Result |
|------------|--------|
| `nickname is defined` | `false` |
| `'1.22.1' is version('1.20', '>=')` | `true` |
| `'web1' is match('web')` | `true` |

Use `is version` for version numbers. Comparing them as text gives wrong answers, because `"1.9"` sorts after `"1.20"`.

---

## 3. Leave an argument out: `default(omit)`

Sometimes a module should get an argument only when you have a value for it.

**Input file** (`project/omit.yml`):
```yaml
---
- name: Leave an argument out when it has no value
  hosts: web1
  become: true
  gather_facts: false

  tasks:
    - name: Create a file, with a mode only if one is given
      ansible.builtin.file:
        path: /opt/report.txt
        state: touch
        mode: "{{ file_mode | default(omit) }}"
```

**Command:**
```bash
ansible-playbook omit.yml -e file_mode=0600
ansible web1 -a 'stat -c %a /opt/report.txt'
```
**Sample Output** (of the second command):
```text
web1 | CHANGED | rc=0 >>
600
```

Without `-e`, `omit` removes the `mode` argument completely.

---

## 4. More to know by name

| Filter | Does |
|--------|------|
| `lower`, `upper` | Change the case |
| `length` | Count |
| `split(',')` | Text to list |
| `regex_replace` | Change text with a pattern |
| `to_json`, `to_nice_yaml` | Data to text, for config files |
| `b64encode`, `b64decode` | Base64. It is **not** encryption |

---

## 5. Common mistakes

| Mistake | Fix |
|---------|-----|
| `map` without `list` or `join` | Finish the chain with `list` |
| Adding a number to text | Convert with `int` first |
| `default` for an **empty** value | `default('x', true)` also replaces empty text |
| Comparing versions with `>` | Use `is version` |

---

## 6. Try it yourself

1. From `products`, get the names of those with `stock` equal to 0.
2. What does `[1, 2, 2] | unique` give?
3. Which filter gives a value when a variable does not exist?

<details>
<summary>Answers</summary>

1.

```yaml
---
- name: Exercise
  hosts: web1
  gather_facts: false

  vars:
    products:
      - { name: apple, price: 30, stock: 10 }
      - { name: mango, price: 60, stock: 0 }

  tasks:
    - name: What is sold out?
      ansible.builtin.debug:
        msg: "{{ products | selectattr('stock', 'eq', 0) | map(attribute='name') | list }}"
```

The result is `['mango']`.

2. `[1, 2]`
3. `default`

</details>

---

## 7. Quick recap

- A **filter** uses `|` and changes a value. A **test** uses `is` and answers yes or no.
- `default`, `map`, `selectattr`, `join` and `combine` do most daily work.
- `default(omit)` leaves an argument out.

**Next page:** [17 Lookups](17-lookups.md)
