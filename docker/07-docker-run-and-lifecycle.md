# `docker run` and the Container Lifecycle

> **Before this page:** you have finished page [06](06-install-and-verify.md). `docker run hello-world` works.
>
> **By the end of this page** you can start a container, list running and stopped containers, stop and remove them, and explain **why a container stops when its command ends**.

---

## 1. "I started it, now where did it go?"

You run a command, text appears, and the prompt comes back. You run `docker ps` and the container is not listed. Did it fail? Is it gone?

To answer this, you need to know **what a container is while it runs, and what it is when it stops**.

---

## 2. The big idea: a container lives as long as its main process

A container is a **process** (page 02). When you start a container, Docker starts **one main command** inside it. That command is **PID 1** of the container.

> **The container runs while its main process runs. When that process exits, the container stops.**

| Main command | What happens |
|--------------|--------------|
| `echo hello` | Prints, then exits immediately. The container stops after a split second |
| `sleep 300` | Keeps running for 300 seconds, then exits |
| `nginx` (a web server) | Keeps running until you stop it |

A container is **not a machine that stays on**. It is "this one command, in its own box".

---

## 3. Your first real container

**Command:**
```bash
docker run alpine echo "hello from a container"
```
**Sample Output:**
```text
Unable to find image 'alpine:latest' locally
latest: Pulling from library/alpine
da0a1c98e295: Pull complete
Digest: sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e
Status: Downloaded newer image for alpine:latest
hello from a container
```

The first time, Docker had to **download** the image. Run the same command again and you only see the last line:

**Command:**
```bash
docker run alpine echo "hello from a container"
```
**Sample Output:**
```text
hello from a container
```

### 3.1 The syntax

```text
docker run [OPTIONS] IMAGE [COMMAND] [ARGUMENTS...]
```

| Part | In the example | Meaning |
|------|----------------|---------|
| `docker run` | | Create a container and start it |
| `OPTIONS` | (none yet) | Flags such as `-d` and `--name`. They go **before** the image |
| `IMAGE` | `alpine` | Which image to make the container from |
| `COMMAND` | `echo` | What to run **instead of the image's default command** |
| `ARGUMENTS` | `"hello from a container"` | Passed to the command |

> **Rule:** everything **after the image name** belongs to the **command inside the container**, not to Docker.

### 3.2 What `docker run` does

**Read the diagram from left to right.** It is a short chain. If the image is already on your machine, the pull step is skipped.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["docker run<br/>alpine echo hi"] --> B{"Image<br/>here?"}
    B -- "no" --> C["Pull it"]
    B -- "yes" --> D["Create and<br/>start it"]
    C --> D
    D --> F["Prints hi,<br/>then stops"]
    classDef step fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef choice fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef done fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,C,D step
    class B choice
    class F done
```

---

## 4. Listing containers: `docker ps`

**Command:**
```bash
docker ps
```
**Sample Output:**
```text
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
```

Empty. The `echo` container has already finished. `docker ps` shows **only running** containers. To see all containers, including stopped ones, use `-a`.

**Command:**
```bash
docker ps -a
```
**Sample Output:**
```text
CONTAINER ID   IMAGE     COMMAND                  CREATED          STATUS                      PORTS     NAMES
0961a1d6b792   alpine    "echo 'hello from a …"   9 seconds ago    Exited (0) 8 seconds ago              quirky_turing
```

Docker invents a random name (here `quirky_turing`) when you do not give one. Yours will differ. You get one row for each time you ran the command.

| Column | Meaning |
|--------|---------|
| `CONTAINER ID` | A short form of the container's long ID |
| `IMAGE` | The image it was created from |
| `COMMAND` | The main command (shortened if it is long) |
| `STATUS` | `Up ...` for running, `Exited (code) ...` for finished |
| `NAMES` | A unique name. You can use the name or the ID in any command |

`Exited (0)` means the command finished **successfully**. A non-zero code, such as `Exited (1)`, means the command failed.

### 4.1 Useful `docker ps` options

| Option | Meaning |
|--------|---------|
| `-a` | All containers, running and stopped |
| `-q` | Print only the IDs (useful in scripts) |
| `-l` | Only the latest container |
| `--filter name=web` | Only containers whose name matches |
| `--filter status=exited` | Only containers in a given state |
| `--format '{{.Names}} {{.Status}}'` | Choose your own columns |

---

## 5. A container that keeps running

A web server does not exit by itself. Start one in the **background** with `-d` (detached).

**Command:**
```bash
docker run -d --name web nginx
```
**Sample Output:**
```text
2fa2afcb6fe7d560280a281014a3af0b9feda17ff336f402f37c3de9cd81b403
```

Docker prints the **long container ID** and gives the prompt back. The container keeps running behind the scenes.

**Command:**
```bash
docker ps
```
**Sample Output:**
```text
CONTAINER ID   IMAGE     COMMAND                  CREATED         STATUS         PORTS     NAMES
2fa2afcb6fe7   nginx     "/docker-entrypoint.…"   2 seconds ago   Up 2 seconds   80/tcp    web
```

| Flag | Meaning |
|------|---------|
| `-d` | **Detached**: run in the background and print the container ID |
| `--name web` | Give the container the name `web` instead of a random one |

The `80/tcp` under `PORTS` means the image **declares** that nginx listens on port 80 inside the container. It is **not yet reachable from your computer**. Page 11 shows how to publish it.

---

## 6. Stopping and removing

A running container is protected. If you try to delete `web` while it runs, Docker refuses.

**Command:**
```bash
docker rm web
```
**Sample Output:**
```text
Error response from daemon: cannot remove container "/web": container is running: stop the container before removing or force remove
```

Stop it first.

**Command:**
```bash
docker stop web
```
**Sample Output:**
```text
web
```

The container is now `Exited`, but it **still exists**:

**Command:**
```bash
docker ps -a --filter name=web
```
**Sample Output:**
```text
CONTAINER ID   IMAGE     COMMAND                  CREATED          STATUS                     PORTS     NAMES
2fa2afcb6fe7   nginx     "/docker-entrypoint.…"   12 seconds ago   Exited (0) 2 seconds ago             web
```

Now delete it.

**Command:**
```bash
docker rm web
```
**Sample Output:**
```text
web
```

To stop and delete in one step, use `-f` (force):

```bash
docker rm -f web
```

| Command | What it does |
|---------|--------------|
| `docker stop NAME` | Ask the main process to exit, wait, then kill it if it will not |
| `docker rm NAME` | Delete a **stopped** container |
| `docker rm -f NAME` | Kill and delete a container in one step |
| `docker rm $(docker ps -aq)` | Delete **all** stopped containers. Use carefully |

---

## 7. The lifecycle: states of a container

A container is always in one **state**. These are the states you will see, and the commands that move it between them.

**Read the diagram:** each arrow is a command. A container ends at the **Removed** box only when you remove it.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    CR["Created"] -- "start" --> RU["Running"]
    RU -- "stop or process exits" --> EX["Exited"]
    EX -- "start" --> RU
    RU -- "pause" --> PA["Paused"]
    PA -- "unpause" --> RU
    EX -- "rm" --> RM["Removed"]
    CR -- "rm" --> RM
    classDef st fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef run fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef gone fill:#FADBD8,stroke:#B03A2E,color:#000
    class CR,PA,EX st
    class RU run
    class RM gone
```

| State | Meaning |
|-------|---------|
| **Created** | The container exists, but its process has not started |
| **Running** | The main process is running |
| **Paused** | The process is frozen (it still exists but gets no CPU) |
| **Exited** | The main process has finished. The container's files are still there |
| **Removed** | The container no longer exists |

`docker run` moves a container from nothing to **Running** in one go. Page 08 splits that into steps.

---

## 8. What happens to your data?

While a container runs, it has a thin **writable layer** on top of its image. Files you create inside go there.

- When the container **stops**, the layer **stays**. If you `start` it again, the files are still there.
- When the container is **removed**, the layer is **deleted**, and your files are gone.

**Read the diagram:** the image stays the same. Only the thin layer on top belongs to this one container.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    W["Writable layer<br/>belongs to this container<br/>deleted with it"] --> I["Image layers<br/>read only<br/>shared by all containers"]
    classDef w fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef i fill:#FDEBD0,stroke:#B9770E,color:#000
    class W w
    class I i
```

If data must **survive removal**, store it in a **volume**. Page [12](12-volumes-and-bind-mounts.md) shows how.

---

## 9. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Expecting `docker ps` to show a finished container | It is not listed | Use `docker ps -a` |
| Putting options after the image name: `docker run alpine -d echo hi` | `-d` is passed to the **command inside the container**, not to Docker | Options go **before** the image |
| Running `docker run` many times and never removing | Stopped containers pile up | Use `docker rm`, or `--rm` (page 08) |
| Reusing a name: `docker run --name web ...` twice | `Conflict. The container name "/web" is already in use` | `docker rm web` first, or choose another name |
| Using a name that does not exist as an image | `pull access denied ... repository does not exist` and exit code 125 | Check the spelling of the image name |
| Starting a command that exits at once, with `-d` | The container is `Exited` right away | Check `docker logs NAME` (page 09) |

Real error messages for the last two:

**Command:**
```bash
docker run --rm nosuchimage-docs:1
echo "exit code: $?"
```
**Sample Output:**
```text
Unable to find image 'nosuchimage-docs:1' locally
docker: Error response from daemon: pull access denied for nosuchimage-docs, repository does not exist or may require 'docker login': denied: requested access to the resource is denied

exit code: 125
```

**Command:**
```bash
docker run -d --name web nginx
```
**Sample Output** (when a container named `web` already exists):
```text
docker: Error response from daemon: Conflict. The container name "/web" is already in use by container "2fa2afcb6fe7d560280a281014a3af0b9feda17ff336f402f37c3de9cd81b403". You have to remove (or rename) that container to be able to reuse that name.

Run 'docker run --help' for more information
```

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Image** | The read-only package a container is made from |
| **Container** | A running or stopped instance of an image |
| **Main process (PID 1)** | The command a container runs. When it exits, the container stops |
| **Detached (`-d`)** | Running in the background |
| **State** | Created, Running, Paused, Exited or Removed |
| **Writable layer** | The thin layer where a container's changes go. It is deleted with the container |

---

## 11. Try it yourself

1. Run `docker run alpine echo "my first container"`. Then run `docker ps` and `docker ps -a`. Which one shows your container, and why?
2. Run `docker run alpine ls /`. Which folders do you see? Compare with `ls /` on your own machine.
3. Run `docker run -d --name practice nginx`. Check `docker ps`. Stop it, then check `docker ps -a`. Remove it, then check `docker ps -a` again.
4. Run `docker run alpine cat /etc/os-release` and read the output. Which operating system is **inside** the container? Which one is your **host**?
5. Run `docker run -d --name twice alpine sleep 5`. After ten seconds run `docker ps -a`. What is the status, and why?
6. **Clean up:** remove every container you created on this page.

---

## 12. Quick recap

- `docker run IMAGE COMMAND` pulls the image if needed, **creates** a container and **starts** it.
- A container lives **only as long as its main process**.
- `docker ps` shows running containers. `docker ps -a` shows all of them.
- `-d` runs in the background. `--name` gives a name.
- `docker stop` stops, `docker rm` deletes. A running container needs `-f` to be deleted.
- A container's writable layer is **deleted with the container**.

**Next page:** [08 `run`, `create` and `start`](08-run-create-start.md)
