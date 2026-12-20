# Look Inside a Container

> **Before this page:** you have finished page [08](08-run-create-start.md). You can run, stop and remove containers.
>
> **By the end of this page** you can read a container's output, run commands inside it, inspect its settings, copy files in and out, watch its resource use, and **prove for yourself that a container is an ordinary process on the host**.

---

## 1. A container you cannot see into

You start a container with `-d`. It is in the background. How do you know if it works? Where did its output go? How do you check a file inside it?

A container is not a black box. Docker gives you a set of tools to look inside. Together they are your **debugging kit**.

For this page, start a web server and keep it running:

**Command:**
```bash
docker run -d --name web -p 8080:80 nginx
```
**Sample Output:**
```text
2fa2afcb6fe7d560280a281014a3af0b9feda17ff336f402f37c3de9cd81b403
```

(`-p 8080:80` publishes the container's port 80 on port 8080 of your machine. Page 11 explains it. For now just use it.)

---

## 2. The toolbox

| I want to... | Command |
|--------------|---------|
| Read what the container printed | `docker logs` |
| Run a command or open a shell **inside** | `docker exec` |
| See every setting and the current state | `docker inspect` |
| See the processes inside | `docker top` |
| See live CPU, memory and network use | `docker stats` |
| Copy files between host and container | `docker cp` |
| See which files changed | `docker diff` |
| See published ports | `docker port` |
| Watch what the daemon is doing | `docker events` |

**A debugging path.** Read it from the top. Each step answers one question and sends you to the next tool.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    A["Something is wrong"] --> B["docker ps -a<br/>is it running or exited?"]
    B --> C["docker logs<br/>what did it print?"]
    C --> D["docker inspect<br/>exit code, config,<br/>ports, mounts"]
    D --> E["docker exec<br/>look around inside"]
    E --> F["docker stats and top<br/>is it using too much?"]
    classDef start fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef tool fill:#D6EAF8,stroke:#2874A6,color:#000
    class A start
    class B,C,D,E,F tool
```

---

## 3. `docker logs`: what the container printed

Docker captures everything the main process writes to **stdout** and **stderr** and stores it as the container's log.

**Command:**
```bash
curl -s localhost:8080 > /dev/null
docker logs web
```
**Sample Output** (the last lines):
```text
2026/12/16 16:48:21 [notice] 1#1: start worker process 43
2026/12/16 16:48:21 [notice] 1#1: start worker process 44
172.17.0.1 - - [16/Dec/2026:16:48:23 +0000] "GET / HTTP/1.1" 200 896 "-" "curl/7.81.0" "-"
```

The last line is your request, written by nginx to stdout.

| Option | Meaning |
|--------|---------|
| `-f` | **Follow**: keep printing new lines (press Ctrl+C to stop following) |
| `--tail 20` | Only the last 20 lines |
| `-t` | Add a timestamp to every line |
| `--since 10m` | Only lines from the last 10 minutes |
| `--until 5m` | Only lines older than 5 minutes |

**Command:**
```bash
docker logs -t --tail 1 web
```
**Sample Output:**
```text
2026-12-16T16:48:23.517679387Z 172.17.0.1 - - [16/Dec/2026:16:48:23 +0000] "GET / HTTP/1.1" 200 896 "-" "curl/7.81.0" "-"
```

> **A rule for containers:** applications should write logs to **stdout and stderr**, not to files inside the container. Then `docker logs`, and later Kubernetes and your log collector, can all read them. The official nginx image does this for you.

---

## 4. `docker exec`: run a command inside

`docker exec` starts a **second process inside a running container**. The container must already be running.

**Command:**
```bash
docker exec web hostname
docker exec web cat /etc/os-release | head -2
```
**Sample Output:**
```text
fd9ca3e18100
PRETTY_NAME="Debian GNU/Linux 13 (trixie)"
NAME="Debian GNU/Linux"
```

The nginx image is built on **Debian**, while your host may be Ubuntu or Windows. The container has its **own user space** (page 02).

### 4.1 Get a shell: `-it`

To explore, open an interactive shell. Most images have `bash` or at least `sh`.

**Command:**
```bash
docker exec -it web bash
```

A session looks like this:

```text
root@fd9ca3e18100:/# whoami
root
root@fd9ca3e18100:/# ls /usr/share/nginx/html
50x.html  index.html
root@fd9ca3e18100:/# exit
```

When you `exit`, only your **extra** process ends. The **container keeps running**, because its main process (nginx) is untouched. This is the big difference from `docker run -it`, where the shell *is* the main process.

| Option | Meaning |
|--------|---------|
| `-it` | Interactive terminal |
| `-u root` or `-u 1000` | Run as another user |
| `-e NAME=value` | Set an environment variable for this command |
| `-w /tmp` | Start in a different working directory |

**Command:**
```bash
docker exec -w /usr/share/nginx/html web ls
```
**Sample Output:**
```text
50x.html
index.html
```

### 4.2 `exec` vs `attach` vs `run`

| Command | What it does |
|---------|--------------|
| `docker run` | Creates a **new** container |
| `docker exec` | Starts an **extra process in a running** container |
| `docker attach` | Connects your terminal to the **main process** of a running container. Ctrl+C can stop the container, so be careful |

---

## 5. `docker inspect`: everything about a container

`inspect` prints a very long JSON document with all the container's settings. You usually read one piece with `--format`.

**Command:**
```bash
docker inspect -f '{{.State.Status}} pid={{.State.Pid}}' web
docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' web
docker inspect -f '{{.Config.Image}} {{.HostConfig.PortBindings}}' web
```
**Sample Output:**
```text
running pid=15761
172.17.0.2
nginx map[80/tcp:[{ 8080}]]
```

| Field you ask for | Tells you |
|-------------------|-----------|
| `{{.State.Status}}` | `running`, `exited`... |
| `{{.State.ExitCode}}` | The exit code (page 08) |
| `{{.State.OOMKilled}}` | Whether the kernel killed it for memory |
| `{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}` | Its IP address on each network it has joined |
| `{{json .Mounts}}` | Volumes and bind mounts (page 12) |
| `{{json .Config.Env}}` | Environment variables |
| `{{.HostConfig.RestartPolicy.Name}}` | The restart policy |

`docker inspect` also works on images, networks and volumes.

---

## 6. Proof: a container is a host process

Look at the `pid=15761` above. That is the container's main process as the **host** sees it. You can find it in the host's own process list:

**Command** (run on the Linux host, not inside the container):
```bash
PID=$(docker inspect -f '{{.State.Pid}}' web)
ps -o pid,ppid,user,cmd -p $PID
```
**Sample Output:**
```text
    PID    PPID USER     CMD
  15761   15739 root     nginx: master process nginx -g daemon off;
```

There it is: an **ordinary process**, owned by `root`, with the command `nginx`. Its parent (PID 15739) is the small helper that containerd uses to supervise the container. There is no virtual machine here.

Now see the **same process from inside**:

Many slim images have no `ps` tool inside. `docker top` solves that: it reads the **host's** process list and shows only the processes of this container.

**Command:**
```bash
docker top web
```
**Sample Output** (shortened):
```text
UID       PID     PPID    C   STIME   TTY   TIME       CMD
root      15761   15739   4   22:18   ?     00:00:00   nginx: master process nginx -g daemon off;
systemd+  15854   15761   0   22:18   ?     00:00:00   nginx: worker process
systemd+  15855   15761   0   22:18   ?     00:00:00   nginx: worker process
```

(The real output lists one worker per CPU core.) The `PID` column is the **host's** numbering.

To see the **namespace** at work, run a container that has `ps`. Alpine does:

**Command:**
```bash
docker run --rm alpine ps
```
**Sample Output:**
```text
PID   USER     TIME  COMMAND
    1 root      0:00 ps
```

Inside, `ps` is **PID 1**, and it sees **only itself**. That is the `pid` namespace from page 02. The same trick works for the hostname:

**Command:**
```bash
hostname
docker run --rm alpine hostname
```
**Sample Output:**
```text
devbox
476e8b851e33
```

The host's name is `devbox` in this example. The container's hostname is its container ID. That is the `uts` namespace.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["docker top<br/>and host ps"] -- "host view" --> P["The same<br/>nginx process"]
    B["docker exec<br/>inside the container"] -- "container view" --> P
    classDef v fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef p fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B v
    class P p
```

---

## 7. `docker stats`: live resource use

**Command:**
```bash
docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.PIDs}}' web
```
**Sample Output:**
```text
NAME   CPU %   MEM USAGE / LIMIT     PIDS
web    0.00%   15.92MiB / 7.432GiB   17
```

| Column | Meaning |
|--------|---------|
| `CPU %` | Share of CPU the container is using |
| `MEM USAGE / LIMIT` | Memory in use, and its limit (here the whole machine, since no limit was set) |
| `PIDS` | Number of processes in the container |

Without `--no-stream`, `docker stats` keeps refreshing like `top`. Press Ctrl+C to leave.

---

## 8. `docker cp`: copy files in and out

Copies files between the host and a container (running **or stopped**).

**Command** (copy a config file **out**):
```bash
mkdir -p ~/docs-cp && cd ~/docs-cp
docker cp web:/etc/nginx/nginx.conf .
ls
head -4 nginx.conf
```
**Sample Output:**
```text
nginx.conf

user  nginx;
worker_processes  auto;

```

(The `head` output starts with an empty line, as in the original file.)

**Command** (copy a file **in**, then see it served):
```bash
echo '<h1>Hello from the host</h1>' > index.html
docker cp index.html web:/usr/share/nginx/html/index.html
curl -s localhost:8080
```
**Sample Output:**
```text
<h1>Hello from the host</h1>
```

The syntax is `docker cp SOURCE DEST`, and the **container side is written `NAME:/path`**. `docker cp` is good for **debugging and one-off changes**. Changes made this way live only in this container's writable layer. For repeatable setups use a Dockerfile (Part 3) or a bind mount (page 12).

---

## 9. `docker diff`, `docker port` and `docker events`

### 9.1 `docker diff`: what changed in the writable layer

**Command:**
```bash
docker diff web | head -6
```
**Sample Output:**
```text
C /usr
C /usr/share
C /usr/share/nginx
C /usr/share/nginx/html
C /usr/share/nginx/html/index.html
C /run
```

| Letter | Meaning |
|--------|---------|
| `A` | A file or folder was **added** |
| `C` | A file or folder was **changed** |
| `D` | A file or folder was **deleted** |

This is the writable layer from page 07 made visible. It shows your `index.html` change.

### 9.2 `docker port`

**Command:**
```bash
docker port web
```
**Sample Output:**
```text
80/tcp -> 0.0.0.0:8080
80/tcp -> [::]:8080
```

### 9.3 `docker events`

The daemon records every action. This is useful for seeing the exact lifecycle of a container.

**Command:**
```bash
docker events --since 2m --until 0s --filter container=web
```
**Sample Output** (shortened):
```text
2026-12-16T22:17:41.117166000+05:30 container create 2fa2afcb6fe7... (image=nginx, name=web)
2026-12-16T22:17:41.443196622+05:30 container start 2fa2afcb6fe7... (image=nginx, name=web)
```

The first two events are the **create and start** from page 08.

---

## 10. Clean up

```bash
docker rm -f web
```

---

## 11. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `docker exec` on a stopped container | `container ... is not running` | Start it first, or use `docker run` |
| `docker exec web bash` on an image with no bash | `executable file not found` | Use `sh` |
| `docker logs` shows nothing | The app writes to a **file**, not stdout | Make the app log to stdout, or `docker exec` and read the file |
| Using `docker attach` and pressing Ctrl+C | You stop the container | Use `docker exec` for shells. Detach with Ctrl+P then Ctrl+Q |
| Editing files inside a container with `exec`, then removing it | The changes are lost | Use a bind mount or rebuild the image |
| Forgetting `-it` on `exec` for a shell | The shell exits at once | `docker exec -it NAME sh` |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **stdout / stderr** | The two output streams of a process. Docker records both as the container's log |
| **exec** | Run an extra process inside a running container |
| **inspect** | Print a container's full JSON details |
| **Format template** | `{{.Field}}` syntax to pick out one value from `inspect` |
| **Writable layer** | The container's own changes on top of the image |
| **Host view / container view** | The same process with a different PID, depending on the namespace |

---

## 13. Try it yourself

1. Start `docker run -d --name t1 -p 8080:80 nginx`. Run `docker logs t1`. Call `curl localhost:8080`, then look at the logs again. What new line appeared?
2. Use `docker exec -it t1 bash` to get a shell. Find `/etc/nginx/nginx.conf`, then `exit`. Is the container still running?
3. Use `docker inspect -f` to print the container's IP address and its main process PID.
4. On the host (Linux or WSL), run `ps -p PID` for that PID. Compare with `docker top t1`.
5. Run `docker diff t1`. Then `docker exec t1 touch /tmp/hello`, and run `docker diff t1` again. What is new?
6. Copy `index.html` out of the container with `docker cp`, edit it, and copy it back. Check it with `curl`.
7. Run `docker stats --no-stream`. How much memory does nginx use?
8. **Clean up:** `docker rm -f t1`.

---

## 14. Quick recap

- `docker logs` shows the main process's **stdout and stderr**. Use `-f` to follow and `--tail` to limit.
- `docker exec -it NAME sh` opens a shell **inside** a running container without stopping it.
- `docker inspect -f '{{...}}'` reads exact settings, such as the exit code and the IP address.
- `docker top` and `docker stats` show processes and live resource use.
- `docker cp` copies files in and out. `docker diff` shows what changed.
- A container's main process is a **normal host process**. The `pid` and `uts` namespaces only change **what it sees**.

**Next page:** [10 Images](10-images.md)
