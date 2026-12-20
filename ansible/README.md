# Ansible, from zero

Learn to manage one server or a hundred with the same few lines. Written for people who are **new to Ansible**. You need basic Linux commands and Docker installed.

## How to study

1. Read the pages **in order**.
2. **Type every command** in the practice lab from page 03. It costs nothing and runs on your computer.
3. Try the exercises **before** you open the answers.

## Pages

| Page | What you learn | Status |
|------|----------------|--------|
| [01](01-why-ansible.md) | Why Ansible exists | Ready |
| [02](02-how-ansible-works.md) | How Ansible works | Ready |
| [03](03-build-the-lab.md) | Build your practice lab | Ready |
| [04](04-inventory-and-ad-hoc.md) | Inventory and ad-hoc commands | Ready |
| [05](05-ansible-cfg.md) | The settings file, `ansible.cfg` | Ready |
| [06](06-yaml-from-zero.md) | YAML from zero | Ready |
| [07](07-first-playbook.md) | Your first playbook | Ready |
| [08](08-modules-and-ansible-doc.md) | Modules and ansible-doc | Ready |
| [09](09-idempotency.md) | Idempotency | Ready |
| [10](10-variables.md) | Variables | Ready |
| [11](11-facts-magic-register.md) | Facts, magic variables and register | Ready |
| [12](12-conditions.md) | Conditions | Ready |
| [13](13-loops.md) | Loops | Ready |
| [14](14-handlers.md) | Handlers | Ready |
| [15](15-templates.md) | Templates | Ready |
| [16](16-filters-and-tests.md) | Jinja2 filters and tests | Ready |
| [17](17-lookups.md) | Lookups | Ready |
| [18](18-errors-and-blocks.md) | Errors and blocks | Ready |
| [19](19-tags-check-debug.md) | Tags, check mode, diff and debugging | Ready |
| [20](20-inventory-and-precedence.md) | Inventory groups and variable priority | Ready |
| [21](21-include-and-import.md) | include and import | Ready |
| [22](22-roles.md) | Roles | Ready |
| [23](23-galaxy-and-collections.md) | Galaxy and collections | Ready |
| [24](24-vault.md) | Ansible Vault | Ready |
| [25](25-ssh-and-become.md) | SSH and privilege escalation | Ready |
| [26](26-delegation-and-run-once.md) | Delegation and run_once | Ready |
| [27](27-speed.md) | Speed and execution control | Ready |
| [28](28-dynamic-inventory.md) | Dynamic inventory | Ready |
| [29](29-own-module-and-plugins.md) | Your own module, filter and test | Ready |
| [30](30-lint-and-molecule.md) | Lint and Molecule | Ready |
| [31](31-full-project.md) | The full project | Ready |
| [32](32-rolling-updates.md) | Rolling updates | Ready |
| [33](33-ci-cd.md) | Ansible in CI/CD | Ready |
| [34](34-troubleshooting.md) | Troubleshooting | Ready |
| [35](35-beyond-the-lab.md) | Beyond the lab | Ready |
| [36](36-real-server.md) | Run on a real server, optional | Ready |
| [Cheat sheet](cheat-sheet.md) | Commands and keywords on one page | Ready |

## The lab files

The folder [`lab/`](lab/) holds everything the practice lab needs. Your Ansible files go in [`lab/project/`](lab/project/).

**Tested with:** ansible-core 2.21.7 (package `ansible` 14.7.0), Debian 12 practice servers, Docker Engine 28 on Ubuntu in WSL 2. Anything not run there is marked as such on its page.
