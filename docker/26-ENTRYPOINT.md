# `ENTRYPOINT`

> **Before this page:** you have read page [25](25-CMD.md) and know how `CMD` works.
>
> **By the end of this page** you can turn an image into a command-line tool, combine `ENTRYPOINT` and `CMD`, replace the entrypoint at run time, write a start-up script that ends with `exec`, and read the table that decides the final command.

---

## 1. What `ENTRYPOINT` does

`ENTRYPOINT` sets the **program the container always runs**. `CMD` is a **default** you can replace. `ENTRYPOINT` is the **fixed part** that stays unless you deliberately override it.

```dockerfile
ENTRYPOINT ["executable", "arg1"]     # exec form (preferred)
ENTRYPOINT command arg1               # shell form
```

Anything you put after the image name in `docker run` is **appended** to the entrypoint as arguments, instead of replacing it.

| | `CMD` | `ENTRYPOINT` |
|--|-------|--------------|
| `docker run IMAGE x y` | **Replaces** the `CMD` with `x y` | **Appends** `x y` as arguments |
| Think of it as | "the default command" | "the program this image **is**" |

---

## 2. `ENTRYPOINT` and `CMD` together

The most useful pattern: `ENTRYPOINT` is the **program**, and `CMD` is its **default arguments**.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENTRYPOINT ["echo", "entrypoint says:"]
CMD ["default argument"]
```

**Command:**
```bash
docker build -q -t docs-ep1 . > /dev/null
docker run --rm docs-ep1
docker run --rm docs-ep1 "my own argument"
docker run --rm docs-ep1 one two three
```
**Sample Output:**
```text
entrypoint says: default argument
entrypoint says: my own argument
entrypoint says: one two three
```

**Command:**
```bash
docker image inspect docs-ep1 -f 'entrypoint={{json .Config.Entrypoint}} cmd={{json .Config.Cmd}}'
```
**Sample Output:**
```text
entrypoint=["echo","entrypoint says:"] cmd=["default argument"]
```

**Read the diagram:** Docker **glues the two lists together**: first the entrypoint, then either the image's `CMD` or whatever you typed.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    C["CMD default<br/>default argument"] -- "used if you give<br/>no arguments" --> A["Arguments"]
    R["docker run IMAGE<br/>my own argument"] -- "replaces CMD" --> A
    E["ENTRYPOINT<br/>echo entrypoint says:"] -- "1st part" --> F["Final command"]
    A -- "2nd part" --> F
    classDef e fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef c fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef r fill:#D5F5E3,stroke:#1E8449,color:#000
    class E,F,A e
    class C c
    class R r
```

---

## 3. The combination table

This table answers "what will run?" for every combination. The image we test has `ENTRYPOINT ["echo", "E"]` and `CMD ["C"]`.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENTRYPOINT ["echo", "E"]
CMD ["C"]
```

**Command:**
```bash
docker run --rm docs-ep8
docker run --rm docs-ep8 X
docker run --rm --entrypoint echo docs-ep8
docker run --rm --entrypoint echo docs-ep8 X
```
**Sample Output:**
```text
E C
E X

X
```

(The third result is an **empty line**.)

| Command | Entrypoint used | Arguments used | What ran |
|---------|-----------------|----------------|----------|
| `docker run IMAGE` | `echo E` | the image's `CMD` (`C`) | `echo E C` |
| `docker run IMAGE X` | `echo E` | `X` (replaces `CMD`) | `echo E X` |
| `docker run --entrypoint echo IMAGE` | `echo` | **nothing**: `CMD` is **cleared** when you override the entrypoint | `echo` (an empty line) |
| `docker run --entrypoint echo IMAGE X` | `echo` | `X` | `echo X` |

The third row is a surprise worth remembering: **`--entrypoint` also discards the image's `CMD`**.

The general rules, for both instructions together:

| If the Dockerfile has... | The container runs... |
|--------------------------|----------------------|
| Neither | Nothing (the base image's, or an error) |
| `CMD` only | `CMD` |
| `ENTRYPOINT` only | `ENTRYPOINT` |
| Both | `ENTRYPOINT` followed by `CMD` |

And at run time: extra words **replace `CMD`** and are **appended after `ENTRYPOINT`**.

---

## 4. A tool image

`ENTRYPOINT` is perfect for packaging a **command-line tool** so the container behaves like the tool.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN apk add --no-cache curl
ENTRYPOINT ["curl"]
```

**Command:**
```bash
docker build -q -t docs-ep3 . > /dev/null
docker run --rm docs-ep3 --version | head -1 | cut -c1-40
docker run --rm docs-ep3 -s -o /dev/null -w "%{http_code}\n" https://example.com
```
**Sample Output:**
```text
curl 8.14.1 (x86_64-alpine-linux-musl) l
200
```

`docker run docs-ep3 --version` is just `curl --version`. Everything after the image name becomes **curl's arguments**. Images such as `hashicorp/terraform`, `amazon/aws-cli` and `alpine/helm` are built this way, which is why you can write `docker run hashicorp/terraform plan`.

---

## 5. Exec form versus shell form

As with `CMD`, the **exec form** is almost always right. The shell form of `ENTRYPOINT` has a nasty side effect: it **ignores all arguments**.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENTRYPOINT echo "shell form entrypoint"
CMD ["ignored"]
```

**Command:**
```bash
docker build -q -t docs-ep4 . > /dev/null
docker run --rm docs-ep4
docker run --rm docs-ep4 extra args here
docker image inspect docs-ep4 -f '{{json .Config.Entrypoint}}'
```
**Sample Output:**
```text
shell form entrypoint
shell form entrypoint
["/bin/sh","-c","echo \"shell form entrypoint\""]
```

Neither the `CMD` (`ignored`) nor `extra args here` reached the program. The entrypoint became `/bin/sh -c "echo ..."`, and the words that follow were passed to the **shell**, not to `echo`. The shell is also **PID 1**, with the signal problems from page 25.

> **Always write `ENTRYPOINT` in the exec form.**

---

## 6. The most common real use: a start-up script

Many images need to do a little work **before** the real program starts: read environment variables, write a config file, wait for a database, fix permissions. The standard pattern is an **entrypoint script** that ends by **handing over** to the real command with `exec "$@"`.

**Input file** (`entrypoint.sh`):
```sh
#!/bin/sh
set -e
echo "[entrypoint] preparing: APP_ENV=${APP_ENV:-development}"
mkdir -p /tmp/work
echo "[entrypoint] now starting: $*"
exec "$@"
```

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
ENTRYPOINT ["entrypoint.sh"]
CMD ["sh", "-c", "echo hello from the app; echo my PID is $$"]
```

**Command:**
```bash
chmod +x entrypoint.sh
docker build -q -t docs-ep5 . > /dev/null
docker run --rm docs-ep5
docker run --rm -e APP_ENV=production docs-ep5
docker run --rm docs-ep5 whoami
```
**Sample Output:**
```text
[entrypoint] preparing: APP_ENV=development
[entrypoint] now starting: sh -c echo hello from the app; echo my PID is $$
hello from the app
my PID is 1
[entrypoint] preparing: APP_ENV=production
[entrypoint] now starting: sh -c echo hello from the app; echo my PID is $$
hello from the app
my PID is 1
[entrypoint] preparing: APP_ENV=development
[entrypoint] now starting: whoami
root
```

How it works:

1. Docker runs `entrypoint.sh` with the `CMD` (or your command) as its arguments: `"$@"`.
2. The script does its preparation.
3. `exec "$@"` **replaces the script with the real command**. The real program becomes PID 1 (`my PID is 1`).
4. `docker run IMAGE whoami` still works: the script prepares, then runs `whoami`.

### 6.1 Why `exec` matters

What if the script **forgets** `exec` and just runs `"$@"`?

**Input file** (`entrypoint-noexec.sh`): the same script, with the last line changed to:
```sh
"$@"
```

We run a long-running app (the signal-handling script from page 25) through each version, and stop it:

**Sample Output** (`ps` and `docker stop` for each version):
```text
-- with exec
PID   COMMAND
    1 {app.sh} /bin/sh /app.sh
stop took: 0.6 s    exit=0

-- without exec
PID   COMMAND
    1 {entrypoint.sh} /bin/sh /usr/local/bin/entrypoint.sh /app.sh
    8 {app.sh} /bin/sh /app.sh
stop took: 10.1 s   exit=137
```

Without `exec`, the **script stays as PID 1** and the app is its child. The app never receives SIGTERM, and Docker kills it after 10 seconds.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    subgraph W["With exec"]
      direction TB
      A1["entrypoint.sh<br/>becomes the app"] --> A2["App is PID 1<br/>gets SIGTERM"]
    end
    subgraph N["Without exec"]
      direction TB
      B1["entrypoint.sh<br/>stays PID 1"] --> B2["App is a child<br/>never hears SIGTERM"]
    end
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class A1,A2 ok
    class B1,B2 bad
```

The official images follow this pattern. Look at nginx:

**Command:**
```bash
docker image inspect nginx:latest -f 'entrypoint={{json .Config.Entrypoint}} cmd={{json .Config.Cmd}}'
```
**Sample Output:**
```text
entrypoint=["/docker-entrypoint.sh"] cmd=["nginx","-g","daemon off;"]
```

`/docker-entrypoint.sh` prepares nginx (for example, it processes config templates from environment variables), then runs `exec "$@"` with the `CMD`.

---

## 7. Overriding the entrypoint

`docker run --entrypoint` replaces the **program**. This is how you get a **shell inside an image whose entrypoint is a tool**:

**Command:**
```bash
docker run --rm --entrypoint cat docs-ep1 /etc/alpine-release
docker run --rm --entrypoint sh docs-ep1 -c 'echo replaced entrypoint; id -u'
```
**Sample Output:**
```text
3.20.10
replaced entrypoint
0
```

You will use this a lot when **debugging**: `docker run -it --entrypoint sh IMAGE` lets you look around inside an image, whatever its normal entrypoint does. (With `docker run`, you cannot just add `sh`, because it would be passed as an argument **to** the entrypoint.)

Note the `--entrypoint` takes only **the program**. Arguments follow the image name.

---

## 8. Which one should I use?

| You are building... | Use |
|---------------------|-----|
| An application that normally starts one way | `CMD` (simple) |
| A command-line tool image (`terraform`, `aws`, `curl`) | `ENTRYPOINT ["tool"]`, with a `CMD` for a default such as `--help` |
| An image that needs preparation before starting | `ENTRYPOINT ["entrypoint.sh"]` with `exec "$@"`, and the real command in `CMD` |
| An image people may want to run **other commands** in (`bash`, `ls`) | Prefer `CMD`, or an entrypoint script that passes through unknown commands |

A very common combination in application images:

```dockerfile
COPY docker-entrypoint.sh /usr/local/bin/
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["python", "app.py"]
```

A good entrypoint script lets other commands through: if the first argument is not the app's own command, simply `exec "$@"`. Then `docker run IMAGE bash` still gives a shell.

---

## 9. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Shell form `ENTRYPOINT command` | Arguments are ignored. A shell is PID 1 | Exec form |
| An entrypoint script without `exec "$@"` | The app is not PID 1, and the stop takes 10 s then exit 137 | End with `exec "$@"` |
| Forgetting `chmod +x` on the script | `permission denied` when the container starts | `COPY --chmod=755`, or `chmod +x` |
| Windows line endings in the script | `exec ... no such file or directory` | Save with LF endings |
| `#!/bin/bash` on Alpine | `not found` | Use `#!/bin/sh`, or install bash |
| `docker run IMAGE bash` with a tool entrypoint | `bash` is passed to the tool as an argument | `--entrypoint bash` |
| `--entrypoint` and expecting `CMD` to still apply | `CMD` is cleared | Pass arguments yourself |
| Putting a long-lived program in `CMD` and prep steps in `RUN` | The prep happens at **build**, not at start | Prep in an entrypoint script |
| `ENTRYPOINT` and `CMD` both in shell form | Two shells, no argument passing | Both in exec form |
| Putting secrets in the entrypoint script | Stored in the image | Read them from the environment at start |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Entrypoint** | The fixed program a container runs |
| **Default arguments** | `CMD` when it is used together with `ENTRYPOINT` |
| **`exec "$@"`** | Replace the shell script with the command given as arguments |
| **`"$@"`** | All the arguments passed to a script, kept separate |
| **Wrapper script** | A script that prepares things and then starts the real program |
| **Override** | Replacing an image's setting at `docker run` |

---

## 11. Try it yourself

1. Build the `ENTRYPOINT ["echo","E"]` / `CMD ["C"]` image. Run it with no arguments, with `X`, and with `--entrypoint echo`. Fill in the table from section 3 yourself.
2. Turn `curl` (or `wget`, or `ls`) into a tool image with `ENTRYPOINT`. Run it with different arguments.
3. Write the shell-form version and see which arguments are ignored.
4. Write `entrypoint.sh` that prints a message and then runs `exec "$@"`. Run it with the default `CMD`, and with `docker run IMAGE whoami`.
5. Remove the `exec` and use `docker top` or `ps` to see the difference in PID 1. Time `docker stop`.
6. Use `--entrypoint sh` to look inside an image built with a tool entrypoint.
7. Look at `docker image inspect` for `nginx` or `postgres`. Which entrypoint do they use?
8. **Clean up:** remove your test images.

---

## 12. Quick recap

- `ENTRYPOINT` is the **fixed program**. `docker run IMAGE args` **appends** `args` to it. `CMD` is only a **default**, replaced by those args.
- The best pattern: **`ENTRYPOINT ["program"]` plus `CMD ["default args"]`**, both in **exec form**.
- `docker run --entrypoint X` replaces the entrypoint, and also **clears `CMD`**.
- A start-up script should finish with **`exec "$@"`**, so the real program is PID 1 and receives signals.
- Use `--entrypoint sh` to debug an image.
- Never use the shell form for `ENTRYPOINT`.

**Next page:** [27 `HEALTHCHECK`](27-HEALTHCHECK.md)
