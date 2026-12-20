# `COPY`

> **Before this page:** you have read page [17](17-RUN.md) and know how `RUN` builds layers.
>
> **By the end of this page** you can put your own files into an image, predict **exactly where** they land, set ownership and permissions at copy time, copy between build stages, and order `COPY` lines so the cache works for you.

---

## 1. What `COPY` does

`COPY` takes files from the **build context** (the folder you pass to `docker build`) and puts them into the image as a **new layer**.

```dockerfile
COPY hello.sh /usr/local/bin/hello.sh
```

---

## 2. Syntax

```dockerfile
COPY [--chown=USER:GROUP] [--chmod=MODE] [--from=STAGE] SOURCE... DESTINATION
COPY ["SOURCE", ..., "DESTINATION"]          # JSON form, for paths with spaces
```

| Part | Meaning |
|------|---------|
| `SOURCE` | One or more files or folders **inside the build context**. Wildcards work |
| `DESTINATION` | A path **inside the image**. Absolute, or relative to `WORKDIR` (page 20) |
| `--chown` | Set the owner and group of the copied files |
| `--chmod` | Set the permissions of the copied files |
| `--from` | Copy from another **stage** or image instead of the build context |

---

## 3. Where do the files land?

Most `COPY` confusion is about the destination. We will test it with a small project.

**The project folder** (the build context):
```text
.
├── README.md
├── run.sh
└── src
    ├── app.txt
    ├── app2.log
    └── config
        ├── app.conf
        └── extra.conf
```

### 3.1 One file

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY README.md /docs/README.md
COPY README.md /docs/copy-of-readme.txt
COPY README.md /docs2/
```

**Command:**
```bash
docker build -q -t copy-1 . > /dev/null
docker run --rm copy-1 find /docs /docs2 -type f
```
**Sample Output:**
```text
/docs/README.md
/docs/copy-of-readme.txt
/docs2/README.md
```

| Destination you write | What happens |
|-----------------------|--------------|
| `/docs/README.md` | The file is copied **with that name** |
| `/docs/copy-of-readme.txt` | The file is **copied and renamed** |
| `/docs2/` (ends with `/`) | The destination is a **directory**. The file keeps its name |

Missing folders in the destination are **created automatically**.

> **Always end a directory destination with `/`.** Without it, Docker cannot tell whether you meant a file name or a directory.

### 3.2 A directory: its **contents** are copied

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY src /app
```

**Command:**
```bash
docker build -q -t copy-2 . > /dev/null
docker run --rm copy-2 find /app | sort
```
**Sample Output:**
```text
/app
/app/app.txt
/app/app2.log
/app/config
/app/config/app.conf
/app/config/extra.conf
```

Look at it carefully. The contents of `src` appear **directly in `/app`**. There is no `/app/src`. If you want a folder with the same name, write it into the destination: `COPY src /app/src`.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    S["Context folder<br/>src/app.txt<br/>src/config/app.conf"] -- "COPY src /app" --> D["Image folder<br/>/app/app.txt<br/>/app/config/app.conf"]
    classDef s fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef d fill:#D5F5E3,stroke:#1E8449,color:#000
    class S s
    class D d
```

### 3.3 Wildcards and several sources

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY src/*.txt /txt/
COPY src/config/ /etc/myapp/
COPY src/app.txt src/app2.log /multi/
```

**Command:**
```bash
docker build -q -t copy-3 . > /dev/null
docker run --rm copy-3 find /txt /etc/myapp /multi -type f | sort
```
**Sample Output:**
```text
/etc/myapp/app.conf
/etc/myapp/extra.conf
/multi/app.txt
/multi/app2.log
/txt/app.txt
```

- `src/*.txt` matched only `app.txt`, not `app2.log`.
- `src/config/` copied the **contents** of `config` into `/etc/myapp/`.
- With **several sources**, the destination **must** be a directory ending with `/`.

### 3.4 `COPY . .`: everything

```dockerfile
COPY . /everything
```

copies the **whole build context**, which includes the Dockerfile itself, `.git`, secrets, local `node_modules` and anything else in the folder:

**Sample Output** (with `find /everything -type f`):
```text
/everything/Dockerfile.1
/everything/Dockerfile.2
/everything/Dockerfile.3
/everything/Dockerfile.4
/everything/README.md
/everything/run.sh
/everything/src/app.txt
/everything/src/app2.log
/everything/src/config/app.conf
/everything/src/config/extra.conf
```

The `Dockerfile` files went into the image too. Use a **`.dockerignore`** file to keep unwanted files out (page 33). A small preview:

**Input file** (`.dockerignore`):
```text
Dockerfile*
*.log
src/config
```

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
WORKDIR /app
COPY . .
```

**Command:**
```bash
docker build -q -t copy-12 . > /dev/null
docker run --rm copy-12 find /app -type f | sort
```
**Sample Output:**
```text
/app/.dockerignore
/app/README.md
/app/run.sh
/app/src/app.txt
/app/src/app2.log
```

Two lessons already:

- `Dockerfile*` and `src/config` were left out, as intended.
- `*.log` did **not** exclude `src/app2.log`, because in a `.dockerignore` a pattern without `**/` matches **only in the root folder**. To match at any depth, write `**/*.log`. Page 33 explains the rules.

---

## 4. Permissions: why `RUN chmod` is the wrong tool

Files keep the permissions they have in your build context. A script copied from a Windows folder or a download may not be executable. The common fix is a `RUN chmod +x`. It works, but it **stores the file twice**.

**Input file** (`run.sh`):
```sh
#!/bin/sh
echo "script ran as $(id -un)"
```

**Input file** (`Dockerfile.5`, the old way):
```dockerfile
FROM alpine:3.20
COPY run.sh /run.sh
RUN chmod +x /run.sh
```

**Input file** (`Dockerfile.6`, with `--chmod`):
```dockerfile
FROM alpine:3.20
COPY --chmod=755 run.sh /run.sh
```

**Command:**
```bash
docker build -q -f Dockerfile.5 -t copy-5 . > /dev/null
docker build -q -f Dockerfile.6 -t copy-6 . > /dev/null
docker history copy-5 --format 'table {{.Size}}\t{{.CreatedBy}}' | head -3 | cut -c1-70
docker history copy-6 --format 'table {{.Size}}\t{{.CreatedBy}}' | head -2 | cut -c1-70
```
**Sample Output:**
```text
SIZE      CREATED BY
41B       RUN /bin/sh -c chmod +x /run.sh # buildkit
41B       COPY run.sh /run.sh # buildkit
SIZE      CREATED BY
41B       COPY --chmod=755 run.sh /run.sh # buildkit
```

With `RUN chmod`, the **41-byte script is stored twice**: once by `COPY`, and again in the `RUN` layer, because changing a file's permissions copies it into the new layer. For a tiny script this does not matter. For a **500 MB binary**, it adds **500 MB** to your image.

`--chmod` sets the permissions **while copying**, in a single layer.

**Command:**
```bash
docker run --rm copy-6 /run.sh
docker run --rm copy-6 ls -l /run.sh
```
**Sample Output:**
```text
script ran as root
-rwxr-xr-x    1 root     root            41 Dec 16 17:42 /run.sh
```

`755` means: owner can read, write and execute; everyone else can read and execute. Use `--chmod=644` for ordinary files.

---

## 5. Ownership: `--chown`

By default, copied files are owned by **root** (user ID 0), whatever the owner is on your machine. If your container runs as a non-root user (page 24), that user often needs to own or write the files.

**Input file** (`Dockerfile.7`):
```dockerfile
FROM alpine:3.20
RUN adduser -D appuser
COPY README.md /plain.md
COPY --chown=appuser:appuser README.md /owned.md
USER appuser
```

**Command:**
```bash
docker build -q -f Dockerfile.7 -t copy-7 . > /dev/null
docker run --rm copy-7 ls -l /plain.md /owned.md
```
**Sample Output:**
```text
-rw-r--r--    1 appuser  appuser          7 Dec 16 17:42 /owned.md
-rw-r--r--    1 root     root             7 Dec 16 17:42 /plain.md
```

`--chown=USER:GROUP` set the owner **during the copy**. The alternative, `RUN chown -R ...`, has the same "stored twice" cost as `RUN chmod`. The user must already exist (here, created by `adduser` on the line above), or you can use a number: `--chown=1000:1000`.

---

## 6. Errors

### 6.1 File not found

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY nosuchfile.txt /x
```

**Sample Output:**
```text
#6 ERROR: failed to calculate checksum of ref b6f05f3d-...::tlmtdbzyhn4ew6os12uns7yee: "/nosuchfile.txt": not found
ERROR: failed to solve: failed to compute cache key: failed to calculate checksum of ref b6f05f3d-...::tlmtdbzyhn4ew6os12uns7yee: "/nosuchfile.txt": not found
```

The important part is the end: `"/nosuchfile.txt": not found`. The long ID in the middle is internal. Common reasons: a typo, the file is in `.dockerignore`, or the file is **outside** the context.

### 6.2 A file outside the context

```dockerfile
COPY ../outside.txt /outside.txt
```

**Sample Output:**
```text
ERROR: failed to solve: failed to compute cache key: failed to calculate checksum of ref ...: "/outside.txt": not found
```

You cannot reach **parent folders**. The builder only has the context. To use files from a parent folder, run the build from there and point `-f` at the Dockerfile:

```bash
cd /path/to/parent
docker build -f project/Dockerfile -t myimage .
```

---

## 7. The cache and `COPY`

A `COPY` step is cached by the **content of the files** it copies (and the instruction text). If a copied file changes, **this step and all steps after it** rebuild (page 15).

**Input file** (`Dockerfile.10`):
```dockerfile
FROM alpine:3.20
COPY src/app.txt /app.txt
COPY README.md /README.md
```

**Command** (first build):
```bash
docker build --progress=plain -f Dockerfile.10 -t copy-10 .
```
**Sample Output** (step lines only):
```text
#4 [1/3] FROM docker.io/library/alpine:3.20
#4 CACHED
#6 [2/3] COPY src/app.txt /app.txt
#7 [3/3] COPY README.md /README.md
```

Now change `README.md` only, and build again:

**Command:**
```bash
echo "changed" >> README.md
docker build --progress=plain -f Dockerfile.10 -t copy-10 .
```
**Sample Output:**
```text
#4 [1/3] FROM docker.io/library/alpine:3.20
#6 [2/3] COPY src/app.txt /app.txt
#6 CACHED
#7 [3/3] COPY README.md /README.md
```

The `app.txt` copy was **`CACHED`**, because its file did not change. Only the `README.md` copy ran again.

### 7.1 The most important ordering rule

For real applications, copy the files that **define dependencies** first, install the dependencies, and copy the **source code last**:

```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
CMD ["python", "app.py"]
```

**Read the diagram.** Editing your source code only invalidates the **last** `COPY`. The slow `pip install` stays cached, as long as `requirements.txt` has not changed.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["COPY requirements.txt<br/>changes rarely<br/>cached"] --> B["RUN pip install<br/>slow<br/>cached"]
    B --> C["COPY . .<br/>your code changes<br/>often, rebuilt"]
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef changed fill:#FADBD8,stroke:#B03A2E,color:#000
    class A,B ok
    class C changed
```

If you wrote `COPY . .` **first**, every code edit would invalidate the dependency install, and each build would download all packages again.

---

## 8. `COPY --from`: copy from another stage or image

`--from` takes files from a **different source** instead of your build context.

**Input file** (`Dockerfile.11`):
```dockerfile
FROM alpine:3.20 AS tools
RUN echo "made in stage" > /made.txt

FROM alpine:3.20
COPY --from=tools /made.txt /made.txt
COPY --from=alpine:3.20 /etc/alpine-release /base-release
```

**Command:**
```bash
docker build -q -f Dockerfile.11 -t copy-11 . > /dev/null
docker run --rm copy-11 sh -c 'cat /made.txt /base-release'
```
**Sample Output:**
```text
made in stage
3.20.10
```

| `--from=` value | Takes files from |
|-----------------|------------------|
| A **stage name** (`tools`) | An earlier stage in the same Dockerfile |
| A **number** (`0`) | The stage by its position |
| An **image name** (`alpine:3.20`) | A complete other image, pulled for the copy |

This is the mechanism behind **multi-stage builds**: compile in one stage, and copy only the result into a small final stage (page 34).

---

## 9. `COPY` or `ADD`?

`ADD` looks similar and has extra features, such as downloading URLs and unpacking archives. Those extras can surprise you. The next page explains them. For ordinary files, **use `COPY`**.

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `COPY . .` as the first step | Every code change rebuilds everything after it | Copy dependency files first, code last |
| `COPY . .` with no `.dockerignore` | `.git`, `node_modules`, secrets and the Dockerfile end up in the image | Add a `.dockerignore` (page 33) |
| Several sources without a trailing `/` on the destination | An error | `COPY a b /dest/` |
| Expecting `COPY src /app` to create `/app/src` | Only the **contents** are copied | `COPY src /app/src` |
| `COPY ../file .` | `not found`, because the file is outside the context | Build from a higher folder, with `-f` |
| `RUN chmod` or `RUN chown` after `COPY` | The files are stored twice | `COPY --chmod=...` and `--chown=...` |
| Copying a file that `.dockerignore` excludes | `not found` | Check `.dockerignore` |
| `.dockerignore` pattern `*.log` expected to match everywhere | It matches only in the root | `**/*.log` |
| Copying secrets (`.env`, keys) into an image | Anyone with the image can read them | Keep them out of the context and use secrets mounts |
| Windows line endings in a shell script | `exec ... no such file or directory` (the `\r` is part of the interpreter name) | Save with LF line endings |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Build context** | The folder whose files `COPY` can read |
| **Source / destination** | The path in the context, and the path in the image |
| **`--chown`** | Set the owner of copied files |
| **`--chmod`** | Set the permissions of copied files |
| **`--from`** | Copy from a stage or image, not from the context |
| **`.dockerignore`** | A file that lists what to keep **out** of the build context |
| **Wildcard** | `*` or `?` in a source path |

---

## 12. Try it yourself

1. Create the project folder from section 3 and run each `COPY` variant. Use `find` in the container to check where the files went.
2. Predict, before running it, what `COPY src /app` and `COPY src /app/src` give. Then check.
3. Copy `run.sh` with `RUN chmod +x` and with `--chmod=755`. Compare `docker history`. Which is bigger?
4. Create a user in the image and copy a file with `--chown`. Verify with `ls -l`.
5. Write a Dockerfile that copies two files in separate `COPY` lines. Build it, change **only the second** file, and build again. Which step is `CACHED`?
6. Add `.dockerignore` with `**/*.log` and show that `app2.log` is gone from the image.
7. Try `COPY ../something .` and read the error.
8. **Clean up:** remove your test images.

---

## 13. Quick recap

- `COPY SOURCE DEST` copies files from the **build context** into the image as one layer.
- A directory source copies its **contents**. End a directory destination with `/`.
- Use `--chmod` and `--chown` instead of a `RUN chmod` or `RUN chown`, which store files **twice**.
- `COPY` cannot reach outside the context. Use `.dockerignore` to keep the wrong files out.
- **Cache order:** dependency files first, install, source code last.
- `COPY --from=stage` takes files from another stage. It is the heart of **multi-stage builds**.

**Next page:** [19 `ADD`](19-ADD.md)
