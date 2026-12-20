# `ONBUILD`

> **Before this page:** you have read page [31](31-STOPSIGNAL.md). Every instruction so far ran **when you built that image**.
>
> **By the end of this page** you can create a base image that runs instructions **later, when someone else builds on top of it**, explain how triggers are stored and fired, and judge when this feature helps and when it hides too much.

---

## 1. What `ONBUILD` does

`ONBUILD` adds a **trigger** to an image: an instruction that does **not** run now. It is stored inside the image and runs **when another Dockerfile uses this image in its `FROM` line**, right after that `FROM`.

```dockerfile
ONBUILD INSTRUCTION arguments
```

It is a way for a **base image author** to say: "whoever builds on this image should automatically get these steps."

| | Normal instruction | `ONBUILD` instruction |
|--|--------------------|-----------------------|
| Runs when | This image is built | A **child** image is built `FROM` this one |
| Appears in | This image's layers | The **child's** layers |
| Stored in this image as | A layer or setting | A **list of triggers** in the config |

---

## 2. A complete example

There are two Dockerfiles, in two folders, built one after the other.

### 2.1 The base image

**Input file** (`base/Dockerfile`):
```dockerfile
FROM alpine:3.20
WORKDIR /app
ONBUILD COPY . /app
ONBUILD RUN echo "trigger: building the child, found $(ls /app | wc -l) file(s)"
CMD ["sh", "-c", "cat /app/message.txt"]
```

The two `ONBUILD` lines are triggers.

**Command:**
```bash
cd base
docker build --progress=plain -t docs-onbase .
```
**Sample Output** (the steps):
```text
#4 [1/2] FROM docker.io/library/alpine:3.20
#5 [2/2] WORKDIR /app
```

Only **two** steps ran: `FROM` and `WORKDIR`. The `ONBUILD` lines did **not** run. Let's see where they went:

**Command:**
```bash
docker image inspect docs-onbase -f '{{json .Config.OnBuild}}'
```
**Sample Output:**
```text
["COPY . /app","RUN echo \"trigger: building the child, found $(ls /app | wc -l) file(s)\""]
```

They are stored in the image's configuration as a **list of text instructions**. They add no layers and no size. Running this image does **nothing special** (it has no triggers to fire at run time):

**Command:**
```bash
docker run --rm docs-onbase
```
**Sample Output:**
```text
cat: can't open '/app/message.txt': No such file or directory
```

The base has no `message.txt`, so its default `CMD` fails. That file is for a **child** to supply.

### 2.2 The child image

**Input file** (`child/message.txt`):
```text
hello from the child project
```

**Input file** (`child/Dockerfile`):
```dockerfile
FROM docs-onbase
```

The child Dockerfile is **just one line**. Watch the build:

**Command:**
```bash
cd ../child
docker build --progress=plain --no-cache -t docs-onchild .
```
**Sample Output** (the steps):
```text
#4 [1/1] FROM docker.io/library/docs-onbase:latest
#5 [internal] load build context
#6 [2/3] ONBUILD COPY . /app
#7 [3/3] ONBUILD RUN echo "trigger: building the child, found $(ls /app | wc -l) file(s)"
#7 0.185 trigger: building the child, found 2 file(s)
```

Right after `FROM`, Docker ran the **two stored triggers** as steps 2 and 3, as if they had been written in the child's Dockerfile. The `COPY . /app` copied the **child's** folder (`message.txt` and the `Dockerfile`: two files, as the `RUN` reports).

**Command:**
```bash
docker run --rm docs-onchild
```
**Sample Output:**
```text
hello from the child project
```

**Read the diagram.** The triggers are saved in the base image during its build, and fire during the child's build.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Build the base<br/>ONBUILD lines<br/>are only stored"] --> B["Base image<br/>OnBuild triggers<br/>saved in the config"]
    B --> C["Child Dockerfile<br/>FROM base"]
    C --> D["Triggers fire<br/>right after FROM"]
    D --> E["Child image<br/>has the extra layers"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef c fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,C a
    class B b
    class D,E c
```

---

## 3. Triggers fire once, for the direct child only

A trigger is **not passed on**. The child image has no `OnBuild` list of its own.

**Command:**
```bash
docker image inspect docs-onchild -f 'onbuild={{json .Config.OnBuild}}'
```
**Sample Output:**
```text
onbuild=null
```

A grandchild (`FROM docs-onchild`) does **not** run the triggers again:

**Input file** (`Dockerfile`):
```dockerfile
FROM docs-onchild
RUN echo "grandchild build"
```

**Sample Output** (the steps):
```text
#4 [1/2] FROM docker.io/library/docs-onchild:latest
#5 [2/2] RUN echo "grandchild build"
```

Only `FROM` and the grandchild's own `RUN`: no trigger lines.

---

## 4. What can go wrong

### 4.1 The triggers use the child's context

The `COPY . /app` trigger copies **whatever is in the child's build folder**. With an **empty** project it still "works", and copies the Dockerfile alone:

**Sample Output** (a child folder that contains only its `Dockerfile`):
```text
#7 0.210 trigger: building the child, found 1 file(s)
```

The build succeeds, and **the image is broken**: there is no `message.txt`. The base image cannot check what the child supplies, so mistakes show up **late**.

### 4.2 Some instructions are not allowed

`ONBUILD` cannot trigger `FROM` (or another `ONBUILD`):

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ONBUILD FROM alpine
```

**Sample Output:**
```text
ERROR: failed to solve: dockerfile parse error on line 2: FROM isn't allowed as an ONBUILD trigger
```

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ONBUILD ONBUILD RUN echo hi
```

**Sample Output:**
```text
ERROR: failed to solve: dockerfile parse error on line 2: Chaining ONBUILD via `ONBUILD ONBUILD` isn't allowed
```

(`MAINTAINER` is not allowed either.)

### 4.3 Surprising behaviour

The person who writes `FROM docs-onbase` sees **one line** in their Dockerfile. They have no idea that a `COPY` and a `RUN` will run unless they inspect the base image. That makes builds harder to read and debug.

```bash
docker image inspect BASE -f '{{json .Config.OnBuild}}'
```

is the way to check whether a base image has triggers.

---

## 5. Where it was used, and why it fell out of fashion

Historically, language-specific images used `ONBUILD` so that a Dockerfile could be as short as one line. The official `node:onbuild`, `python:onbuild` and `ruby:onbuild` tags, for example, copied your code and ran `npm install` or `pip install` automatically. These variants were **deprecated and removed**, because:

| Problem | Why it hurt |
|---------|-------------|
| **Hidden steps** | A reader cannot see what the build does |
| **Inflexibility** | You could not change the order, add an option or skip a step |
| **Cache problems** | Copying the whole project **before** installing dependencies breaks the caching rule from page 18 |
| **Hard to debug** | Errors come from lines that are not in your file |
| **Multi-stage builds** | They give reuse with **visible** steps |

Today, reuse is usually done with **explicit** Dockerfiles: a shared base image with the tools installed, and a short child Dockerfile that spells out its own `COPY` and `RUN` lines. Or with **multi-stage builds** (page 34).

---

## 6. When `ONBUILD` still makes sense

| Situation | Why it can be fine |
|-----------|--------------------|
| A **platform team** provides a base image for many teams, and all must run the same security or packaging step | One place defines it |
| **Build tool images** for a pipeline, where a "standard build" is the whole point | Intentional |
| Teaching and demonstrations | Shows how images can carry behaviour |

If you do use it:

- **Document the triggers** clearly in the base image's README.
- **Use `LABEL`** to note it: `LABEL com.example.onbuild="copies the project to /app and installs dependencies"`.
- Keep triggers **few and simple**.
- **Fail loudly** when something is missing (a `RUN test -f ...` trigger that checks the child supplied what the base expects).

For example, a base that validates its child:

```dockerfile
ONBUILD COPY . /app
ONBUILD RUN test -f /app/message.txt || (echo "ERROR: your project must contain message.txt" && exit 1)
```

---

## 7. How to see everything the child build will do

Before building a child, find out what triggers its base has:

**Command:**
```bash
docker image inspect docs-onbase -f '{{range .Config.OnBuild}}{{println .}}{{end}}'
```
**Sample Output:**
```text
COPY . /app
RUN echo "trigger: building the child, found $(ls /app | wc -l) file(s)"
```

Also, `docker history` of the **base** does **not** show them, because they are not layers. Only the config does.

---

## 8. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Expecting `ONBUILD` to run when the **base** is built | It only stores the trigger | It runs in the **child's** build |
| Expecting it to run at **container start** | It never does | Use `CMD` or `ENTRYPOINT` |
| Expecting grandchildren to run the triggers | They do not | Re-declare, or use a different design |
| `ONBUILD COPY . /app` with files missing in the child | A silently broken image | Add a checking trigger |
| `ONBUILD FROM`, `ONBUILD ONBUILD` | Parse error | Not allowed |
| Hiding important build steps in triggers | Hard to read and debug | Put steps in the child's Dockerfile |
| `ONBUILD COPY . .` placed before the dependency install | Broken cache | Order for the cache (page 18) |
| Not knowing a base image has triggers | Strange extra steps in your build | `docker image inspect -f '{{json .Config.OnBuild}}'` |
| Forgetting the trigger runs in the **child's** build context | Files from the base's folder are not there | Remember the context is the child's |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Trigger** | An instruction stored by `ONBUILD`, to run later |
| **Base image** | The image others build `FROM` |
| **Child image** | An image built `FROM` another one |
| **`OnBuild`** | The config field that holds the triggers |
| **Hidden step** | A build action that is not visible in the child's Dockerfile |

---

## 10. Try it yourself

1. Build the base and child images from section 2. Watch the trigger lines in the child build.
2. Run `docker image inspect -f '{{json .Config.OnBuild}}'` on the base and the child. Compare.
3. Build a grandchild. Do the triggers fire again?
4. Make a child folder with **no** `message.txt` and run it. What do you see? Add a checking trigger to the base to catch it, and rebuild both.
5. Try `ONBUILD FROM alpine` and read the error.
6. Look at `docker image inspect` for any official image you use. Does it have triggers?
7. Rewrite the same example **without** `ONBUILD`: a normal base image and a child Dockerfile with explicit `COPY` and `RUN`. Which is easier to read?
8. **Clean up:** remove your test images.

---

## 11. Quick recap

- `ONBUILD INSTRUCTION` stores a **trigger** in the image. It does not run when the image itself is built.
- The trigger runs when another Dockerfile starts **`FROM`** this image, right after the `FROM` line, using the **child's** build context.
- Triggers affect only the **direct child**. They are not inherited further.
- `FROM`, `ONBUILD` and `MAINTAINER` cannot be triggers.
- It hides build steps, so most teams now prefer **explicit child Dockerfiles** or **multi-stage builds**.
- See an image's triggers with `docker image inspect -f '{{json .Config.OnBuild}}'`.

---

## 12. You have finished the instruction pages

You now know every Dockerfile instruction: `FROM`, `RUN`, `COPY`, `ADD`, `WORKDIR`, `ENV`, `ARG`, `EXPOSE`, `USER`, `CMD`, `ENTRYPOINT`, `HEALTHCHECK`, `VOLUME`, `LABEL`, `SHELL`, `STOPSIGNAL` and `ONBUILD`. The next pages combine them into **good builds**: cache, `.dockerignore`, multi-stage builds, small and secure images, and registries.

**Next page:** [33 Layer caching and `.dockerignore`](33-layer-caching-and-dockerignore.md)
