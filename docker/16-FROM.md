# `FROM`

> **Before this page:** you have read page [15](15-how-an-image-is-built.md) and built your first image.
>
> **By the end of this page** you can choose a base image for your application, explain what `scratch` is, name the main trade-offs between Alpine, Debian, Ubuntu and "slim" images, and use `FROM ... AS` and `ARG` with `FROM`.

---

## 1. What `FROM` does

Every Dockerfile starts with `FROM`. It names the **base image**: the image your new image is built **on top of**. All the base image's layers become the bottom of your image, and your instructions add layers above.

```dockerfile
FROM alpine:3.20
```

It is the **most important choice** in a Dockerfile, because the base decides:

| What the base decides | Why it matters |
|-----------------------|----------------|
| **Size** | A 8 MB base or a 120 MB base starts every image you build |
| **Which tools exist** | A shell, a package manager, `curl`, `bash` |
| **Which libraries exist** | `glibc` or `musl` (section 4) |
| **Security** | More software means more known vulnerabilities to patch |
| **Support** | Who updates it, and for how long |

---

## 2. Syntax

```dockerfile
FROM [--platform=PLATFORM] IMAGE[:TAG | @DIGEST] [AS NAME]
```

| Part | Meaning | Example |
|------|---------|---------|
| `IMAGE` | A base image name (page 10) | `alpine`, `python`, `ghcr.io/org/base` |
| `:TAG` | A version. Without it you get `latest` | `alpine:3.20` |
| `@DIGEST` | The exact content, never changes | `alpine@sha256:d9e853...` |
| `AS NAME` | Names this stage, for multi-stage builds | `FROM golang:1.23 AS builder` |
| `--platform` | Pull the image for a specific CPU and OS | `--platform=linux/arm64` |

Rules:

- `FROM` must be the **first** instruction. The only things allowed before it are comments and `ARG` (section 7).
- A Dockerfile may have **more than one** `FROM`. Each starts a **new stage** (section 6).
- Docker downloads the base image during the build if you do not already have it.

---

## 3. Choosing a base image: the common families

Docker Hub's **official images** are the usual starting point. For the same job, the size can be very different. These are real sizes measured for this page:

```bash
docker images --format 'table {{.Repository}}:{{.Tag}}\t{{.Size}}'
```
**Sample Output** (only the images discussed here):
```text
REPOSITORY:TAG                   SIZE
python:3.12-alpine               49MB
ubuntu:24.04                     78.2MB
python:3.12-slim                 119MB
debian:bookworm-slim             74.9MB
alpine:3.20                      7.81MB
```

**Read the diagram:** from most minimal on the left to most complete on the right. Moving right gives you more ready-made tools and more compatibility, and costs size and attack surface.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    S["scratch<br/>empty<br/>0 MB"] --> A["alpine<br/>about 8 MB<br/>musl and apk"]
    A --> D["debian slim<br/>about 75 MB<br/>glibc and apt"]
    D --> U["ubuntu<br/>about 78 MB<br/>glibc and apt"]
    U --> F["full images<br/>hundreds of MB<br/>many tools"]
    classDef min fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef mid fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef big fill:#FDEBD0,stroke:#B9770E,color:#000
    class S,A min
    class D,U mid
    class F big
```

### 3.1 Check what you are getting

Each family has its own operating system, shell and package manager:

**Command:**
```bash
for i in alpine:3.20 debian:bookworm-slim ubuntu:24.04; do
  echo "-- $i"
  docker run --rm $i sh -c '. /etc/os-release; echo $PRETTY_NAME'
done
```
**Sample Output:**
```text
-- alpine:3.20
Alpine Linux v3.20
-- debian:bookworm-slim
Debian GNU/Linux 12 (bookworm)
-- ubuntu:24.04
Ubuntu 24.04.5 LTS
```

**Command:**
```bash
docker run --rm alpine:3.20 sh -c 'which apk apt-get bash 2>&1'
docker run --rm debian:bookworm-slim sh -c 'which apt-get apk bash 2>&1'
```
**Sample Output:**
```text
/sbin/apk
/usr/bin/apt-get
/usr/bin/bash
```

| Base | Package manager | Shell | Notes |
|------|-----------------|-------|-------|
| **Alpine** | `apk` | `sh` (BusyBox), **no `bash`** | Tiny. Uses **musl** libc |
| **Debian slim** | `apt-get` | `bash` | Uses **glibc**. Very widely compatible |
| **Ubuntu** | `apt-get` | `bash` | Familiar to many people. Good docs |

So on Alpine, `RUN apt-get install ...` fails (there is no `apt-get`), and `RUN apk add ...` is the correct form. A script that starts with `#!/bin/bash` will not run on Alpine unless you install `bash`.

---

## 4. musl and glibc: why Alpine can surprise you

A program needs a **C library** to talk to the kernel. Two are common:

| C library | Used by | Notes |
|-----------|---------|-------|
| **glibc** | Debian, Ubuntu, Red Hat, most Linux | The standard. Most pre-built software expects it |
| **musl** | Alpine | Smaller, but **behaves differently** in some cases |

You can see it in the image:

**Command:**
```bash
docker run --rm alpine:3.20 sh -c 'ls /lib/ld-musl* /lib/*/ld-linux* 2>&1 | head -3'
```
**Sample Output:**
```text
ls: /lib/*/ld-linux*: No such file or directory
/lib/ld-musl-x86_64.so.1
```

Alpine has the **musl** loader and no glibc loader. A binary built for glibc may not start. Typical places where this causes trouble:

- Some **pre-built Python packages** (wheels) are built for glibc, so on Alpine `pip install` may compile them from source, which is slow and needs a compiler.
- Some **precompiled binaries** (for example from a vendor's download page) do not run at all.
- Subtle differences in DNS and locale handling.

> **Rule of thumb:** Alpine is excellent for small, simple tools and for Go or static programs. For Python, Node.js or Java applications with many native dependencies, a **Debian slim** image is often **less work and fewer surprises**.

---

## 5. Language images and the variants

Language runtimes publish their own official images, and each version comes in **variants**. `python` is a good example:

**Command:**
```bash
docker run --rm python:3.12-slim python --version
docker run --rm python:3.12-alpine python --version
```
**Sample Output:**
```text
Python 3.12.16
Python 3.12.16
```

Same Python, different base:

| Tag | Based on | Real size | Use for |
|-----|----------|-----------|---------|
| `python:3.12` | Debian (full) | Large (hundreds of MB) | Builds that need many system libraries and compilers |
| `python:3.12-slim` | Debian slim | 119 MB | **A good default** for applications |
| `python:3.12-alpine` | Alpine | 49 MB | Small images, if your dependencies work on musl |

The same pattern exists for `node`, `golang`, `openjdk`, `nginx` and others. Always read the **"Supported tags"** section on the image's Docker Hub page.

### 5.1 How specific should the tag be?

| Tag | Moves when... | Use for |
|-----|---------------|---------|
| `python` (`latest`) | A new major release appears. **Can break your build** | Never in a real Dockerfile |
| `python:3.12-slim` | A new patch release of 3.12 appears | A good balance |
| `python:3.12.8-slim` | Only when the image is rebuilt on a newer base OS | Strong reproducibility |
| `python:3.12-slim@sha256:...` | **Never** | Strictest reproducibility. You must update it yourself |

**Pin at least the version.** `FROM python` today and `FROM python` next year are different images. A "pinned" base means your build gives the **same** result next month. Remember to update the pin on purpose, to receive security fixes.

---

## 6. `scratch`: an image with nothing in it

`scratch` is not a real image. It is a reserved name that means **an empty filesystem**. Use it for programs that need **no operating system files**, such as a fully **static** binary (typical for Go and Rust).

Let's build one. We need a program with no dependencies:

**Input file** (`hello.c`):
```c
#include <stdio.h>
int main(void) { printf("Hello from an image with nothing else in it\n"); return 0; }
```

**Command** (compile it as a static binary):
```bash
gcc -static -o hello hello.c
ls -l hello | awk '{print $5, $9}'
```
**Sample Output:**
```text
900320 hello
```

**Input file** (`Dockerfile`):
```dockerfile
FROM scratch
COPY hello /hello
CMD ["/hello"]
```

**Command:**
```bash
docker build -t hello-scratch:1 .
docker run --rm hello-scratch:1
docker images hello-scratch
```
**Sample Output:**
```text
Hello from an image with nothing else in it
REPOSITORY      TAG       IMAGE ID       CREATED        SIZE
hello-scratch   1         b23e191c8c91   1 second ago   900kB
```

The whole image is **900 kB**: only our program. There is no shell, no package manager and no `ls`:

**Command:**
```bash
docker run --rm hello-scratch:1 ls
docker run --rm hello-scratch:1 /bin/sh
```
**Sample Output:**
```text
docker: Error response from daemon: failed to create task for container: failed to create shim task: OCI runtime create failed: runc create failed: unable to start container process: error during container init: exec: "ls": executable file not found in $PATH: unknown

docker: Error response from daemon: failed to create task for container: failed to create shim task: OCI runtime create failed: runc create failed: unable to start container process: error during container init: exec: "/bin/sh": stat /bin/sh: no such file or directory: unknown
```

| Good side of `scratch` | Cost |
|------------------------|------|
| Smallest possible image | Nothing to debug with. `docker exec ... sh` does not work |
| Almost nothing to attack | No CA certificates and no time zone data unless you copy them in |
| Very fast to pull | Only static binaries work |

In practice, many teams use **distroless** images (Google) or the **`-slim`** images as a middle ground. Page 35 covers this.

---

## 7. Multiple `FROM` lines: stages

A Dockerfile can have several `FROM` lines. Each starts a new **stage**. You can give a stage a name with `AS`, and later copy files **from** it.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20 AS builder
RUN echo built > /out.txt

FROM alpine:3.20
COPY --from=builder /out.txt /out.txt
CMD ["cat","/out.txt"]
```

**Command:**
```bash
docker build --progress=plain -t docs-multi .
docker run --rm docs-multi
```
**Sample Output** (the step lines, shortened):
```text
#4 [builder 1/2] FROM docker.io/library/alpine:3.20
#5 [builder 2/2] RUN echo built > /out.txt
#6 [stage-1 2/2] COPY --from=builder /out.txt /out.txt
built
```

Only the **last stage** becomes the final image. The `builder` stage is thrown away, except for what you copied from it. This is how you compile with a big toolchain and ship a small image. Page 34 explains multi-stage builds in full.

---

## 8. `ARG` before `FROM`

The only instruction allowed before `FROM` is `ARG`. It lets you choose the base version **at build time**.

**Input file** (`Dockerfile`):
```dockerfile
ARG ALPINE_VERSION=3.20
FROM alpine:${ALPINE_VERSION}
RUN cat /etc/alpine-release
```

**Command:**
```bash
docker build --progress=plain --no-cache .
docker build --progress=plain --no-cache --build-arg ALPINE_VERSION=3.19 .
```
**Sample Output** (the `FROM` lines):
```text
#2 [internal] load metadata for docker.io/library/alpine:3.20
#4 [1/2] FROM docker.io/library/alpine:3.20

#2 [internal] load metadata for docker.io/library/alpine:3.19
#4 [1/2] FROM docker.io/library/alpine:3.19@sha256:6baf43584bcb78f2e5847d1de515f23499913ac9f12bdf834811a3145eb11ca1
```

The second build used Alpine 3.19, with no change to the file. An `ARG` used in `FROM` is **not available after `FROM`**. If you need the value inside the stage, declare `ARG ALPINE_VERSION` again after `FROM` (page 22).

---

## 9. `--platform`: which CPU

An image is built for **one** operating system and CPU type (page 05). On an Intel machine the default is `linux/amd64`. On an Apple silicon Mac or an AWS Graviton server it is `linux/arm64`.

**Command:**
```bash
docker image inspect python:3.12-slim --format '{{.Os}}/{{.Architecture}}'
```
**Sample Output:**
```text
linux/amd64
```

```dockerfile
FROM --platform=linux/amd64 python:3.12-slim
```

This forces the amd64 version, even on an arm64 machine, where it runs through emulation (slowly). Only do this when you must, for example when a dependency is not available for arm64. For images that run on both, build a **multi-platform image** (page 41).

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `FROM ubuntu` (no tag) | You get `latest`. It changes over time | Pin: `FROM ubuntu:24.04` |
| `RUN apt-get install ...` on an Alpine base | `apt-get: not found` | Use `apk add` |
| `#!/bin/bash` script on Alpine | `not found` (no bash) | Use `#!/bin/sh`, or `apk add bash` |
| A glibc binary on Alpine | `not found` or `no such file`, although the file exists | Use a Debian slim base |
| Choosing a base only because it is small | Hours lost on musl problems | Pick **slim** first, optimise later |
| A typo in the tag | `ERROR: ... alpine:9.99: not found` | Check the tags on Docker Hub |
| Using the full `python` image in production | Hundreds of MB, many unneeded tools | Use `-slim` |
| `FROM scratch` with a dynamically linked program | The container fails to start | Build a **static** binary |
| Never updating a pinned base | Known vulnerabilities stay | Rebuild regularly and review base updates |

The error for a tag that does not exist:

**Dockerfile:**
```dockerfile
FROM alpine:9.99
```
**Sample Output:**
```text
#2 ERROR: docker.io/library/alpine:9.99: not found
ERROR: failed to solve: alpine:9.99: failed to resolve source metadata for docker.io/library/alpine:9.99: docker.io/library/alpine:9.99: not found
```

---

## 11. How to decide

**Read the diagram from left to right.** Start from what you are building, and follow the first answer that fits.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    Q1["Static binary?<br/>Go or Rust"] -- "yes" --> S["scratch or<br/>distroless"]
    Q1 -- "no" --> Q2["Many native<br/>dependencies?"]
    Q2 -- "yes" --> D["Debian slim<br/>e.g. python slim"]
    Q2 -- "no" --> Q3["Smallest size<br/>matters most?"]
    Q3 -- "yes" --> A["Alpine, and test it"]
    Q3 -- "no" --> D2["Debian slim<br/>a safe default"]
    classDef q fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef a fill:#D5F5E3,stroke:#1E8449,color:#000
    class Q1,Q2,Q3 q
    class S,D,A,D2 a
```

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Base image** | The image your image is built on |
| **`scratch`** | The empty image. A starting point with no files |
| **Stage** | One `FROM` block in a multi-stage Dockerfile |
| **Slim** | A smaller variant of an image with fewer tools |
| **Alpine** | A tiny Linux distribution that uses musl and `apk` |
| **glibc / musl** | Two different C libraries |
| **Official image** | An image maintained under Docker Hub's `library/` namespace |
| **Pinning** | Using a specific version tag or digest |

---

## 13. Try it yourself

1. Pull `alpine:3.20`, `debian:bookworm-slim` and `ubuntu:24.04`. Compare their sizes with `docker images`.
2. Run `docker run --rm alpine:3.20 which bash`. What happens? Then install bash in a Dockerfile with `RUN apk add --no-cache bash` and check again.
3. Write a Dockerfile with `FROM alpine:9.99` and read the error.
4. Build the `scratch` example from section 6 (you need `gcc`, or use any static binary). Try `docker exec` or `docker run ... sh`. What do you see?
5. Write a two-stage Dockerfile where the first stage writes a file and the second stage copies it. Show that the final image does not contain the first stage's other files.
6. Use `ARG` before `FROM` to build once on Alpine 3.20 and once on 3.19. How do you check the version at run time?
7. **Clean up:** remove the images you pulled and built.

---

## 14. Quick recap

- `FROM` names the **base image** and starts the Dockerfile. The base decides **size, tools, libraries and security**.
- **Always pin a version** (`alpine:3.20`, not `alpine`). Use a digest for strict reproducibility.
- **Alpine** is tiny but uses **musl** and `apk`. **Debian/Ubuntu** use **glibc** and `apt`. **Slim** is a good default for apps.
- **`scratch`** is empty. Use it only for static binaries.
- Several `FROM` lines make **stages**. `AS NAME` names them and `COPY --from=NAME` takes files from them.
- `ARG` is the only instruction allowed before `FROM`.

**Next page:** [17 `RUN`](17-RUN.md)
