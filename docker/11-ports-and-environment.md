# Ports and Environment Variables

> **Before this page:** you have finished page [10](10-images.md). You can run containers and manage images.
>
> **By the end of this page** you can reach a service in a container from your browser or `curl`, choose which host address and port to expose, and give a container its configuration through environment variables.

---

## 1. A web server nobody can reach

You start nginx and try to open it:

**Command:**
```bash
docker run -d --name web nginx
curl localhost:80
```
**Sample Output:**
```text
curl: (7) Failed to connect to localhost port 80 after 1 ms: Connection refused
```

The container is running. nginx is listening on port 80. Yet the connection is refused. Why?

Because of the **`net` namespace** from page 02. The container has its **own network**, with its own port 80. Port 80 **inside** the container is not port 80 on your machine. A container's ports are **private** until you **publish** them.

Clean up first:

```bash
docker rm -f web
```

---

## 2. The big idea: publishing a port

`-p HOST_PORT:CONTAINER_PORT` tells Docker:

> "Listen on this port on the **host**, and forward everything to that port in the **container**."

**Read the diagram from left to right.** The request enters the host on port 8080 and is forwarded to port 80 inside the container.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    C["Client<br/>browser or curl"] -- "request to<br/>host port 8080" --> H["Host<br/>Docker forwards<br/>8080 to 80"]
    H -- "forwarded to<br/>container port 80" --> N["Container<br/>nginx listens<br/>on port 80"]
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef h fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef n fill:#D5F5E3,stroke:#1E8449,color:#000
    class C c
    class H h
    class N n
```

**Command:**
```bash
docker run -d --name web -p 8080:80 nginx
curl -I localhost:8080
```
**Sample Output:**
```text
HTTP/1.1 200 OK
Server: nginx/1.31.11
Date: Wed, 16 Dec 2026 16:49:33 GMT
```

(Your version and date will differ.) It works. The syntax:

```text
-p  8080  :  80
    host     container
    port     port
```

> **Remember the order: host first, container second.** A common slip is to swap them.

Check the mapping at any time:

**Command:**
```bash
docker port web
docker ps --format 'table {{.Names}}\t{{.Ports}}'
```
**Sample Output:**
```text
80/tcp -> 0.0.0.0:8080
80/tcp -> [::]:8080
NAMES   PORTS
web     0.0.0.0:8080->80/tcp, [::]:8080->80/tcp
```

`0.0.0.0` means "on every network interface of the host". `[::]` is the same for IPv6.

---

## 3. The forms of `-p`

| Form | Meaning | Example |
|------|---------|---------|
| `-p 8080:80` | Host port 8080 to container port 80, on **all** interfaces | Public service |
| `-p 127.0.0.1:8080:80` | Only reachable from **this machine** | A local database or a development tool |
| `-p 80` | Container port 80 on a **random** host port | Avoid clashes |
| `-P` (capital) | Publish **every** port the image declares, on random host ports | Quick tests |
| `-p 5353:53/udp` | A **UDP** port. The default is TCP | DNS, some game and media servers |
| `-p 8080:80 -p 8443:443` | More than one mapping | A web server with HTTP and HTTPS |

### 3.1 Bind to localhost only

**Command:**
```bash
docker run -d --name local-only -p 127.0.0.1:8082:80 nginx
docker port local-only
```
**Sample Output:**
```text
80/tcp -> 127.0.0.1:8082
```

Other machines on your network **cannot** reach this port. For anything private (a database, an admin UI), always bind to `127.0.0.1`.

> **Security warning:** `-p 5432:5432` publishes the port on **all interfaces**. On a server with a public IP, anyone on the internet may reach your database. Docker adds its own firewall rules, so common firewall tools such as `ufw` may **not** block published ports. Bind to `127.0.0.1` unless the service must be public.

### 3.2 Random host ports with `-P`

**Command:**
```bash
docker run -d --name random -P nginx
docker port random
```
**Sample Output:**
```text
80/tcp -> 0.0.0.0:32768
80/tcp -> [::]:32768
```

Docker chose `32768`. Your port will differ. `-P` publishes the ports the image **declares** with `EXPOSE` (page 23).

### 3.3 UDP

**Command:**
```bash
docker run -d --name dns-test -p 5353:53/udp alpine sleep 30
docker port dns-test
```
**Sample Output:**
```text
53/udp -> 0.0.0.0:5353
53/udp -> [::]:5353
```

---

## 4. Port clashes

Only **one** thing on the host can listen on a given host port. Many containers can use the same **container** port, because each container has its own network namespace. Only the **host** side must be different.

**Command:**
```bash
docker run -d --name second -p 8080:80 nginx
```
**Sample Output:**
```text
docker: Error response from daemon: failed to set up container networking: driver failed programming external connectivity on endpoint second (281bfa4c9e7e1a9c7c71b11a2249cc75a82cc6a419ae44d6fc48f632f88a5255): Bind for 0.0.0.0:8080 failed: port is already allocated

Run 'docker run --help' for more information
```

`port is already allocated` means something already uses host port 8080. Here it is the `web` container. Choose a different **host** port:

**Command:**
```bash
docker run -d --name third -p 8081:80 nginx
docker ps --format 'table {{.Names}}\t{{.Ports}}'
```
**Sample Output:**
```text
NAMES        PORTS
third        0.0.0.0:8081->80/tcp, [::]:8081->80/tcp
random       0.0.0.0:32768->80/tcp, [::]:32768->80/tcp
local-only   127.0.0.1:8082->80/tcp
web          0.0.0.0:8080->80/tcp, [::]:8080->80/tcp
```

Four nginx containers, all on container port 80, each on a different host port. (The `dns-test` container is not listed, because its `sleep 30` has already ended.)

> A failed `docker run` can still leave a **Created** container named `second` behind. Remove it with `docker rm second`.

---

## 5. Why the container's own address does not work from outside

Each container also has an IP address on a Docker network (page 13). It is only reachable from the **host** and from other containers, not from other machines. Publishing a port is how you open a controlled doorway from the outside world.

| Where you connect from | What you use |
|------------------------|--------------|
| The host machine | `localhost:HOST_PORT` |
| Another machine on the network | `HOST_IP:HOST_PORT` |
| **Another container** | The container's **name** and the **container** port, with no `-p` needed (page 13) |

That last row matters: **containers talking to each other do not need published ports.**

---

## 6. Environment variables

Containers are meant to be **configured from outside**, so one image can run in development, test and production with different settings. The simplest tool is an **environment variable**.

### 6.1 `-e`: set a variable

**Command:**
```bash
docker run --rm -e GREETING=hello -e NAME=Asha alpine sh -c 'echo "$GREETING, $NAME"'
```
**Sample Output:**
```text
hello, Asha
```

The single quotes make the **container's** shell expand `$GREETING`. If you used double quotes, **your host shell** would try to expand it first, and it would be empty.

### 6.2 `-e` without a value: pass one from the host

**Command:**
```bash
export TOKEN=abc123
docker run --rm -e TOKEN alpine sh -c 'echo token=$TOKEN'
```
**Sample Output:**
```text
token=abc123
```

`-e TOKEN` (no `=`) copies the value of `TOKEN` from **your current shell**. This keeps secrets out of your command line and shell history.

### 6.3 `--env-file`: many variables from a file

Let's say we have this file `app.env`:

**Input file** (`app.env`):
```text
GREETING=hi
NAME=env-file
```

**Command:**
```bash
docker run --rm --env-file app.env alpine env
```
**Sample Output** (the lines of interest):
```text
HOSTNAME=b74c465ffc25
GREETING=hi
NAME=env-file
```

(The full output also has `PATH`, `HOME` and others. The container's hostname will differ.)

Rules of an env file: one `NAME=value` per line, no quotes needed, and lines starting with `#` are comments.

### 6.4 See a container's environment

**Command:**
```bash
docker inspect -f '{{json .Config.Env}}' web
```
**Sample Output:**
```text
["PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin","NGINX_VERSION=1.31.11","NJS_VERSION=1.0.2", ...]
```

Some variables came from the **image** (the nginx version). Variables you set with `-e` appear here as well.

| Method | Use it for |
|--------|-----------|
| `-e NAME=value` | One or two settings |
| `-e NAME` | A value that is already in your shell, such as a token |
| `--env-file FILE` | A set of settings for one environment (`dev.env`, `prod.env`) |
| Dockerfile `ENV` (page 21) | A **default** value baked into the image |

> **Do not put secrets in an image or commit `.env` files** with real passwords. Anyone who can read the image or the repository can read them. Page 35 covers safer ways.

### 6.5 Real examples

Many images are configured only through environment variables. For example, the official PostgreSQL image reads `POSTGRES_PASSWORD`:

```bash
docker run -d --name db -e POSTGRES_PASSWORD=change-me -p 127.0.0.1:5432:5432 postgres:16
```

The image's documentation page on Docker Hub lists the variables it understands. **Always read it** before using a new image. This command is shown for reference. It downloads about 150 MB, so it is not run in this series.

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Forgetting `-p` | `Connection refused` from the host | Add `-p HOST:CONTAINER` |
| Swapping the numbers: `-p 80:8080` for an app on port 80 | Connection reset or refused | Host first, container second |
| The app inside listens on `127.0.0.1` only | `-p` works but nothing answers | Make the app listen on `0.0.0.0` inside the container |
| Same host port twice | `port is already allocated` | Change the **host** side |
| `-p 5432:5432` on a public server | The database is open to the internet | `-p 127.0.0.1:5432:5432` |
| Double quotes around `$VAR` in `sh -c` | Your **host** expands it | Use single quotes |
| Secrets in `-e` on the command line | They appear in `ps` output and shell history | `-e NAME` from the environment, or secrets tools |
| A space in an env file: `NAME = value` | The name becomes `NAME ` | `NAME=value` |
| Expecting a variable change to reach a running container | It does not | Remove and `run` again with the new value |

---

## 8. Clean up

```bash
docker rm -f web local-only random dns-test third second
```

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Publish a port** | Make a container port reachable through a host port |
| **Host port** | The port on your machine (left side of `-p`) |
| **Container port** | The port inside the container (right side of `-p`) |
| **Bind address** | Which host interface listens (`0.0.0.0` is all, `127.0.0.1` is local only) |
| **Environment variable** | A named setting passed to a process |
| **Env file** | A text file of `NAME=value` lines used with `--env-file` |

---

## 10. Try it yourself

1. Run `docker run -d --name t1 -p 8080:80 nginx` and open `http://localhost:8080` with `curl`. Then `docker port t1`.
2. Start a second nginx on host port `8081`. Show that both answer.
3. Try to start a third on `8080`. Read the error and explain it in one sentence.
4. Start an nginx that is only reachable from your own machine, on port `8090`. How can you prove another machine could not reach it?
5. Create a file `config.env` with two variables. Run `docker run --rm --env-file config.env alpine env | sort`. Find your two lines.
6. Run `docker run --rm -e MSG="hello world" alpine sh -c 'echo "$MSG"'` and `docker run --rm -e MSG="hello world" alpine echo "$MSG"` (double quotes, no `sh -c`). Why does the second print an empty line?
7. **Clean up:** remove all your test containers.

---

## 11. Quick recap

- A container's ports are **private** until you publish them with **`-p HOST:CONTAINER`**.
- Use `127.0.0.1:HOST:CONTAINER` to keep a port local. Publishing on all interfaces can **expose a service to the internet**.
- Two containers can use the same container port. **Host** ports must be unique.
- Containers on the same network reach each other **by name**, with no `-p` (page 13).
- Configure containers with **`-e`**, **`-e NAME`** and **`--env-file`**. Do not bake secrets into images.

**Next page:** [12 Volumes and bind mounts](12-volumes-and-bind-mounts.md)
