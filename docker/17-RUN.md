# `RUN`

> **Before this page:** you have read page [16](16-FROM.md) and know how to choose a base image.
>
> **By the end of this page** you can install software and prepare files inside an image with `RUN`, explain the **shell form** and the **exec form**, keep layers small by chaining commands, use heredocs and cache mounts, and read a failed build.

---

## 1. What `RUN` does

`RUN` executes a command **while the image is being built**, and saves the changes it makes as a **new layer**.

```dockerfile
FROM alpine:3.20
RUN apk add --no-cache curl
```

At build time Docker starts a temporary container from the layers so far, runs the command inside it, and stores the file changes as a layer. The temporary container is then thrown away.

| `RUN` is used for | Example |
|-------------------|---------|
| Installing packages | `RUN apk add --no-cache curl` |
| Creating users and folders | `RUN adduser -D appuser` |
| Compiling or installing app dependencies | `RUN pip install -r requirements.txt` |
| Changing permissions or links | `RUN ln -s /usr/bin/python3 /usr/bin/python` |
| Downloading and unpacking files | `RUN wget ... && tar ...` |

> **`RUN` is for build time. It does not run when a container starts.** To run something at start-up, use `CMD` or `ENTRYPOINT` (pages 25 and 26).

---

## 2. Two forms

`RUN` has two forms. The difference matters more than it looks.

### 2.1 Shell form: `RUN command`

```dockerfile
RUN echo "home is $HOME" && ls /
```

The command is run through a shell, as `/bin/sh -c "..."`. So everything a shell does works: `&&`, `|`, `>`, `$VARIABLES`, wildcards.

### 2.2 Exec form: `RUN ["executable", "arg1", "arg2"]`

```dockerfile
RUN ["echo", "home is $HOME"]
```

The program is started **directly, with no shell**. The list must be valid **JSON**: double quotes, commas, square brackets.

**Command** (all three forms in one Dockerfile):
```dockerfile
FROM alpine:3.20
RUN echo "shell form: home is $HOME"
RUN ["echo", "exec form: home is $HOME"]
RUN ["sh", "-c", "echo exec with sh: home is $HOME"]
```

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output** (only the lines that print):
```text
#5 0.485 shell form: home is /root
#6 0.475 exec form: home is $HOME
#7 0.457 exec with sh: home is /root
```

In the exec form, `$HOME` was **not expanded**, because no shell was there to do it. If you need variables, pipes or `&&`, use the **shell form**, or start a shell yourself in the exec form (the third line).

| | Shell form | Exec form |
|--|-----------|-----------|
| Syntax | `RUN command args` | `RUN ["command", "arg"]` |
| Needs a shell in the image | **Yes** (`/bin/sh`) | No |
| `$VARIABLE`, `&&`, pipes, `>` | Work | Do **not** work |
| Typical use for `RUN` | **Almost always** | Images with no shell |

For `RUN`, use the **shell form** in nearly every case. (The exec form matters much more for `CMD` and `ENTRYPOINT`, pages 25 and 26.)

---

## 3. Each `RUN` is a layer, and layers add up

Page 15 showed that every `RUN` adds a layer, and that files in lower layers stay in the image **even when a later layer deletes them**. Here is the effect, measured.

Both Dockerfiles install `curl` on Alpine.

**Input file** (`Dockerfile.a`, three separate `RUN` lines):
```dockerfile
FROM alpine:3.20
RUN apk update
RUN apk add curl
RUN rm -rf /var/cache/apk/*
```

**Input file** (`Dockerfile.b`, one `RUN`):
```dockerfile
FROM alpine:3.20
RUN apk add --no-cache curl
```

**Command:**
```bash
docker build -q -f Dockerfile.a -t run-a . > /dev/null
docker build -q -f Dockerfile.b -t run-b . > /dev/null
docker images --format 'table {{.Repository}}\t{{.Size}}' | grep -E "REPO|run-"
```
**Sample Output:**
```text
REPOSITORY          SIZE
run-b               13.1MB
run-a               15.5MB
```

Same software, but `run-a` is **2.4 MB bigger**. See why in the layers:

**Command:**
```bash
docker history run-a --format 'table {{.Size}}\t{{.CreatedBy}}' | cut -c1-70
docker history run-b --format 'table {{.Size}}\t{{.CreatedBy}}' | cut -c1-70
```
**Sample Output:**
```text
SIZE      CREATED BY
0B        RUN /bin/sh -c rm -rf /var/cache/apk/* # bui…
5.33MB    RUN /bin/sh -c apk add curl # buildkit
2.32MB    RUN /bin/sh -c apk update # buildkit
0B        CMD ["/bin/sh"]
7.81MB    ADD alpine-minirootfs-3.20.10-x86_64.tar.gz …
SIZE      CREATED BY
5.33MB    RUN /bin/sh -c apk add --no-cache curl # buildkit
0B        CMD ["/bin/sh"]
7.81MB    ADD alpine-minirootfs-3.20.10-x86_64.tar.gz …
```

In `run-a`, the `apk update` layer saved **2.32 MB** of package lists. The final `rm` did remove them, but the `rm` layer is only a note saying "these files are deleted". The files are **still stored** in the `apk update` layer below.

**Read the diagram:** a later layer can hide a file, but it cannot shrink an earlier layer.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    L3["Layer 3: rm cache files<br/>0 B, only hides them"] --> L2["Layer 2: apk add curl<br/>5.33 MB"]
    L2 --> L1["Layer 1: apk update<br/>2.32 MB of lists<br/>STILL STORED"]
    L1 --> B["Base: alpine<br/>7.81 MB"]
    classDef hide fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef lay fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef base fill:#FDEBD0,stroke:#B9770E,color:#000
    class L3 hide
    class L2,L1 lay
    class B base
```

> **The rule: clean up in the same `RUN` that makes the mess.** A file created in one `RUN` and deleted in a later `RUN` is **still in the image**.

---

## 4. Chaining commands with `&&`

Combine related steps into **one** `RUN`, joined with `&&`. Use a backslash `\` at the end of a line to continue it on the next line, to keep the file readable.

**Input file** (`Dockerfile.i`):
```dockerfile
FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*
```

**Input file** (`Dockerfile.j`, the naive version):
```dockerfile
FROM debian:bookworm-slim
RUN apt-get update
RUN apt-get install -y curl
```

**Command:**
```bash
docker build -q -f Dockerfile.i -t run-i . > /dev/null
docker build -q -f Dockerfile.j -t run-j . > /dev/null
docker images --format '{{.Repository}} {{.Size}}' | grep -E "run-[ij]"
```
**Sample Output:**
```text
run-i 89.3MB
run-j 110MB
```

The chained version is **21 MB smaller**. It also avoids a classic **cache bug**: if `apt-get update` is its own `RUN`, Docker caches it, and weeks later `apt-get install` uses a **stale** package list and can fail. Keeping `update` and `install` together makes the cache correct.

### 4.1 The package-manager patterns

| Base | Install pattern |
|------|-----------------|
| **Alpine** | `RUN apk add --no-cache PACKAGE ...` |
| **Debian / Ubuntu** | `RUN apt-get update && apt-get install -y --no-install-recommends PACKAGE ... && rm -rf /var/lib/apt/lists/*` |
| **Python** | `RUN pip install --no-cache-dir -r requirements.txt` |
| **Node** | `RUN npm ci --omit=dev` |

| Flag | Why |
|------|-----|
| `--no-cache` (apk) / removing `/var/lib/apt/lists/*` (apt) | Do not keep package lists |
| `-y` | Do not ask questions. A build cannot answer prompts |
| `--no-install-recommends` (apt) | Skip optional extra packages |
| `--no-cache-dir` (pip) | Do not keep the download cache |

### 4.2 A balance

Do **not** put every command into one giant line. Group commands that **belong together** (install and clean up) and that **change together**. Separate `RUN` lines for unrelated steps keep the cache useful: a change to one step does not rebuild the others.

---

## 5. Heredocs: multi-line scripts

With BuildKit (the default builder) you can write a multi-line script directly:

**Input file** (`Dockerfile.d`):
```dockerfile
FROM alpine:3.20
RUN <<EOF
set -e
echo "step one" > /report.txt
echo "step two" >> /report.txt
EOF
CMD ["cat", "/report.txt"]
```

**Command:**
```bash
docker build -q -t run-d . > /dev/null
docker run --rm run-d
```
**Sample Output:**
```text
step one
step two
```

All lines run as **one** `RUN`, so they make **one layer**, and you do not need `&&` and `\`. `set -e` makes the script stop at the first failing command.

---

## 6. When a `RUN` fails

If the command exits with a non-zero code, the **build stops**. Docker shows the failing step and its output.

**Input file** (`Dockerfile.e`):
```dockerfile
FROM alpine:3.20
RUN echo "before"
RUN ls /does-not-exist
RUN echo "after"
```

**Command:**
```bash
docker build --progress=plain --no-cache -f Dockerfile.e .
```
**Sample Output** (the end of the log):
```text
#6 ERROR: process "/bin/sh -c ls /does-not-exist" did not complete successfully: exit code: 1
------
 > [3/4] RUN ls /does-not-exist:
0.268 ls: /does-not-exist: No such file or directory
------
Dockerfile.e:3
--------------------
   1 |     FROM alpine:3.20
   2 |     RUN echo "before"
   3 | >>> RUN ls /does-not-exist
   4 |     RUN echo "after"
   5 |     
--------------------
ERROR: failed to solve: process "/bin/sh -c ls /does-not-exist" did not complete successfully: exit code: 1
```

How to read it:

1. The **first line** names the failing command and its **exit code** (`exit code: 1`).
2. The part between the dashes is that command's **output**: the real reason.
3. The box shows **where in the Dockerfile** it failed, with `>>>` on the line.

`echo "after"` never ran. Fix the failing line and build again. Steps before it are still **cached**.

### 6.1 A trap: pipes hide errors

In a pipeline, the shell reports the exit code of the **last** command only:

**Input file** (`Dockerfile.f`):
```dockerfile
FROM alpine:3.20
RUN false | cat
RUN echo "this still ran"
```

**Command:**
```bash
docker build --progress=plain --no-cache -f Dockerfile.f .
```
**Sample Output:**
```text
#6 [3/3] RUN echo "this still ran"
#6 0.280 this still ran
```

`false` failed, but `cat` succeeded, so the build **carried on**. For a download piped into something (`curl ... | sh`), a failed download can pass silently. Protect yourself with:

```dockerfile
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN curl -fsSL https://example.com/install.sh | bash
```

(`SHELL` is covered on page 30. With `-o pipefail`, any failing part of the pipeline fails the step. Also use `curl -f` so HTTP errors fail.)

---

## 7. Build cache and `RUN`

The cache decides whether a `RUN` is executed again. The key is the **text of the instruction** and the **layers below it**. Docker does **not** check whether the command would give a different result today.

| You write | Cache behaviour |
|-----------|-----------------|
| `RUN apk add --no-cache curl` | Reused as long as the line and layers above are unchanged. You will **not** get newer package versions automatically |
| `RUN git clone https://...` | Reused. A new commit upstream is **not** picked up |

To refresh deliberately: change the line, add `--no-cache` to the build, or use `--pull` to refresh the base image too.

```bash
docker build --no-cache --pull -t myimage .
```

---

## 8. Cache mounts: faster rebuilds without a bigger image

Package downloads are slow, and they disappear when a layer is rebuilt. A **cache mount** keeps a folder **outside** the image, between builds. The files are available to the command, but **not stored in the image**.

**Input file** (`Dockerfile.h`):
```dockerfile
FROM alpine:3.20
RUN --mount=type=cache,target=/var/cache/apk apk add curl
```

**Command:**
```bash
docker build -q -f Dockerfile.h -t run-h . > /dev/null
docker images run-h --format '{{.Repository}} {{.Size}}'
docker run --rm run-h curl --version | head -1
```
**Sample Output:**
```text
run-h 13.1MB
curl 8.14.1 (x86_64-alpine-linux-musl) libcurl/8.14.1 OpenSSL/3.3.7 zlib/1.3.2 brotli/1.1.0 zstd/1.5.6 c-ares/1.33.1 libidn2/2.3.7 libpsl/0.21.5 nghttp2/1.62.1
```

The image is the same size (13.1 MB) as `run-b`, but later builds reuse the downloaded packages. Cache mounts matter most for `pip`, `npm`, `apt` and `go build` in projects with many dependencies:

```dockerfile
RUN --mount=type=cache,target=/root/.cache/pip pip install -r requirements.txt
```

There is also `RUN --mount=type=secret,id=NAME ...`, which makes a secret available **only during that command**, without leaving it in the image. Page 35 uses it.

---

## 9. Build time is not run time

Common confusion: `RUN` happens **once, at build**. Page 15, section 8 showed this with timestamps. So:

| Do this in `RUN` | Do **not** do this in `RUN` |
|------------------|------------------------------|
| Install packages | Start a server (`RUN nginx &` is lost when the step ends) |
| Compile code | Run a database and expect it to be running later |
| Create files and folders | Expect a variable from `docker run -e` (it does not exist yet at build time) |

Nothing started in a `RUN` keeps running into the next step or into the container. Only **file changes** are saved.

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `apt-get update` in its own `RUN` | A stale cache, and `install` can fail later | Chain: `apt-get update && apt-get install ...` |
| Deleting files in a **later** `RUN` | They stay in the image | Delete in the **same** `RUN` |
| Forgetting `-y` | The build hangs or fails waiting for input | Add `-y` |
| `RUN cd /app` then `RUN ls` | The `cd` is **lost** after the step. Each `RUN` starts in the same directory | Use `WORKDIR` (page 20) |
| Using `$VAR` in the exec form | It is not expanded | Use the shell form |
| `curl ... \| sh` without `pipefail` | A failed download passes | `SHELL [... "-o","pipefail" ...]` and `curl -f` |
| One giant unreadable `RUN` | Hard to maintain | Chain only related commands, and use `\` and heredocs |
| Installing build tools and keeping them | A bigger, less secure image | Use a **multi-stage build** (page 34) |
| Putting a secret in `RUN` (`RUN login --password=...`) | The secret stays in the image history | Use `--mount=type=secret` (page 35) |
| `RUN apt-get upgrade` | Not repeatable, and slow | Pin a base image and rebuild regularly instead |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Shell form** | `RUN command` (run through `/bin/sh -c`) |
| **Exec form** | `RUN ["cmd","arg"]` (JSON list, no shell) |
| **Chaining** | Joining commands with `&&` to make one layer |
| **Heredoc** | A multi-line script written between `<<EOF` and `EOF` |
| **Cache mount** | A folder that is kept between builds, outside the image |
| **pipefail** | A shell option that makes a pipeline fail if **any** part fails |
| **Exit code** | `0` is success. Anything else stops the build |

---

## 12. Try it yourself

1. Build the two `curl` images from section 3 and compare their sizes. Use `docker history` to find where the extra megabytes are.
2. Write the **Debian** version of installing `curl` with one clean `RUN`. Build it and check the size against a version with two separate `RUN` lines.
3. Create a Dockerfile with `RUN ["echo", "$HOME"]` and `RUN echo $HOME`. Build with `--progress=plain` and compare the output.
4. Write a heredoc `RUN` that creates three files. Run the container and list them.
5. Make a build fail on purpose (`RUN exit 3`). Read the error. What exit code does it show?
6. Show that `RUN cd /tmp` does not change the directory of the next `RUN` (use `RUN pwd` after it).
7. Show that `RUN false | cat` does **not** stop a build, and then fix it with `pipefail`.
8. **Clean up:** remove your test images.

---

## 13. Quick recap

- `RUN` executes a command **at build time** and saves the changes as a **layer**.
- **Shell form** (`RUN cmd`) is the normal choice. The **exec form** has no shell, so no `$VAR`, `&&` or pipes.
- A file deleted in a **later** layer still takes space. **Create and clean in the same `RUN`**.
- Chain related commands with `&&`. Keep `apt-get update` and `install` together.
- A failing command stops the build. Read the exit code, the output and the `>>>` line.
- **Pipes hide errors** unless you set `pipefail`.
- **Cache mounts** speed up rebuilds without growing the image. Never put secrets in a plain `RUN`.

**Next page:** [18 `COPY`](18-COPY.md)
