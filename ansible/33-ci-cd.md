# Ansible in CI/CD

> **Before this page:** pages [30](30-lint-and-molecule.md) and [31](31-full-project.md). Basic Git and GitHub.
>
> **By the end of this page** every change is checked automatically, and releases run from a pipeline instead of from someone's laptop.

"It worked on my computer" is a poor way to run servers. A **pipeline** runs the same checks and the same commands every time, and keeps a record.

---

## 1. The path of a change

**Read the diagram from left to right.**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    A["Pull<br/>request"] --> B["Checks<br/>lint and syntax"]
    B --> C["Review and<br/>merge to main"]
    C --> D["Approval"]
    D --> E["Deploy"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C,D a
    class E b
```

---

## 2. One script for the checks

Put the checks in a script, so that you can run exactly what the pipeline runs.

**Input file** (`project/shop/ci/check.sh`):
```bash
#!/bin/sh
# The checks a pipeline runs. It stops at the first failure.
set -eu

echo "--- lint"
ansible-lint site.yml

echo "--- syntax"
ansible-playbook site.yml --syntax-check

echo "All checks passed"
```

**Command** (with `ansible-lint` installed as on page 30):
```bash
cd /work/shop
export ANSIBLE_CONFIG=$PWD/ansible.cfg
sh ci/check.sh
```
**Sample Output:**
```text
--- lint
Passed: 0 failure(s), 0 warning(s) in 5 files processed of 5 encountered. Last profile that met the validation criteria was 'production'.
--- syntax
playbook: site.yml
All checks passed
```

Then go back to the lab's own settings:

**Command:**
```bash
cd /work
export ANSIBLE_CONFIG=/work/ansible.cfg
```

---

## 3. A GitHub Actions workflow

This file goes at the root of the repository, here the `shop` folder. **It was not run on GitHub for this page.** The script it calls was run.

**Input file** (`project/shop/.github/workflows/ansible.yml`):
```yaml
name: Ansible

on:
  pull_request:
  push:
    branches: [main]

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - uses: actions/setup-python@v7
        with:
          python-version: "3.12"
      - run: pip install ansible==14.7.0 ansible-lint==26.11.1
      - run: sh ci/check.sh

  deploy:
    needs: check
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    environment: production
    concurrency: production
    steps:
      - uses: actions/checkout@v7
      - uses: actions/setup-python@v7
        with:
          python-version: "3.12"
      - run: pip install ansible==14.7.0

      - name: Give the runner its secrets
        env:
          SSH_KEY: ${{ secrets.ANSIBLE_SSH_KEY }}
          KNOWN_HOSTS: ${{ secrets.ANSIBLE_KNOWN_HOSTS }}
          VAULT_PASSWORD: ${{ secrets.ANSIBLE_VAULT_PASSWORD }}
        run: |
          umask 077
          mkdir -p ~/.ssh
          echo "$SSH_KEY" > ~/.ssh/id_ed25519
          echo "$KNOWN_HOSTS" > ~/.ssh/known_hosts
          echo "$VAULT_PASSWORD" > ~/.vault_pass

      - name: Deploy
        env:
          ANSIBLE_HOST_KEY_CHECKING: "true"
        run: ansible-playbook site.yml --vault-password-file ~/.vault_pass
```

| Line | Why |
|------|-----|
| `needs: check` | No deploy unless the checks pass |
| `if: ...` | Deploy only from `main` |
| `environment: production` | Can be set to wait for a person's approval, depending on your GitHub plan |
| `concurrency: production` | Two deploys never run at the same time |
| `ANSIBLE_HOST_KEY_CHECKING: "true"` | Turns checking back on, whatever `ansible.cfg` says |

Check the current versions of the two `actions/` lines before you use them.

---

## 4. Secrets

Store these in the repository's **secrets**, never in the files:

| Secret | Holds |
|--------|-------|
| `ANSIBLE_SSH_KEY` | A private key made only for the pipeline |
| `ANSIBLE_KNOWN_HOSTS` | The servers' host keys, collected with `ssh-keyscan` and verified |
| `ANSIBLE_VAULT_PASSWORD` | The vault password |

The runner must be able to **reach** your servers. For servers in a private network, use a runner inside that network.

---

## 5. Good habits

| Habit | Reason |
|-------|--------|
| Pin the Ansible and collection versions | Today's success repeats tomorrow |
| Deploy to staging first | Mistakes are cheap there |
| Run `--check --diff` on the pull request | Reviewers see what would change |
| Never deploy by hand afterwards | The repository must stay the truth |

Other tools such as GitLab CI or Jenkins follow the same shape: install, check, then run `ansible-playbook`.

---

## 6. Try it yourself

1. Why does the check script start with `set -eu`?
2. Which job runs on a pull request?
3. Where does the vault password come from in the pipeline?

<details>
<summary>Answers</summary>

1. So that it stops at the first failure.
2. Only `check`.
3. From a repository secret.

</details>

---

## 7. Quick recap

- Put checks in a script, and run it locally and in the pipeline.
- Deploy only from `main`, after checks and approval.
- Secrets live in the pipeline's secret store.

**Next page:** [34 Troubleshooting](34-troubleshooting.md)
