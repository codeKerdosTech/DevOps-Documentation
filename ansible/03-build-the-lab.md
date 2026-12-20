# Build Your Practice Lab

> **Before this page:** page [02](02-how-ansible-works.md). Docker with Compose works on your computer. If not, see [06 Install and verify](../docker/06-install-and-verify.md) in the Docker series.
>
> **By the end of this page** you have **your own small data centre**: a control machine and three servers, and all three answer you.

Real servers cost money, and one wrong command on them can hurt. Here you get servers you can **break on purpose** and get back fresh in a minute.

---

## 1. What you are building

**Read the diagram from left to right.** Four containers play the role of four machines.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 40, "padding": 6}}}%%
flowchart LR
    Y["You"] --> C["control<br/>Ansible is here"]
    C -- "SSH" --> A["web1<br/>port 8081"]
    C -- "SSH" --> B["web2<br/>port 8082"]
    C -- "SSH" --> D["db1"]
    classDef y fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef c fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef n fill:#D6EAF8,stroke:#2874A6,color:#000
    class Y y
    class C c
    class A,B,D n
```

You do **not** need to understand the Docker files to learn Ansible. They are explained briefly so that nothing is magic.

---

## 2. Get the files

Everything is already in the [`lab`](lab/) folder of this series:

```text
lab/
├── Dockerfile          builds the two kinds of machine
├── start-control.sh    makes the SSH key
├── compose.yaml        starts the four machines
└── project/            YOUR Ansible files live here
    ├── ansible.cfg
    └── inventory.ini
```

**`lab/Dockerfile`**
```dockerfile
# One file, two images: the practice "servers" and the control machine.

# ---- node: a server that Ansible manages ----
FROM debian:bookworm-slim AS node
RUN apt-get update \
    && apt-get install -y --no-install-recommends openssh-server python3 python3-apt sudo curl procps iproute2 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --shell /bin/bash deploy \
    && echo "deploy ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/deploy \
    && mkdir -p /run/sshd \
    && echo "AuthorizedKeysFile /keys/id_ed25519.pub .ssh/authorized_keys" > /etc/ssh/sshd_config.d/lab.conf
CMD ["/usr/sbin/sshd", "-D", "-e"]

# ---- control: the machine where you type Ansible commands ----
FROM python:3.12-slim AS control
RUN apt-get update \
    && apt-get install -y --no-install-recommends openssh-client less nano \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir ansible==14.7.0
# Hide a library warning that would only confuse a beginner
ENV PYTHONWARNINGS="ignore:DSA is deprecated"
# The editor that ansible-vault opens
ENV EDITOR=nano
COPY start-control.sh /usr/local/bin/start-control.sh
RUN chmod +x /usr/local/bin/start-control.sh
WORKDIR /work
CMD ["start-control.sh"]
```

**`lab/start-control.sh`**
```sh
#!/bin/sh
# Make an SSH key the first time, and give the PUBLIC half to the servers.
set -e
mkdir -p /root/.ssh
[ -f /root/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N "" -f /root/.ssh/id_ed25519
cp /root/.ssh/id_ed25519.pub /keys/id_ed25519.pub
exec sleep infinity
```

**`lab/compose.yaml`**
```yaml
name: ansible-lab

x-node: &node
  build:
    context: .
    target: node
  image: ansible-lab-node
  volumes:
    - keys:/keys:ro

services:
  control:
    build:
      context: .
      target: control
    image: ansible-lab-control
    hostname: control
    init: true   # lets "docker compose stop" finish quickly
    environment:
      ANSIBLE_CONFIG: /work/ansible.cfg
    volumes:
      - ./project:/work
      - keys:/keys

  web1:
    <<: *node
    hostname: web1
    ports:
      - "127.0.0.1:8081:80"

  web2:
    <<: *node
    hostname: web2
    ports:
      - "127.0.0.1:8082:80"

  db1:
    <<: *node
    hostname: db1
    cap_add:
      - SYS_PTRACE   # lets "service" see programs run by other users

volumes:
  keys:
```

| Part | What it does for you |
|------|----------------------|
| `deploy` user with `sudo` | The account Ansible logs in as |
| `start-control.sh` | Creates an SSH key and shares only the **public** half, so no password is needed |
| `./project:/work` | The folder `project` on your computer appears as `/work` in the control machine |

> **This lab is for learning only.** Passwordless `sudo` and switched-off host checking are not how you set up real servers. Page 25 will show the real way.

---

## 3. Start the lab

From inside the `lab` folder:

**Command:**
```bash
docker compose up -d --build
docker compose ps --format 'table {{.Service}}\t{{.State}}\t{{.Ports}}'
```
**Sample Output** (of the second command):
```text
SERVICE   STATE     PORTS
control   running
db1       running
web1      running   127.0.0.1:8081->80/tcp
web2      running   127.0.0.1:8082->80/tcp
```

The first start downloads and builds the images, so it takes a few minutes. Later starts take seconds.

---

## 4. Step into the control machine

**Command:**
```bash
docker compose exec control bash
```

Your prompt changes to something like `root@control:/work#`. **From now on, every `ansible` command in this series is typed here.** Type `exit` to come back.

---

## 5. The moment of truth

**Command:**
```bash
ansible all -m ping
```
**Sample Output:**
```text
web2 | SUCCESS => {
    "ansible_facts": {
        "discovered_interpreter_python": "/usr/bin/python3.11"
    },
    "changed": false,
    "ping": "pong"
}
web1 | SUCCESS => {
    "ansible_facts": {
        "discovered_interpreter_python": "/usr/bin/python3.11"
    },
    "changed": false,
    "ping": "pong"
}
db1 | SUCCESS => {
    "ansible_facts": {
        "discovered_interpreter_python": "/usr/bin/python3.11"
    },
    "changed": false,
    "ping": "pong"
}
```

**Three `pong`s. You are managing three servers.**

The order of the servers can differ each time, because Ansible works on them at the same time. `ping` here is **not** the network `ping`: it logs in over SSH and checks that Python works.

---

## 6. Daily commands

Run these **on your computer**, inside the `lab` folder.

| You want to | Command |
|-------------|---------|
| Pause the lab | `docker compose stop` |
| Continue | `docker compose start` |
| **Get fresh servers** after breaking something | `docker compose down -v` then `docker compose up -d` |
| Remove the lab | `docker compose down -v` |

Your files in `project/` are **kept** in all four cases.

---

## 7. If something goes wrong

| You see | Cause | Fix |
|---------|-------|-----|
| `port is already allocated` | Another program uses 8081 or 8082 | Change the left port number in `compose.yaml` |
| `UNREACHABLE` with `Could not resolve hostname` | That server is not running | `docker compose start` |
| `No inventory was parsed` | The settings file was not used | See page [05](05-ansible-cfg.md) |
| The control machine stops at once, with `not found` in its log | Windows line endings in `start-control.sh` | Save it with LF line endings |

---

## 8. Try it yourself

1. Stop one server with `docker compose stop web2`. Run `ansible all -m ping`. What do you see for `web2`?
2. Start it again and ping only the database: `ansible db -m ping`.

<details>
<summary>Answers</summary>

1. `web2 | UNREACHABLE!` with `Could not resolve hostname web2`. The other two still answer.
2. Only `db1` answers, because `db` is a group with one server.

</details>

---

## 9. Quick recap

- The lab is one **control** machine and three **servers**, all containers.
- Start it with `docker compose up -d --build`, enter with `docker compose exec control bash`.
- `ansible all -m ping` proves that Ansible can log in and use Python.
- `docker compose down -v` then `up -d` gives you fresh servers.

**Next page:** [04 Inventory and ad-hoc commands](04-inventory-and-ad-hoc.md)
