# `EXPOSE`

> **Before this page:** you have read page [22](22-ARG.md). On page [11](11-ports-and-environment.md) you published ports with `-p` and `-P`.
>
> **By the end of this page** you can explain that `EXPOSE` is **documentation and not a firewall rule**, say exactly what it changes, use it with `-P`, and avoid the most common port mistakes.

---

## 1. What `EXPOSE` does

`EXPOSE` records **which port the application inside the container listens on**.

```dockerfile
EXPOSE 8000
```

That is all. It does **not** open the port, publish it to the host, or change the application. It is **metadata**: a note for people and for tools.

> **`EXPOSE` does not publish anything.** Only `docker run -p` (or `-P`) makes a port reachable from outside the container.

---

## 2. Proof: an exposed port is still unreachable

We need an application that listens on a port. A tiny web server from the Python image will do.

**Input file** (`www/index.html`):
```html
<h1>Hello from the web server</h1>
```

**Input file** (`Dockerfile`):
```dockerfile
FROM python:3.12-alpine
COPY www /www
EXPOSE 8000
CMD ["python", "-m", "http.server", "8000", "--directory", "/www"]
```

**Command:**
```bash
docker build -q -t docs-exp1 . > /dev/null
docker run -d --name web docs-exp1
curl -s --max-time 2 localhost:8000; echo "curl exit code: $?"
```
**Sample Output:**
```text
curl exit code: 7
```

Exit code 7 means "could not connect". The server is running, and the port is exposed in the image, yet the host cannot reach it. `docker ps` shows the exposed port, but with **no arrow** to a host port:

**Command:**
```bash
docker ps --filter name=web --format 'table {{.Names}}\t{{.Ports}}'
```
**Sample Output:**
```text
NAMES   PORTS
web     8000/tcp
```

Compare this with a published port from page 11, which reads `0.0.0.0:8080->80/tcp`. The arrow is what makes it reachable. `8000/tcp` alone means "known, not published".

**Read the diagram:** `EXPOSE` only labels the port. A separate `-p` opens the door.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    H["Host<br/>localhost:8000"] -. "no route<br/>without -p" .-> C["Container<br/>app listens on 8000<br/>EXPOSE 8000 is a label"]
    P["docker run -p 8000:8000"] --> H2["Host<br/>localhost:8000"]
    H2 --> C
    classDef host fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ctr fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef pub fill:#FDEBD0,stroke:#B9770E,color:#000
    class H,H2 host
    class C ctr
    class P pub
```

Clean up: `docker rm -f web`.

---

## 3. What `EXPOSE` is useful for

### 3.1 Documentation

Anyone who reads the Dockerfile, or runs `docker image inspect`, learns which port to publish:

**Command:**
```bash
docker image inspect docs-exp1 -f '{{.Config.ExposedPorts}}'
```
**Sample Output:**
```text
map[8000/tcp:{}]
```

### 3.2 `-P` (capital P): publish every exposed port

`docker run -P` publishes **all** ports that the image exposes, each on a **random** free host port.

**Command:**
```bash
docker run -d --name web -P docs-exp1
docker port web
```
**Sample Output:**
```text
8000/tcp -> 0.0.0.0:32768
8000/tcp -> [::]:32768
```

**Command:**
```bash
curl -s localhost:32768
```
**Sample Output:**
```text
<h1>Hello from the web server</h1>
```

Now the same with an image that has **no** `EXPOSE`:

**Input file** (`Dockerfile`):
```dockerfile
FROM python:3.12-alpine
COPY www /www
CMD ["python", "-m", "http.server", "8000", "--directory", "/www"]
```

**Command:**
```bash
docker build -q -t docs-exp2 . > /dev/null
docker run -d --name web2 -P docs-exp2
docker port web2
```
**Sample Output:**
```text
```

(Nothing printed: no ports were published.) With no `EXPOSE`, `-P` has nothing to publish. This is the only place where `EXPOSE` has an **effect**.

### 3.3 `-p` does not need `EXPOSE`

An explicit `-p` publishes **any** port, exposed or not:

**Command:**
```bash
docker run -d --name web3 -p 8085:8000 docs-exp2
curl -s localhost:8085
```
**Sample Output:**
```text
<h1>Hello from the web server</h1>
```

`docs-exp2` has no `EXPOSE`, and the published port works fine. So `EXPOSE` is **never required**. It is good practice, because it documents the image.

| You run | Needs `EXPOSE`? | Result |
|---------|-----------------|--------|
| `docker run -p 8085:8000 IMAGE` | No | Publishes 8000 on host port 8085 |
| `docker run -P IMAGE` | **Yes** | Publishes every exposed port on random host ports |
| `docker run IMAGE` | No | Nothing is published |

Clean up: `docker rm -f web web2 web3`.

### 3.4 Tools read it

Docker Compose, orchestration tools, reverse proxies and Docker Desktop often read the exposed ports to suggest or show a port. And `docker ps` shows them in the `PORTS` column even when unpublished.

---

## 4. Syntax

```dockerfile
EXPOSE 80                    # TCP is the default
EXPOSE 80/tcp
EXPOSE 53/udp
EXPOSE 80 443/tcp 53/udp     # several in one line
EXPOSE 9000-9002             # a range
EXPOSE $APP_PORT             # a variable (ENV or ARG) works
```

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
EXPOSE 80 443/tcp 53/udp
EXPOSE 9000-9002
```

**Command:**
```bash
docker build -q -t docs-exp3 . > /dev/null
docker image inspect docs-exp3 -f '{{json .Config.ExposedPorts}}' | tr ',' '\n'
```
**Sample Output:**
```text
{"443/tcp":{}
"53/udp":{}
"80/tcp":{}
"9000/tcp":{}
"9001/tcp":{}
"9002/tcp":{}}
```

A range is expanded into one entry per port. `docker ps` shows them in a compact form:

**Command:**
```bash
docker run -d --name many docs-exp3 sleep 30
docker ps --filter name=many --format '{{.Ports}}'
```
**Sample Output:**
```text
80/tcp, 443/tcp, 53/udp, 9000-9002/tcp
```

Clean up: `docker rm -f many`.

---

## 5. Problems `EXPOSE` cannot help with

### 5.1 The app listens on another port

`EXPOSE` is only a note. If it disagrees with the real port, nothing warns you.

**Command** (the image exposes 8000, but the app listens on 9999):
```bash
docker run -d --name web4 -p 8086:8000 docs-exp1 python -m http.server 9999 --directory /www
curl -s --max-time 2 localhost:8086; echo "curl exit code: $?"
```
**Sample Output:**
```text
curl exit code: 56
```

Exit code 56 is "connection reset". Docker forwarded the connection to port 8000, where nothing was listening.

### 5.2 The app listens only on `127.0.0.1`

Inside a container, `127.0.0.1` means **the container itself**. A published port connects from **outside**, so the app must listen on **`0.0.0.0`** (all interfaces).

**Command:**
```bash
docker run -d --name web5 -p 8087:8000 docs-exp1 python -m http.server 8000 --bind 127.0.0.1 --directory /www
curl -s --max-time 2 localhost:8087; echo "curl exit code: $?"
```
**Sample Output:**
```text
curl exit code: 56
```

The port is exposed and published, and the app is running. Yet it is unreachable, because it only accepts connections from **inside**. This is one of the most common reasons for "my published port does not work". Check the app's **bind address** setting: use `0.0.0.0`.

Clean up: `docker rm -f web4 web5`.

---

## 6. Real images use it

The official images all declare their port:

**Command:**
```bash
docker image inspect nginx:latest -f '{{.Config.ExposedPorts}}'
```
**Sample Output:**
```text
map[80/tcp:{}]
```

(That is why `docker ps` showed `80/tcp` for nginx on page 07.) Follow this convention in your own images: **put `EXPOSE` near the end, next to `CMD`**, as a statement of how the image is meant to be used.

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Believing `EXPOSE` opens the port | The host cannot connect | Use `-p HOST:CONTAINER` |
| `EXPOSE 80` but the app listens on 8080 | A wrong note, and `-P` publishes the wrong port | Keep it in sync with the app |
| The app binds to `127.0.0.1` | Published port gives `connection reset` | Bind to `0.0.0.0` |
| Using `EXPOSE` as a security measure | It offers none | Control access with `-p 127.0.0.1:...`, networks and firewalls |
| Expecting `-P` to publish unexposed ports | Nothing happens | Add `EXPOSE`, or use `-p` |
| Publishing the host port the same as another container's | `port is already allocated` | Choose another host port |
| Forgetting `/udp` for a UDP service | Published as TCP | `EXPOSE 53/udp` and `-p 53:53/udp` |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Expose** | Declare which port the app listens on. Documentation only |
| **Publish** | Make a container port reachable from the host with `-p` or `-P` |
| **`0.0.0.0`** | "Listen on all network interfaces" |
| **`127.0.0.1`** | "Only this machine (or this container)" |
| **Port range** | `9000-9002` means 9000, 9001 and 9002 |

---

## 9. Try it yourself

1. Build the web server image with and without `EXPOSE`. Run each with `-d` and look at `docker ps`. What is different in the `PORTS` column?
2. Run each with `-P`. Use `docker port` to see which one published a port.
3. Run the image with `EXPOSE` **without** any flag and try `curl localhost:8000`. What is the exit code?
4. Make the app bind to `127.0.0.1` only, publish the port with `-p`, and see the failure. Then fix it.
5. Add `EXPOSE 53/udp` to a Dockerfile and check `docker image inspect`.
6. **Clean up:** remove your containers and images.

---

## 10. Quick recap

- `EXPOSE PORT` is **metadata**. It does not publish or open anything.
- Only `docker run -p` publishes a port. **`-P` publishes every `EXPOSE`d port** on a random host port.
- `EXPOSE` is optional but good practice. It documents the image and shows up in `docker ps` and `docker inspect`.
- The app must listen on **`0.0.0.0`**, not `127.0.0.1`, or a published port will not work.
- `EXPOSE` offers **no security**.

**Next page:** [24 `USER`](24-USER.md)
