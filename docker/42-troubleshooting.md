# Troubleshooting

> **Before this page:** you have read pages [07](07-docker-run-and-lifecycle.md) to [14](14-cleaning-up.md).
>
> **By the end of this page** you can find out why a container stopped, why you cannot reach it, and why the disk is full.

---

## 1. Where to look first

**Read the diagram.** Start at the left and follow the answer that matches.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["docker ps -a"] --> B{"Status?"}
    B -- Created --> C["It never started<br/>read the run error"]
    B -- Exited --> D["docker logs<br/>then exit code"]
    B -- Restarting --> D
    B -- Up --> E["Check ports<br/>and network"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class A,B a
    class C,D,E b
```

Four commands solve most problems:

| Command | Tells you |
|---------|-----------|
| `docker ps -a` | Is it running? What was the exit code? |
| `docker logs NAME` | What the program said |
| `docker inspect NAME` | Exactly how it was configured and how it ended |
| `docker events` | What Docker did, and when |

---

## 2. Exit codes

**Command:**
```bash
docker run --name docs-t1 alpine:3.20 sh -c 'exit 3'
echo exit=$?
```
**Sample Output:**
```text
exit=3
```

The program's own exit code is passed through. Now a command that **does not exist**:

**Command:**
```bash
docker run --name docs-t2 alpine:3.20 nosuchcommand
echo exit=$?
```
**Sample Output** (shortened):
```text
docker: Error response from daemon: ... exec: "nosuchcommand": executable file not found in $PATH: unknown

Run 'docker run --help' for more information
exit=127
```

And a file that **cannot be executed**:

**Command:**
```bash
docker run --name docs-t3 alpine:3.20 /etc/hostname
echo exit=$?
```
**Sample Output** (shortened):
```text
docker: Error response from daemon: ... exec: "/etc/hostname": permission denied: unknown

Run 'docker run --help' for more information
exit=126
```

| Code | Usual meaning | First thing to check |
|------|---------------|----------------------|
| `0` | Finished normally | Should it have kept running? |
| `1` | The program reported an error | `docker logs` |
| `125` | Docker itself failed to run the container | The `docker run` options |
| `126` | Found but not executable | `chmod +x`, or the file type |
| `127` | Command not found | Spelling, `PATH`, a missing shell or library |
| `137` | Killed (`128 + 9`) | Out of memory, or a stop that timed out |
| `139` | Segmentation fault (`128 + 11`) | A bug, or the wrong CPU or library |
| `143` | Ended by `SIGTERM` (`128 + 15`) | Normally a clean stop |

---

## 3. Why exit code 137?

`137` means "killed", but not **why**. Two different causes:

### 3.1 A stop that timed out

**Command:**
```bash
docker run -d --name docs-t4 alpine:3.20 sleep 300
docker stop docs-t4
docker inspect -f '{{.State.ExitCode}} oom={{.State.OOMKilled}}' docs-t4
```
**Sample Output** (last line):
```text
137 oom=false
```

`sleep` ran as PID 1 and ignored `SIGTERM`, so Docker waited and then killed it. Fix: handle the signal, use the exec form, or add `--init` (page [25](25-CMD.md)).

### 3.2 Out of memory

**Command** (a loop that doubles a text until memory runs out, limited to 20 MB):
```bash
docker run --name docs-oom --memory 20m --memory-swap 20m alpine:3.20 \
  sh -c 'x=a; while true; do x=$x$x; done'
echo exit=$?
docker inspect -f '{{.State.ExitCode}} oom={{.State.OOMKilled}}' docs-oom
```
**Sample Output:**
```text
exit=137
137 oom=true
```

`OOMKilled=true` is the proof. Raise the limit or fix the memory use. `docker stats` shows current usage.

**Command:**
```bash
docker events --since 2m --until 0s --filter container=docs-oom --format '{{.Action}}'
```
**Sample Output:**
```text
create
attach
start
oom
die
```

---

## 4. A container that keeps restarting

**Command:**
```bash
docker run -d --name docs-loop --restart on-failure:3 alpine:3.20 \
  sh -c 'echo "config file missing" >&2; exit 1'
sleep 5
docker inspect -f 'status={{.State.Status}} exit={{.State.ExitCode}} restarts={{.RestartCount}}' docs-loop
docker logs docs-loop
```
**Sample Output** (after the container ID):
```text
status=exited exit=1 restarts=3
config file missing
config file missing
config file missing
config file missing
```

One first run plus three restarts. The log **keeps all attempts**, so the reason is there even while it loops. A restart policy does not **fix** anything.

To look inside an image whose container will not stay up, replace its command:

```bash
docker run --rm -it --entrypoint sh IMAGE
```

---

## 5. Port already in use

**Command:**
```bash
docker run -d --name docs-web1 -p 127.0.0.1:8095:80 nginx:alpine
docker run -d --name docs-web2 -p 127.0.0.1:8095:80 nginx:alpine
```
**Sample Output** (second command, shortened):
```text
docker: Error response from daemon: ... Bind for 127.0.0.1:8095 failed: port is already allocated
```

**Command** (who has it?):
```bash
docker ps --filter publish=8095 --format '{{.Names}} {{.Ports}}'
```
**Sample Output:**
```text
docs-web1 127.0.0.1:8095->80/tcp
```

The failed container still **exists**, in the `Created` state. Remove it before reusing its name. If no container owns the port, another program does: use `ss -ltnp` on Linux or `netstat -ano` on Windows.

---

## 6. The port is published, but nothing answers

**Command:**
```bash
docker run -d --name docs-lo -p 127.0.0.1:8096:80 alpine:3.20 \
  sh -c 'apk add -q busybox-extras; mkdir /w; echo hi > /w/index.html; httpd -f -p 127.0.0.1:80 -h /w'
sleep 6
curl -sS http://localhost:8096
```
**Sample Output** (after the container ID):
```text
curl: (56) Recv failure: Connection reset by peer
```

**Command:**
```bash
docker exec docs-lo netstat -ltn
```
**Sample Output:**
```text
Active Internet connections (only servers)
Proto Recv-Q Send-Q Local Address           Foreign Address         State       
tcp        0      0 127.0.0.1:80            0.0.0.0:*               LISTEN      
```

The server listens on the **container's own** `127.0.0.1`, which traffic from outside cannot reach. Make the program listen on `0.0.0.0`. To limit who can reach it, restrict the **publish** address instead (`-p 127.0.0.1:...`).

---

## 7. Containers cannot find each other

**Command:**
```bash
docker network create docs-net
docker run -d --name docs-n1 --network docs-net alpine:3.20 sleep 100
docker run --rm --network docs-net alpine:3.20 ping -c1 docs-n1
docker run --rm alpine:3.20 ping -c1 docs-n1
```
**Sample Output** (the two pings):
```text
PING docs-n1 (172.19.0.2): 56 data bytes
64 bytes from 172.19.0.2: seq=0 ttl=64 time=0.385 ms
...
ping: bad address 'docs-n1'
```

Names resolve only on a **user-defined** network that both containers share. The default `bridge` network has no name lookup (page [13](13-networking-basics.md)).

---

## 8. Image problems

**Command:**
```bash
docker pull alpine:no-such-tag
```
**Sample Output:**
```text
Error response from daemon: manifest for alpine:no-such-tag not found: manifest unknown: manifest unknown
```

| Message | Cause | Fix |
|---------|-------|-----|
| `manifest unknown` | The tag does not exist | Check the tag in the registry |
| `pull access denied` | Wrong name, or not logged in | Check the name; `docker login` |
| `toomanyrequests` | Registry rate limit | Log in, or use a mirror |
| `no matching manifest for linux/arm64` | No image for your CPU | Another tag, or `--platform` |
| `exec format error` | The image is for another CPU | Build for the right platform (page [41](41-docker-in-ci-cd.md)) |
| `no such file or directory` for a script that exists | Windows line endings, or a missing interpreter | Save with LF endings; check the `#!` line |

---

## 9. The disk is full

**Command:**
```bash
docker system df
```
**Sample Output** (your numbers will differ):
```text
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          16        4         4.607GB   2.653GB (57%)
Containers      14        6         1.803GB   8.446MB (0%)
Local Volumes   5         3         8.49GB    102B (0%)
Build Cache     12        0         2.582kB   2.582kB
```

Clean in this order, from safest to riskiest (page [14](14-cleaning-up.md)):

| Command | Removes | Risk |
|---------|---------|------|
| `docker builder prune` | Build cache | Slower next build |
| `docker image prune` | Untagged images | Low |
| `docker container prune` | Stopped containers | Their logs and files are lost |
| `docker image prune -a` | All unused images | Must pull or build again |
| `docker volume prune` | Unused anonymous volumes | **Data loss** |

Logs can also fill a disk. Limit them:

```bash
docker run -d --log-opt max-size=10m --log-opt max-file=3 nginx:alpine
```

---

## 10. Docker itself does not answer

| Message | Cause | Fix |
|---------|-------|-----|
| `Cannot connect to the Docker daemon` | The daemon is not running | Start Docker Desktop, or `sudo systemctl start docker` |
| `permission denied ... docker.sock` | Your user may not use the socket | Page [06](06-install-and-verify.md) |
| A `docker` subcommand is missing or fails to load | A broken CLI plugin link | `docker info` and check `/usr/libexec/docker/cli-plugins` |

---

## 11. Clean up

```bash
docker rm -f -v docs-t1 docs-t2 docs-t3 docs-t4 docs-oom docs-web1 docs-web2 docs-loop docs-lo docs-n1
docker network rm docs-net
```

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Exit code** | The number a program leaves when it ends |
| **OOM** | Out of memory |
| **Crash loop** | Start, fail, restart, again and again |
| **Daemon** | The background service that does Docker's work |

---

## 13. Try it yourself

1. Produce exit codes 1, 126, 127 and 137 on purpose.
2. Run the memory example with `--memory 50m`. Does it still end the same way?
3. Fix the server in section 6 so `curl` works.
4. Run `docker system df -v` and find your largest image.
5. **Clean up** as in section 11.

---

## 14. Quick recap

- Start with `docker ps -a`, then `docker logs`, then `docker inspect`.
- `137` needs a second check: **`OOMKilled`**.
- A service must listen on `0.0.0.0` inside its container.
- Container names resolve only on **user-defined** networks.
- Check `docker system df` before pruning, and be careful with **volumes**.

---

**Next:** [Cheat sheet](cheatsheet.md)
