# Install and Verify

> **Before this page:** you have finished Part 1 (pages 01 to 05). You know what a container is and why it is portable.
>
> **By the end of this page** you have a working Docker installation, you know the difference between the **client** and the **daemon**, and you have run your first container.

---

## 1. Is Docker really working?

Installing software is easy. Knowing it **works** is harder. A Docker install has two parts that must both be running:

| Part | What it is |
|------|-----------|
| **The client** | The `docker` command you type |
| **The daemon** | A background program (`dockerd`) that does the real work |

If the client is installed but the daemon is not running, `docker` prints an error for every command. This page shows how to install both and check them.

---

## 2. The big idea: client and daemon

When you type `docker run nginx`, the `docker` program does **not** create the container. It sends a **request** to the daemon through a local socket. The daemon talks to containerd and runc, and pulls images from a registry when needed.

**Read the diagram from left to right.** You only touch the first box. Everything after it happens in the background.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    U["You type<br/>docker run nginx"] --> CLI["docker CLI<br/>the client"]
    CLI -- "REST API over<br/>docker.sock" --> D["dockerd<br/>the daemon"]
    D --> CD["containerd"]
    CD --> RC["runc"]
    D -- "pull" --> REG["Registry<br/>Docker Hub"]
    classDef you fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef cli fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef eng fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef reg fill:#E5E7E9,stroke:#566573,color:#000
    class U you
    class CLI cli
    class D,CD,RC eng
    class REG reg
```

Two consequences:

- The client and the daemon can be on **different machines**. `docker` can control a remote daemon.
- Anyone who can talk to the daemon's socket can start containers as root. **Access to the Docker socket is equal to root access.** Treat it carefully.

On Linux the socket is a file:

**Command:**
```bash
ls -l /var/run/docker.sock
```
**Sample Output:**
```text
srw-rw---- 1 root docker 0 Dec 16 22:44 /var/run/docker.sock
```

The `s` at the start means "socket". The owner is `root`, and the group is `docker`.

---

## 3. Which Docker should I install?

| Your computer | Install | Notes |
|---------------|---------|-------|
| **Linux server or desktop** (Ubuntu, Debian, Fedora, RHEL...) | **Docker Engine** | Free and open source. What servers and CI machines use |
| **Windows 10 or 11** | **Docker Desktop** with the **WSL 2** backend | Runs a Linux VM for you |
| **macOS** | **Docker Desktop** (or Colima, OrbStack, Podman Desktop) | Runs a Linux VM for you |
| **Windows and you want only the engine** | Install Docker Engine **inside WSL 2 Ubuntu** | Same steps as Linux (section 4) |

Remember page 02: a Linux container needs a Linux kernel. On Windows and macOS, **a hidden Linux VM** provides it. Your `docker` command talks to the engine inside that VM.

---

## 4. Install Docker Engine on Ubuntu

These steps follow the official Docker instructions for Ubuntu. They also work in WSL 2 Ubuntu. For other distributions, use the page for your system on `docs.docker.com/engine/install`.

**1. Remove old or unofficial packages (if any):**
```bash
for pkg in docker.io docker-doc docker-compose podman-docker containerd runc; do
  sudo apt-get remove -y $pkg
done
```

**2. Add Docker's official package repository:**
```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
https://download.docker.com/linux/ubuntu \
$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" | \
sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update
```

**3. Install the packages:**
```bash
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

| Package | What it is |
|---------|-----------|
| `docker-ce` | The daemon (`dockerd`) |
| `docker-ce-cli` | The `docker` command |
| `containerd.io` | containerd and runc |
| `docker-buildx-plugin` | The BuildKit-based builder (`docker buildx`) |
| `docker-compose-plugin` | `docker compose` (used in Part 4) |

**4. Make sure the daemon is running.** On a normal Linux system with systemd:
```bash
sudo systemctl enable --now docker
sudo systemctl status docker --no-pager
```

In **WSL 2 without systemd**, start it with `sudo service docker start`.

### 4.1 Install Docker Desktop (Windows and macOS)

1. Download Docker Desktop from the official Docker website.
2. On Windows, keep **Use WSL 2 instead of Hyper-V** ticked during installation.
3. Start Docker Desktop and **wait until it says the engine is running**.
4. Open a new terminal. The `docker` command is now available.

If a command fails on Windows with a message about `dockerDesktopLinuxEngine`, Docker Desktop is **installed but not started**. See section 7.

---

## 5. Run Docker without `sudo` (Linux)

By default only `root` and members of the `docker` group can use the socket. You can add yourself to the group:

```bash
sudo usermod -aG docker $USER
newgrp docker
```

Log out and log in again for it to apply everywhere.

> **Security note:** members of the `docker` group can get root on the machine, because they can start a container that mounts the host filesystem. Add only people you would trust with root. For stricter setups, look at **rootless Docker**.

---

## 6. Verify: three checks

### Check 1: is the client installed?

**Command:**
```bash
docker --version
```
**Sample Output:**
```text
Docker version 28.1.1, build 4eba377
```

Your version number will differ. The sample outputs in this series come from Docker 28. On **Docker 29** or newer some output looks different, and notes on this page and page [10](10-images.md) say where.

### Check 2: can the client reach the daemon?

**Command:**
```bash
docker version
```
**Sample Output:**
```text
Client: Docker Engine - Community
 Version:           28.1.1
 API version:       1.49
 Go version:        go1.23.8
 Git commit:        4eba377
 Built:             Fri Apr 18 09:52:18 2025
 OS/Arch:           linux/amd64
 Context:           default

Server: Docker Engine - Community
 Engine:
  Version:          28.1.1
  API version:      1.49 (minimum version 1.24)
  Go version:       go1.23.8
  Git commit:       01f442b
  Built:            Fri Apr 18 09:52:18 2025
  OS/Arch:          linux/amd64
  Experimental:     false
 containerd:
  Version:          1.7.27
  GitCommit:        05044ec0a9a75232cad458027ca83437aae3f4da
 runc:
  Version:          1.2.5
  GitCommit:        v1.2.5-0-g59923ef
 docker-init:
  Version:          0.19.0
  GitCommit:        de40ad0
```

This output proves the whole picture from section 2. There is a **Client** section and a **Server** section. The server lists **containerd** and **runc**, which are the layers from page 04. **If the `Server:` section is missing, the daemon is not reachable.**

### Check 3: run a container

**Command:**
```bash
docker run hello-world
```
**Sample Output:**
```text
Unable to find image 'hello-world:latest' locally
latest: Pulling from library/hello-world
4f55086f7dd0: Pull complete
Digest: sha256:8c1bdbe92e92a6c632bd8ece95b3547a40c7607df1e44fd91f649a030a4abdd1
Status: Downloaded newer image for hello-world:latest

Hello from Docker!
This message shows that your installation appears to be working correctly.

To generate this message, Docker took the following steps:
 1. The Docker client contacted the Docker daemon.
 2. The Docker daemon pulled the "hello-world" image from the Docker Hub.
    (amd64)
 3. The Docker daemon created a new container from that image which runs the
    executable that produces the output you are currently reading.
 4. The Docker daemon streamed that output to the Docker client, which sent it
    to your terminal.
...
```

(The text continues with a few more lines. Layer progress lines can look different on your screen.) The four numbered steps in the message are the same diagram as section 2.

If you see `Hello from Docker!`, **Docker works.**

---

## 7. Useful information commands

**`docker info`** shows how the daemon is set up. These lines are the most useful for now:

**Command:**
```bash
docker info | grep -E 'Server Version|Storage Driver|Cgroup Driver|Cgroup Version|Default Runtime|Operating System|Architecture'
```
**Sample Output:**
```text
 Server Version: 28.1.1
 Storage Driver: overlay2
 Cgroup Driver: systemd
 Cgroup Version: 2
 Default Runtime: runc
 Operating System: Ubuntu 22.04.5 LTS
 Architecture: x86_64
```

| Line | Meaning |
|------|---------|
| **Storage Driver: overlay2** | How image layers are stacked on disk (the standard choice) |
| **Cgroup Version** | Which cgroup system the kernel uses (the limits from page 02) |
| **Default Runtime: runc** | The low-level runtime from page 04 |

> **On Docker 29 or newer**, a fresh installation uses the **containerd image store**, so `Storage Driver` usually reads `overlayfs` instead of `overlay2`. An upgraded installation keeps its old setting.

**`docker context ls`** shows **which daemon** the client talks to. A context is a named connection (local socket, Docker Desktop or a remote host).

**Command:**
```bash
docker context ls
```
**Sample Output:**
```text
NAME            DESCRIPTION                               DOCKER ENDPOINT                             ERROR
default *       Current DOCKER_HOST based configuration   unix:///var/run/docker.sock                 
desktop-linux   Docker Desktop                            npipe:////./pipe/dockerDesktopLinuxEngine   
```

The `*` marks the active context. This listing comes from a machine that has both a Docker Engine in WSL and Docker Desktop installed. Yours may show only one line.

---

## 8. Common errors

| Message | Cause | Fix |
|---------|-------|-----|
| `Cannot connect to the Docker daemon at unix:///var/run/docker.sock. Is the docker daemon running?` | The daemon is not running | `sudo systemctl start docker` (or `sudo service docker start` in WSL) |
| `permission denied while trying to connect to the Docker daemon socket` | Your user is not in the `docker` group | Section 5, or use `sudo docker ...` |
| `failed to connect to the docker API at npipe:////./pipe/dockerDesktopLinuxEngine ... The system cannot find the file specified` (Windows) | Docker Desktop is installed but **not started** | Start Docker Desktop and wait for the engine to run |
| `docker: command not found` | The CLI is not installed or not in `PATH` | Reinstall, or open a new terminal |
| `Unable to find image ... locally`, then a connection error | No internet, or a proxy or firewall blocks Docker Hub | Check the network and proxy settings |
| `docker: Got permission denied ... /var/run/docker.sock` after adding the group | The group change needs a new login | `newgrp docker` or log out and in |

---

## 9. Clean up

`hello-world` left a stopped container behind. Remove it. You will meet `docker ps -a` and `docker rm` properly on the next page.

**Command:**
```bash
docker ps -a --filter ancestor=hello-world
docker rm $(docker ps -aq --filter ancestor=hello-world)
```

The first command lists the stopped container. The second removes it.

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Client** | The `docker` command |
| **Daemon (`dockerd`)** | The background service that manages containers and images |
| **Socket** | The file (`/var/run/docker.sock`) the client uses to talk to the daemon |
| **Docker Desktop** | An application that bundles a Linux VM and the engine for Windows and macOS |
| **Context** | A named connection from the client to a daemon |
| **Registry** | A server that stores images (Docker Hub is the default) |

---

## 11. Try it yourself

1. Run `docker --version` and `docker version`. In the second output, find the **Client** and **Server** sections, and the versions of **containerd** and **runc**.
2. Run `docker run hello-world`. Match each of the four numbered steps in its message to a box in the diagram in section 2.
3. Run `docker info` and find the **Storage Driver** and the **Default Runtime**.
4. **Optional:** stop the daemon (`sudo systemctl stop docker`, or quit Docker Desktop) and run `docker version`. What does the output look like? Start it again.
5. Why is adding a user to the `docker` group a security decision?

---

## 12. Quick recap

- Docker has a **client** (`docker`) and a **daemon** (`dockerd`). The client sends requests to the daemon over a **socket**.
- On Linux install **Docker Engine**. On Windows and macOS install **Docker Desktop**, which runs a hidden Linux VM.
- Verify with `docker --version`, `docker version` (a **Server** section must appear) and `docker run hello-world`.
- Access to the Docker socket is **equal to root**.
- The most common error is a **daemon that is not running**.

**Next page:** [07 `docker run` and the container lifecycle](07-docker-run-and-lifecycle.md)
