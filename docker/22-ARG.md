# `ARG`

> **Before this page:** you have read page [21](21-ENV.md) and know how `ENV` works.
>
> **By the end of this page** you can define build-time variables with `ARG`, pass values with `--build-arg`, explain how they differ from `ENV`, handle `ARG` before and after `FROM`, use the predefined platform arguments, and avoid leaking secrets.

---

## 1. What `ARG` does

`ARG` declares a **build-time variable**: a value you choose **when you run `docker build`**. It exists only **during the build**. It does **not** exist inside a container started from the image.

```dockerfile
ARG NAME[=default]
```

You use it to build **different variants** from one Dockerfile: a different version of a tool, a different base image, a different build number.

---

## 2. A first example

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ARG VERSION=1.0
ARG BUILD_USER
RUN echo "building version $VERSION for [$BUILD_USER]"
CMD ["sh","-c","echo \"run time sees [$VERSION]\""]
```

**Command** (use the defaults):
```bash
docker build --progress=plain --no-cache -t docs-arg1 .
```
**Sample Output** (the line from the `RUN` step):
```text
#5 0.458 building version 1.0 for []
```

`VERSION` used its **default**. `BUILD_USER` has no default, so it is **empty**.

**Command** (pass values):
```bash
docker build --progress=plain --no-cache --build-arg VERSION=2.5 --build-arg BUILD_USER=asha -t docs-arg1b .
docker run --rm docs-arg1b
```
**Sample Output:**
```text
#5 0.202 building version 2.5 for [asha]
run time sees []
```

During the build, the values were available. **At run time `VERSION` is empty**: an `ARG` is not part of the container's environment.

---

## 3. `ARG` or `ENV`?

| | **`ARG`** | **`ENV`** |
|--|-----------|-----------|
| Set with | `--build-arg` | `docker run -e` |
| Exists during the build | Yes | Yes |
| Exists in the running container | **No** | **Yes** |
| Stored in the image | The **value is recorded in the history** (section 6) | The value is stored in the image config |
| Typical use | Versions, base images, build numbers | Defaults for the application |

**Read the diagram:** the timeline runs left to right. `ARG` stops at the end of the build. `ENV` carries on into the container.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["docker build<br/>--build-arg X=1"] --> B["Build steps<br/>ARG and ENV<br/>are visible"]
    B --> C["Image saved"]
    C --> D["docker run<br/>only ENV is visible<br/>ARG is gone"]
    classDef bld fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef img fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef run fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B bld
    class C img
    class D run
```

If a build-time value must also reach the container, **turn it into an `ENV`**:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION
CMD ["sh","-c","echo version is $APP_VERSION"]
```

**Command:**
```bash
docker build -q --build-arg APP_VERSION=3.1.4 -t docs-arg2 . > /dev/null
docker run --rm docs-arg2
docker run --rm -e APP_VERSION=override docs-arg2
```
**Sample Output:**
```text
version is 3.1.4
version is override
```

The version was passed at build time, kept in the image by `ENV`, and could still be overridden at run time. This "ARG then ENV" pattern is common for embedding a version number in an image.

If both an `ARG` and an `ENV` use the same name, the **`ENV` wins** for the steps after it:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ARG X=from-arg
ENV X=from-env
RUN echo "X=$X"
```

**Command:**
```bash
docker build --progress=plain --no-cache --build-arg X=cli .
```
**Sample Output** (the printed line):
```text
#5 0.450 X=from-env
```

---

## 4. Where an `ARG` can be used

You declare an `ARG` **before** the instructions that use it. It can appear in many places:

| Used in | Example |
|---------|---------|
| `FROM` | `FROM python:${PYTHON_VERSION}-slim` |
| `RUN` | `RUN echo $VERSION` |
| `ENV`, `LABEL`, `WORKDIR`, `USER`, `COPY`, `ADD`, `EXPOSE` | `LABEL version=$VERSION` |

An `ARG` is **not** expanded inside `CMD` or `ENTRYPOINT` (they run later, at container start). Copy it into an `ENV` if you need it there.

---

## 5. `ARG` before and after `FROM`

An `ARG` placed **before** `FROM` exists only for the `FROM` line itself. After `FROM`, it **disappears**, and you must declare it **again** to use it in the stage.

**Input file** (`Dockerfile`):
```dockerfile
ARG BASE=3.20
FROM alpine:${BASE}
RUN echo "after FROM: BASE=[$BASE]"
ARG BASE
RUN echo "redeclared: BASE=[$BASE]"
```

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output** (the two printed lines):
```text
#5 0.255 after FROM: BASE=[]
#6 0.275 redeclared: BASE=[3.20]
```

| Place | Visible where |
|-------|---------------|
| `ARG` **before** `FROM` | Only in `FROM` lines |
| `ARG` **after** `FROM` | From the line where it is declared, to the end of **that stage** |

In a **multi-stage** build (page 34), each stage starts clean. Declare the `ARG` again inside each stage that needs it. The redeclaration `ARG BASE` (no value) **reuses** the global default, as the output shows (`3.20`).

---

## 6. Build arguments and the cache

Each time the value of an `ARG` changes, **every step that uses it** (and everything after) is rebuilt. If the value is the same, the cache is used.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ARG CACHE_ME=a
RUN echo "step that uses $CACHE_ME"
```

**Command:**
```bash
docker build --progress=plain --build-arg CACHE_ME=a -t docs-arg4 .   # first time
docker build --progress=plain --build-arg CACHE_ME=a -t docs-arg4 .   # same value
docker build --progress=plain --build-arg CACHE_ME=b -t docs-arg4 .   # new value
```
What the `RUN` step did in each build:

| Build | `CACHE_ME` | `RUN` step |
|-------|-----------|------------|
| 1st | `a` | Ran (nothing cached yet) |
| 2nd | `a` | `#5 CACHED` |
| 3rd | `b` | `#5 [2/2] RUN echo "step that uses b"`: **ran again** |

This is useful: `--build-arg CACHEBUST=$(date +%s)` is a well-known trick to **force** a rebuild from a chosen step onward.

---

## 7. Predefined arguments

BuildKit provides some `ARG`s automatically. You only need to **declare** them (with no value) to read them.

| Argument | Meaning | Example value |
|----------|---------|---------------|
| `TARGETPLATFORM` | Platform the image is built **for** | `linux/amd64` |
| `TARGETOS` | The OS part of it | `linux` |
| `TARGETARCH` | The CPU part of it | `amd64` |
| `BUILDPLATFORM` | Platform of the machine **doing** the build | `linux/amd64` |

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ARG TARGETPLATFORM
ARG TARGETOS
ARG TARGETARCH
ARG BUILDPLATFORM
RUN echo "target=$TARGETPLATFORM os=$TARGETOS arch=$TARGETARCH build=$BUILDPLATFORM"
```

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output** (the printed line):
```text
#5 0.255 target=linux/amd64 os=linux arch=amd64 build=linux/amd64
```

They matter for **multi-platform** builds (page 41), for example to download the right binary for `amd64` or `arm64`.

There are also **proxy** arguments: `HTTP_PROXY`, `HTTPS_PROXY`, `NO_PROXY` can be passed with `--build-arg` without declaring them, and they are not saved in the image history.

---

## 8. Requiring an argument

An `ARG` with no default is optional. To make it **mandatory**, fail the build when it is missing:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ARG REQUIRED
RUN test -n "$REQUIRED" || (echo "REQUIRED build arg is missing" && exit 1)
```

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output:**
```text
#5 0.371 REQUIRED build arg is missing
#5 ERROR: process "/bin/sh -c test -n \"$REQUIRED\" || (echo \"REQUIRED build arg is missing\" && exit 1)" did not complete successfully: exit code: 1
```

---

## 9. The leak: `ARG` is not a safe place for secrets

It is tempting to pass a token with `--build-arg`. **Do not.** The value is recorded in the image history, and anyone with the image can read it.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ARG API_TOKEN
RUN echo "token length: ${#API_TOKEN}"
```

**Command:**
```bash
docker build --build-arg API_TOKEN=abc123xyz -t docs-arg6 .
docker history docs-arg6 --no-trunc --format '{{.CreatedBy}}' | head -2
```
**Sample Output:**
```text
#1 WARN: SecretsUsedInArgOrEnv: Do not use ARG or ENV instructions for sensitive data (ARG "API_TOKEN") (line 2)
RUN |1 API_TOKEN=abc123xyz /bin/sh -c echo "token length: ${#API_TOKEN}" # buildkit
ARG API_TOKEN=abc123xyz
```

The token `abc123xyz` is printed in plain text in the history. Use a **build secret** instead (page 35):

```bash
docker build --secret id=api_token,env=API_TOKEN -t myimage .
```
```dockerfile
RUN --mount=type=secret,id=api_token sh -c 'use "$(cat /run/secrets/api_token)"'
```

A secret mount exists only for that `RUN` and is never written into a layer.

---

## 10. Passing a value from your shell

`--build-arg NAME` with **no value** takes the value from your **current shell's environment**:

```bash
export VERSION=9.9
docker build --build-arg VERSION -t myimage .
```

This is how CI systems usually pass the version number, the commit hash or the branch name:

```bash
docker build \
  --build-arg GIT_COMMIT=$(git rev-parse --short HEAD) \
  --build-arg BUILD_DATE=$(date -u +%Y-%m-%dT%H:%M:%SZ) \
  -t myapp:1.4.2 .
```

An `--build-arg` for an `ARG` the Dockerfile never declares is **ignored**. The default is used, and Docker may warn that the argument was not consumed.

---

## 11. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Expecting an `ARG` inside the running container | It is empty | Copy it to `ENV` |
| `ARG` before `FROM`, used after it | Empty | Declare it again after `FROM` |
| Using `$ARG` in exec-form `CMD` | Not expanded, and the value is gone at run time | `ENV` plus shell form |
| `--build-arg` with a typo in the name | Ignored, and the default is used | Check the warning about unconsumed arguments |
| Passing passwords or tokens | Visible in `docker history` | `--secret` and `RUN --mount=type=secret` |
| Putting a changing `ARG` (a date) **early** | Rebuilds almost everything every time | Declare and use it **late** |
| Declaring an `ARG` without using it | Warning, and no effect | Remove it |
| Expecting `ARG` to override `ENV` of the same name | `ENV` wins | Use different names |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Build argument** | A value passed with `--build-arg` |
| **Default value** | What an `ARG` is when no `--build-arg` is given |
| **Scope** | Where in the Dockerfile an `ARG` can be read |
| **`TARGETARCH`** and friends | Predefined arguments describing the target platform |
| **Cache bust** | Forcing a rebuild by changing an `ARG` value |
| **Build secret** | A value mounted only during one `RUN`, never stored |

---

## 13. Try it yourself

1. Write an `ARG` with a default and build it twice: once with the default and once with `--build-arg`. Print the value in a `RUN`.
2. Print the same `ARG` in `CMD`. What do you see at run time? Fix it with `ENV`.
3. Use `ARG PYTHON_VERSION=3.12` before `FROM python:${PYTHON_VERSION}-slim`. Build with `--build-arg PYTHON_VERSION=3.11` and check with `python --version`.
4. Use the predefined `TARGETARCH` argument to print the architecture during the build.
5. Build with `--build-arg SECRET=abc`, then run `docker history --no-trunc`. Find the value.
6. Make a build **fail** with a clear message when a required argument is missing.
7. **Clean up:** remove your test images.

---

## 14. Quick recap

- `ARG` is a **build-time** variable. Pass it with `--build-arg`. It **does not exist** in the running container.
- To keep a value at run time, copy it into `ENV`: `ARG X` then `ENV X=$X`.
- An `ARG` **before `FROM`** only works in `FROM`. Declare it **again** after `FROM` to use it.
- Changing an `ARG` value **invalidates the cache** from the step that uses it.
- `TARGETPLATFORM`, `TARGETARCH`, `TARGETOS` and `BUILDPLATFORM` are predefined.
- **Never pass secrets** with `ARG`. They appear in `docker history`. Use `--secret`.

**Next page:** [23 `EXPOSE`](23-EXPOSE.md)
