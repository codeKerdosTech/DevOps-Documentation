# Write Your Own Module, Filter and Test

> **Before this page:** page [28](28-dynamic-inventory.md). Basic Python.
>
> **By the end of this page** you have written a module that is idempotent and supports check mode, and two small plugins.

Sometimes no module does your job, and a pile of `shell` tasks is becoming fragile. A module of your own is **shorter than you think**: about forty lines of Python.

---

## 1. What a module does

**Read the diagram from left to right.** The same four steps, in every good module.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    A["1 Read the<br/>arguments"] --> B["2 Look at<br/>the server"]
    B --> C["3 Change only<br/>if needed"]
    C --> D["4 Report<br/>changed or not"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    class A,B,C,D a
```

---

## 2. The module

Put it in a folder called `library/` next to your playbook.

**Input file** (`project/library/shop_status.py`):
```python
#!/usr/bin/python
import os

from ansible.module_utils.basic import AnsibleModule

DOCUMENTATION = r"""
module: shop_status
short_description: Say whether the shop is open or closed
description:
  - Writes the word open or closed into a sign file.
options:
  state:
    description: What the sign should say.
    type: str
    required: true
    choices: [open, closed]
  path:
    description: The sign file.
    type: path
    default: /opt/shop_status
author:
  - Shop team
"""

EXAMPLES = r"""
- name: Close the shop
  shop_status:
    state: closed
"""


def main():
    # 1. Declare the arguments
    module = AnsibleModule(
        argument_spec=dict(
            state=dict(type="str", required=True, choices=["open", "closed"]),
            path=dict(type="path", default="/opt/shop_status"),
        ),
        supports_check_mode=True,
    )
    path = module.params["path"]
    wanted = module.params["state"] + "\n"

    # 2. Look at the server
    current = ""
    if os.path.exists(path):
        with open(path) as handle:
            current = handle.read()
    changed = current != wanted

    # 3. Change only if needed, and never in check mode
    if changed and not module.check_mode:
        try:
            with open(path, "w") as handle:
                handle.write(wanted)
        except OSError as error:
            module.fail_json(msg="Cannot write %s: %s" % (path, error))

    # 4. Report
    module.exit_json(changed=changed, path=path,
                     diff=dict(before=current, after=wanted))


if __name__ == "__main__":
    main()
```

| Piece | Why |
|-------|-----|
| `DOCUMENTATION`, `EXAMPLES` | `ansible-doc` reads them |
| `argument_spec` | Ansible checks the arguments for you |
| `supports_check_mode=True` | Allows `--check` |
| `exit_json`, `fail_json` | The only ways to finish. Do not use `print` |

**Input file** (`project/use-module.yml`):
```yaml
---
- name: Use our own module
  hosts: web1
  become: true
  gather_facts: false

  vars:
    wanted: closed

  tasks:
    - name: Set the shop sign
      shop_status:
        state: "{{ wanted }}"
```

**Command:**
```bash
ansible-playbook use-module.yml --check --diff
ansible-playbook use-module.yml --diff
ansible-playbook use-module.yml
```
**Sample Output** (first run, then the last recap):
```text
--- before
+++ after
@@ -0,0 +1 @@
+closed
...
web1                       : ok=1    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
```

The check run showed the change and made none. The second command made it. The third found nothing to do. **That is idempotency, and you wrote it.**

A wrong value is refused before your code changes anything:

**Command:**
```bash
ansible-playbook use-module.yml -e wanted=maybe
ansible-doc -M library shop_status
```
**Sample Output** (shortened):
```text
[ERROR]: Task failed: Module failed: value of state must be one of: open, closed, got: maybe
...
> MODULE shop_status (/work/library/shop_status.py)
...
  Writes the word open or closed into a sign file.
```

The module runs **on the server**, so it may only use Python that the server has.

---

## 3. A filter and a test

These run on the **control machine** and are even smaller.

**Input file** (`project/filter_plugins/money.py`):
```python
def rupees(amount):
    """Turn 1234.5 into Rs 1,234.50"""
    return "Rs {:,.2f}".format(float(amount))


class FilterModule:
    def filters(self):
        return {"rupees": rupees}
```

**Input file** (`project/test_plugins/ports.py`):
```python
def valid_port(value):
    return 0 < int(value) < 65536


class TestModule:
    def tests(self):
        return {"valid_port": valid_port}
```

**Input file** (`project/use-plugins.yml`):
```yaml
---
- name: Use our own filter and test
  hosts: web1
  gather_facts: false

  tasks:
    - name: Format and check
      ansible.builtin.debug:
        msg:
          - "{{ 1234.5 | rupees }}"
          - "{{ 8080 is valid_port }}"
          - "{{ 70000 is valid_port }}"
```

**Command:**
```bash
ansible-playbook use-plugins.yml
```
**Sample Output** (the message):
```text
    "msg": [
        "Rs 1,234.50",
        true,
        false
    ]
```

| Folder | Holds |
|--------|-------|
| `library/` | Modules |
| `filter_plugins/` | Filters |
| `test_plugins/` | Tests |
| `lookup_plugins/` | Lookups |
| `module_utils/` | Code shared between modules |

To share them, put them in a role or a collection, as on page [23](23-galaxy-and-collections.md).

---

## 4. Common mistakes

| Mistake | Fix |
|---------|-----|
| Printing from a module | Return data with `exit_json` |
| Always reporting `changed=True` | Compare first |
| Changing things in check mode | Test `module.check_mode` |
| Writing a module that already exists | Search with `ansible-doc -l` first |

---

## 5. Try it yourself

1. Which function ends a module with an error?
2. Where does a filter plugin run?
3. What should a module do in check mode?

<details>
<summary>Answers</summary>

1. `module.fail_json`
2. On the control machine.
3. Report what would change, and change nothing.

</details>

---

## 6. Quick recap

- A module reads arguments, looks, changes if needed and reports.
- `library/` next to the playbook is all it takes to use it.
- Filters and tests are ordinary Python functions.

**Next page:** [30 Lint and Molecule](30-lint-and-molecule.md)
