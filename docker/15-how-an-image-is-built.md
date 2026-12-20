# How an Image Is Built

> **Before this page:** you have finished Part 2. You can run containers from images that other people made.
>
> **By the end of this page** you can write a first `Dockerfile`, build an image from it, read the build output, and explain **layers**, the **build context** and the **build cache**. The next pages cover each Dockerfile instruction in detail.

---

## 1. Why build your own image?

The images on Docker Hub contain **other people's software**. Your application is yours. To run it in a container you must put it into an image, together with everything it needs.

You describe that image in a text file called a **Dockerfile**. It is a recipe: a list of steps that start from a base image and add files, install packages and set the command to run.

**Read the diagram from left to right.** You write the recipe. `docker build` follows it step by step. The result is an image you can run anywhere.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    D["Dockerfile<br/>the recipe"] --> B["docker build<br/>follows the steps"]
    F["Your files<br/>the build context"] --> B
    B --> I["Image<br/>layers + config"]
    I --> R["docker run<br/>starts a container"]
    classDef inp fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef bld fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef out fill:#D5F5E3,stroke:#1E8449,color:#000
    class D,F inp
    class B bld
    class I,R out
```

---

## 2. Your first Dockerfile

Let's say we have a folder `hello` with two files.

**Input file** (`hello/hello.sh`):
```sh
#!/bin/sh
echo "Hello from $(hostname)"
echo "Built with Docker"
```

**Input file** (`hello/Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY hello.sh /usr/local/bin/hello.sh
RUN chmod +x /usr/local/bin/hello.sh
CMD ["hello.sh"]
```

Each line is one **instruction**. Read them as a story:

| Line | Instruction | In plain words |
|------|-------------|----------------|
| 1 | `FROM alpine:3.20` | Start from the Alpine 3.20 image |
| 2 | `COPY hello.sh /usr/local/bin/hello.sh` | Copy my script from the folder into the image |
| 3 | `RUN chmod +x /usr/local/bin/hello.sh` | Run a command **during the build** to make the script executable |
| 4 | `CMD ["hello.sh"]` | When a container starts, run this command |

The file must be named **`Dockerfile`** (capital D, no extension). That is the name `docker build` looks for.

---

## 3. Build it

From inside the `hello` folder:

**Command:**
```bash
docker build -t hello:1 .
```

| Part | Meaning |
|------|---------|
| `docker build` | Build an image |
| `-t hello:1` | Name (**t**ag) the result `hello`, version `1` |
| `.` | The **build context**: the folder whose files the build may use. `.` means "this folder" |

> **Do not forget the dot.** The last argument is required.

The terminal shows live progress as the build runs. To get the same information as plain text, which is easier to read and copy, add `--progress=plain`:

**Command:**
```bash
docker build --progress=plain -t hello:1 .
```
**Sample Output** (shortened: the lines about loading the Dockerfile and `.dockerignore` are left out):
```text
#2 [internal] load metadata for docker.io/library/alpine:3.20
#2 DONE 0.0s

#4 [1/3] FROM docker.io/library/alpine:3.20
#4 CACHED

#5 [internal] load build context
#5 transferring context: 100B done
#5 DONE 0.2s

#6 [2/3] COPY hello.sh /usr/local/bin/hello.sh
#6 DONE 0.3s

#7 [3/3] RUN chmod +x /usr/local/bin/hello.sh
#7 DONE 1.1s

#8 exporting to image
#8 exporting layers 0.3s done
#8 writing image sha256:ea1c133ce229d51f606242eb2a0e0f5e67cf65279fb2e0013555881e58cb6223 done
#8 naming to docker.io/library/hello:1 0.0s done
#8 DONE 0.4s
```

(The first time you use `alpine:3.20`, the `FROM` step downloads the image instead of saying `CACHED`.)

**How to read it:**

| Output | Meaning |
|--------|---------|
| `[1/3] FROM ...` | Step 1 of 3: the base image |
| `[2/3] COPY ...` and `[3/3] RUN ...` | Steps 2 and 3 of your Dockerfile, in order |
| `transferring context: 100B` | Docker sent 100 bytes from your folder to the builder |
| `DONE 0.3s` | The step finished and took 0.3 seconds |
| `CACHED` | The step was **reused** from an earlier build. Nothing ran (section 6) |
| `naming to docker.io/library/hello:1` | The finished image got its name |

Now run it:

**Command:**
```bash
docker run --rm hello:1
```
**Sample Output:**
```text
Hello from e88bcaa5e0df
Built with Docker
```

You have built and run your first image.

---

## 4. What a build really does

There is a subtle point that explains most of what follows:

> **Every `RUN`, `COPY` and `ADD` creates a new, read-only layer. Docker runs each one in a temporary container on top of the previous layer, and saves what changed.**

Let's look at the layers of the image we just built:

**Command:**
```bash
docker history hello:1
```
**Sample Output:**
```text
IMAGE          CREATED         CREATED BY                                      SIZE      COMMENT
ea1c133ce229   2 seconds ago   CMD ["hello.sh"]                                0B        buildkit.dockerfile.v0
<missing>      2 seconds ago   RUN /bin/sh -c chmod +x /usr/local/bin/hello…   65B       buildkit.dockerfile.v0
<missing>      3 seconds ago   COPY hello.sh /usr/local/bin/hello.sh # buil…   65B       buildkit.dockerfile.v0
<missing>      8 months ago    CMD ["/bin/sh"]                                 0B        buildkit.dockerfile.v0
<missing>      8 months ago    ADD alpine-minirootfs-3.20.10-x86_64.tar.gz …   7.81MB    buildkit.dockerfile.v0
```

Read it from the **bottom up**, because that is the order of the build:

1. The two **bottom rows** come from the `alpine:3.20` base image: the Alpine files (7.81 MB) and its default `CMD`.
2. `COPY` added a layer of **65 bytes**: your script.
3. `RUN chmod` added another layer of 65 bytes. (Why 65 bytes again? Changing a file's permissions stores the file **again** in the new layer. Page 18 shows how to avoid that.)
4. `CMD` shows **0B**. It changed only **metadata**, not files.

**Read the diagram from the bottom up.** The base image's layers are at the bottom, and each of your instructions stacks on top. A container adds one thin writable layer above all of them (page 07). `CMD` is not in the stack, because it adds no layer.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    W["Container writable layer<br/>added when you run it"] --> L3["Layer 3: RUN chmod<br/>65 B"]
    L3 --> L2["Layer 2: COPY hello.sh<br/>65 B"]
    L2 --> L1["Layer 1: alpine 3.20<br/>7.81 MB from the base image"]
    classDef w fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef l fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef base fill:#FDEBD0,stroke:#B9770E,color:#000
    class W w
    class L3,L2 l
    class L1 base
```

### 4.1 Which instructions create layers?

| Instruction | Creates a layer? | Why |
|-------------|------------------|-----|
| `FROM` | Brings in the base image's layers | The starting point |
| `RUN` | **Yes** | It changes files |
| `COPY`, `ADD` | **Yes** | They add files |
| `CMD`, `ENTRYPOINT`, `ENV`, `EXPOSE`, `WORKDIR`, `USER`, `LABEL`, `ARG`, `HEALTHCHECK`, `VOLUME` | **No** (0 B) | They change only the image's **settings** |

The layer count matters for two reasons: **size** (files in a lower layer stay in the image even if a later layer deletes them) and **caching** (section 6).

---

## 5. The build context

When you run `docker build .`, the `.` is the **build context**: the set of files the builder may read. `COPY` can only use files **inside** the context.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    C["Build context<br/>the folder you pass"] --> BK["Builder<br/>BuildKit in the daemon"]
    BK --> S1["COPY hello.sh<br/>allowed, it is<br/>inside the context"]
    BK --> S2["COPY ../secret.txt<br/>fails, it is<br/>outside the context"]
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class C c
    class BK b
    class S1 ok
    class S2 bad
```

Two real errors from this rule:

**Dockerfile** (copying a file that is not there):
```dockerfile
FROM alpine:3.20
COPY nosuchfile.txt /x
```
**Sample Output** (the last line of the build output):
```text
ERROR: failed to solve: failed to compute cache key: failed to calculate checksum of ref ...: "/nosuchfile.txt": not found
```

If you forget the dot:

**Command:**
```bash
docker build -t hello:1
```
**Sample Output:**
```text
ERROR: docker: 'docker buildx build' requires 1 argument

Usage:  docker buildx build [OPTIONS] PATH | URL | -
```

If the folder has no file called `Dockerfile`:

**Sample Output:**
```text
ERROR: failed to solve: failed to read dockerfile: open Dockerfile: no such file or directory
```

---

## 6. The build cache: why the second build is fast

Docker remembers the result of each step. On the next build, if a step and **everything before it** are unchanged, Docker **reuses** the saved layer instead of running the step again.

**Command** (build again without changing anything):
```bash
docker build --progress=plain -t hello:1 .
```
**Sample Output** (shortened):
```text
#4 [1/3] FROM docker.io/library/alpine:3.20
#4 DONE 0.0s

#6 [2/3] COPY hello.sh /usr/local/bin/hello.sh
#6 CACHED

#7 [3/3] RUN chmod +x /usr/local/bin/hello.sh
#7 CACHED

#8 exporting to image
#8 writing image sha256:ea1c133ce229d51f606242eb2a0e0f5e67cf65279fb2e0013555881e58cb6223 0.0s done
```

Both steps are `CACHED`, and the image ID is **identical** to the first build (`ea1c133ce229`). Nothing was rebuilt.

Now change the script:

**Command:**
```bash
sed -i 's/Built with Docker/Built with Docker, version 2/' hello.sh
docker build --progress=plain -t hello:2 .
```
**Sample Output** (shortened):
```text
#5 [1/3] FROM docker.io/library/alpine:3.20
#5 CACHED

#6 [2/3] COPY hello.sh /usr/local/bin/hello.sh
#6 DONE 0.2s

#7 [3/3] RUN chmod +x /usr/local/bin/hello.sh
#7 DONE 0.7s
```

**Command:**
```bash
docker run --rm hello:2
```
**Sample Output:**
```text
Hello from c4eb47a0ec7e
Built with Docker, version 2
```

The `COPY` step noticed that `hello.sh` had changed, so it ran again. The `RUN` step came **after** it, so it ran again too, even though its own text did not change.

> **The cache rule:** when one step changes, **that step and every step after it** are rebuilt. Steps before it stay cached.

**Read the diagram from left to right:**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["FROM<br/>cached"] --> B["COPY<br/>file changed<br/>rebuilt"]
    B --> C["RUN<br/>rebuilt because<br/>COPY changed"]
    C --> D["CMD<br/>rebuilt"]
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef changed fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef after fill:#FDEBD0,stroke:#B9770E,color:#000
    class A ok
    class B changed
    class C,D after
```

This one rule drives how you should **order** a Dockerfile: put steps that **rarely change** (installing packages) **first**, and steps that **change often** (your source code) **last**. Page 33 covers this in depth.

To ignore the cache and rebuild every step, use `--no-cache`.

---

## 7. Useful `docker build` options

| Option | Meaning | Example |
|--------|---------|---------|
| `-t NAME:TAG` | Name the image. Repeat it for several names | `-t hello:3 -t hello:latest` |
| `-f FILE` | Use a Dockerfile with another name or path | `-f Dockerfile.dev` |
| `--no-cache` | Ignore the cache | |
| `--progress=plain` | Plain text output | |
| `--build-arg NAME=value` | Pass a build-time variable (page 22) | `--build-arg GREETING=namaste` |
| `--target STAGE` | Stop at a named stage (page 34) | |
| `--platform linux/arm64` | Build for another CPU type | |
| `-q` | Print only the image ID | |

**Two names for one build:**

**Command:**
```bash
docker build -q -t hello:3 -t hello:latest .
docker images hello
```
**Sample Output** (the other `hello` tags you built appear too):
```text
REPOSITORY   TAG       IMAGE ID       CREATED                  SIZE
hello        3         0bff6988afbc   Less than a second ago   7.81MB
hello        latest    0bff6988afbc   Less than a second ago   7.81MB
```

Both names point to the **same image ID**. Pushing a version tag **and** `latest` from one build is common practice.

**A different Dockerfile name:**
```bash
docker build -f Dockerfile.dev -t hello:dev .
```

**A Dockerfile from standard input** (no files needed in the context):
```bash
printf 'FROM alpine:3.20\nRUN echo from-stdin > /s.txt\nCMD ["cat","/s.txt"]\n' | docker build -t hello:stdin -
docker run --rm hello:stdin
```
**Sample Output** (of the `docker run`):
```text
from-stdin
```

---

## 8. Build time and run time

A common confusion is **when** each instruction runs.

| | **Build time** | **Run time** |
|--|----------------|--------------|
| When | While `docker build` runs | Every time a container starts |
| Instructions | `RUN`, `COPY`, `ADD` do their work | `CMD` and `ENTRYPOINT` are used |
| Happens | **Once**, then it is saved in a layer | **Every** `docker run` |

A demonstration: save the build time in a file, and compare it with the time at run time.

**Dockerfile:**
```dockerfile
FROM alpine:3.20
RUN date +%s > /built-at.txt
CMD ["sh","-c","echo built: $(cat /built-at.txt); echo now: $(date +%s)"]
```

**Command** (build it, then run the same image twice, two seconds apart):
```bash
docker build -q -t timedemo . > /dev/null
docker run --rm timedemo
sleep 2
docker run --rm timedemo
```
**Sample Output:**
```text
built: 1797442904
now: 1797442905
built: 1797442904
now: 1797442907
```

`built:` is the **same** both times. The `RUN` ran **once**, at build time. `now:` changes, because `CMD` runs at every start. (The numbers are Unix timestamps.)

---

## 9. The anatomy of a good first Dockerfile

```dockerfile
# 1. Choose a base image (pin a version)
FROM alpine:3.20

# 2. Set the working directory
WORKDIR /app

# 3. Copy your files in
COPY hello.sh .

# 4. Run build-time commands
RUN chmod +x hello.sh

# 5. Say what runs when a container starts
CMD ["./hello.sh"]
```

Lines that start with `#` are comments. Instruction names such as `FROM` are case-insensitive, but **writing them in capitals** is the convention.

The pages that follow explain every instruction:

| Page | Instruction | Job |
|------|-------------|-----|
| 16 | [`FROM`](16-FROM.md) | The base image |
| 17 | [`RUN`](17-RUN.md) | Commands at build time |
| 18 | [`COPY`](18-COPY.md) | Files from your folder |
| 19 | [`ADD`](19-ADD.md) | `COPY` plus extras |
| 20 | [`WORKDIR`](20-WORKDIR.md) | Current directory |
| 21 | [`ENV`](21-ENV.md) | Environment variables |
| 22 | [`ARG`](22-ARG.md) | Build-time variables |
| 23 | [`EXPOSE`](23-EXPOSE.md) | Document ports |
| 24 | [`USER`](24-USER.md) | Which user runs |
| 25 | [`CMD`](25-CMD.md) | Default command |
| 26 | [`ENTRYPOINT`](26-ENTRYPOINT.md) | Fixed command |
| 27 | [`HEALTHCHECK`](27-HEALTHCHECK.md) | Is the app healthy? |
| 28 | [`VOLUME`](28-VOLUME.md) | Declared data paths |
| 29 | [`LABEL`](29-LABEL.md) | Metadata |
| 30 | [`SHELL`](30-SHELL.md) | Which shell runs commands |
| 31 | [`STOPSIGNAL`](31-STOPSIGNAL.md) | How a container is told to stop |
| 32 | [`ONBUILD`](32-ONBUILD.md) | Steps for the next build |

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Forgetting the dot in `docker build -t name` | `requires 1 argument` | `docker build -t name .` |
| Naming the file `dockerfile` or `Dockerfile.txt` | `failed to read dockerfile` | Use `Dockerfile`, or pass `-f` |
| `COPY` of a file outside the context | `not found` | Move the file into the context, or change the context folder |
| Building from a huge folder with `COPY . .` | Slow builds, and unwanted files land in the image | Use `.dockerignore` (page 33) |
| Changing one early line | Everything after it is rebuilt | Order from stable to changing |
| Expecting `RUN` to run at start-up | It ran once, at build time | Use `CMD` or `ENTRYPOINT` |
| Not tagging the image | You get a nameless image and only an ID | Always use `-t` |
| Deleting a file in a later `RUN` and expecting a smaller image | The file stays in the lower layer | Create and delete in the **same** `RUN` (page 17) |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Dockerfile** | A text recipe for building an image |
| **Instruction** | One line of the recipe, such as `FROM` or `RUN` |
| **Build** | Following the recipe to produce an image |
| **Build context** | The folder whose files the build may use |
| **Layer** | A read-only slice of files created by `RUN`, `COPY` or `ADD` |
| **Build cache** | Saved results of steps, reused when nothing changed |
| **Build time / run time** | When the image is made, and when a container runs from it |
| **BuildKit** | The modern builder inside Docker |

---

## 12. Try it yourself

1. Create a folder with the `hello.sh` and `Dockerfile` from section 2. Build it with `docker build -t hello:1 .` and run it.
2. Build again with no changes. Which steps say `CACHED`? Is the image ID the same?
3. Change one word in `hello.sh`. Build with `--progress=plain`. Which steps ran again?
4. Run `docker history` on your image. Which rows have `0B`? Why?
5. Move the `COPY` line **above** a `RUN echo hi` line. Change `hello.sh`. Compare which steps rebuild with the original order.
6. Break the Dockerfile on purpose (`COPY nofile.txt /x`) and read the error.
7. Build the same Dockerfile with `-t hello:a -t hello:b`. Show that both names have the same image ID.
8. **Clean up:** remove your test images with `docker rmi`.

---

## 13. Quick recap

- A **Dockerfile** is a recipe. `docker build -t NAME:TAG .` follows it and produces an image.
- The final `.` is the **build context**. `COPY` can only use files inside it.
- `RUN`, `COPY` and `ADD` each add a **layer**. Settings instructions such as `CMD` add **no layer**.
- The **cache** reuses unchanged steps. When one step changes, **it and every later step** are rebuilt.
- So put what **rarely changes first** and what **changes often last**.
- `RUN` happens at **build time, once**. `CMD` happens at **run time, every time**.

**Next page:** [16 `FROM`](16-FROM.md)
