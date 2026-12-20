# Multi-stage builds

> **Before this page:** you have read page [33](33-layer-caching-and-dockerignore.md) and page [16](16-FROM.md).
>
> **By the end of this page** you can build a program in one stage, ship only the result in another, run tests as a stage and copy files out of a build.

---

## 1. The problem

To **build** a program you need a compiler, package managers and source code. To **run** it you usually need none of them. Shipping them makes the image big, slow to pull, and full of things an attacker could use.

A **multi-stage build** has several `FROM` lines. Each starts a new **stage**, and only the **last** one becomes the image.

**Read the diagram.** Only the binary crosses from the build stage to the final stage.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    subgraph s1["Stage build"]
        A["Compiler<br/>and source"] --> B["Binary"]
    end
    subgraph s2["Stage final"]
        C["scratch"] --> D["Binary only"]
    end
    B -- "COPY --from=build" --> D
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B a
    class C,D b
```

---

## 2. First, the one-stage way

**Input file** (`go.mod`):
```text
module docs/hello

go 1.23
```

**Input file** (`main.go`):
```go
package main

import "fmt"

func main() {
	fmt.Println("hello from a small image")
}
```

**Input file** (`Dockerfile.single`):
```dockerfile
FROM golang:1.23-alpine
WORKDIR /src
COPY . .
RUN go build -o /bin/hello .
CMD ["/bin/hello"]
```

**Command:**
```bash
docker build -f Dockerfile.single -t docs-hello:single .
```

`-f` names a Dockerfile that is not called `Dockerfile`.

---

## 3. Now with stages

**Input file** (`Dockerfile`):
```dockerfile
FROM golang:1.23-alpine AS build
WORKDIR /src
COPY go.mod ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -ldflags="-s -w" -o /out/hello .

FROM build AS test
RUN go vet ./...

FROM scratch AS final
COPY --from=build /out/hello /hello
USER 10001
ENTRYPOINT ["/hello"]
```

| Line | Meaning |
|------|---------|
| `AS build` | Gives the stage a **name** |
| `CGO_ENABLED=0` | Makes a **static** binary that needs no system libraries |
| `-ldflags="-s -w"` | Leaves out debug information |
| `FROM build AS test` | A stage that starts **from** another stage |
| `FROM scratch` | An **empty** image |
| `COPY --from=build` | Copies from that stage, not from your folder |

**Command:**
```bash
docker build -t docs-hello:multi .
docker images docs-hello
```
**Sample Output:**
```text
REPOSITORY   TAG       IMAGE ID       CREATED                  SIZE
docs-hello   multi     17b64b0ca378   Less than a second ago   1.39MB
docs-hello   single    929a4cccd3eb   11 seconds ago           278MB
```

The same program: **278 MB** against **1.39 MB**.

**Command:**
```bash
docker run --rm docs-hello:multi
```
**Sample Output:**
```text
hello from a small image
```

**Command:**
```bash
docker history docs-hello:multi
```
**Sample Output:**
```text
IMAGE          CREATED         CREATED BY                          SIZE      COMMENT
17b64b0ca378   9 seconds ago   ENTRYPOINT ["/hello"]               0B        buildkit.dockerfile.v0
<missing>      9 seconds ago   USER 10001                          0B        buildkit.dockerfile.v0
<missing>      9 seconds ago   COPY /out/hello /hello # buildkit   1.39MB    buildkit.dockerfile.v0
```

The compiler and source are **not** in the history, because they belong to another stage.

---

## 4. Working with stages

### Build up to one stage

**Command:**
```bash
docker build --target build -t docs-hello:build .
docker run --rm docs-hello:build ls -l /out
```
**Sample Output:**
```text
total 1360
-rwxr-xr-x    1 root     root       1388696 Dec 20 16:15 hello
```

`--target` stops at that stage. It is useful for debugging.

### Run the tests

**Command:**
```bash
docker build --progress=plain --target test -t docs-hello:test .
```
**Sample Output** (last step):
```text
#11 [test 1/1] RUN go vet ./...
#11 DONE 2.3s
```

A failing test fails the build. Note that a normal build **skips** the `test` stage, because the final stage does not depend on it. Run `--target test` explicitly in your pipeline.

### Copy files out, without an image

**Command:**
```bash
docker build --target final --output type=local,dest=./dist .
ls -l dist
```
**Sample Output** (your user name and date will differ):
```text
total 1360
-rwxr-xr-x 1 devops devops 1388696 Dec 20 21:45 hello
```

Docker becomes a build tool: you get the binary without installing Go.

### Copy from another image

`--from` also accepts an image name.

**Input file** (`Dockerfile.copy`):
```dockerfile
FROM alpine:3.20
COPY --from=docs-hello:multi /hello /usr/local/bin/hello
CMD ["hello"]
```

**Command:**
```bash
docker build -q -f Dockerfile.copy -t docs-hello:copy .
docker run --rm docs-hello:copy
```
**Sample Output** (after the image ID):
```text
hello from a small image
```

---

## 5. The cost of `scratch`: no shell

**Command:**
```bash
docker run --rm --entrypoint sh docs-hello:multi
```
**Sample Output** (shortened):
```text
docker: Error response from daemon: ... exec: "sh": executable file not found in $PATH: unknown
```

You cannot `docker exec` into it either. `scratch` also has **no CA certificates** and no time zone data, so HTTPS calls fail until you copy them in.

| Final base | Has a shell | Good for |
|------------|:-----------:|----------|
| `scratch` | No | Static binaries |
| Distroless images | No | Java, Python, static binaries, with certificates included |
| `alpine` | Yes | Small images you want to inspect. Uses `musl` |
| `*-slim` | Yes | Programs that need `glibc` |

---

## 6. The same idea in other languages

**Reference examples** (not run for this page):

```dockerfile
# Node.js front end served by nginx
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM nginx:alpine
COPY --from=build /app/dist /usr/share/nginx/html
```

```dockerfile
# Python: build the environment, then copy it
FROM python:3.12-slim AS build
RUN python -m venv /venv
COPY requirements.txt .
RUN /venv/bin/pip install --no-cache-dir -r requirements.txt

FROM python:3.12-slim
COPY --from=build /venv /venv
COPY app.py /app/
USER 10001
CMD ["/venv/bin/python", "/app/app.py"]
```

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| A dynamically linked binary in `scratch` or `alpine` | `no such file or directory` at start | Build statically, or use a matching base |
| Forgetting `--from` | Copies from your folder instead | Add `--from=stage` |
| Copying the whole build folder to the final stage | The image is big again | Copy only what runs |
| Expecting the `test` stage to run by itself | It is skipped | `--target test` |
| A secret used in an early stage and then copied forward | It reaches the final image | Use `--mount=type=secret` |
| Referring to stages by number (`--from=0`) | Breaks when stages are reordered | Name them with `AS` |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Stage** | The part of a Dockerfile from one `FROM` to the next |
| **Artifact** | The thing a build produces |
| **Static binary** | A program that needs no external libraries |
| **Distroless** | An image with the runtime and no shell or package manager |

---

## 9. Try it yourself

1. Build both versions and compare sizes.
2. Break `main.go` and run `--target test`.
3. Change the final stage to `alpine:3.20`. How big is it now?
4. Extract the binary with `--output` and run it on your Linux machine.
5. **Clean up:** `docker rmi docs-hello:single docs-hello:multi docs-hello:build docs-hello:test docs-hello:copy`.

---

## 10. Quick recap

- Several `FROM` lines make several **stages**; the last one is the image.
- `COPY --from` moves only what you need.
- `--target` builds up to a stage; `--output` copies files out.
- Smaller images pull faster and expose less.

---

**Next page:** [35 Image security and size](35-image-security-and-size.md)
