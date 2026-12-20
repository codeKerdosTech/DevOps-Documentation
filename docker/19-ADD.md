# `ADD`

> **Before this page:** you have read page [18](18-COPY.md) and know how `COPY` works.
>
> **By the end of this page** you can explain what `ADD` does that `COPY` does not, use it to unpack a local archive, download a file with a checksum, fetch a Git repository, and explain why most Dockerfiles should still use `COPY`.

---

## 1. What `ADD` does

`ADD` looks like `COPY`: it puts files into the image. It has **extra abilities**, and those extras are exactly why it is easy to misuse.

```dockerfile
ADD [--chown=USER:GROUP] [--chmod=MODE] [--checksum=ALGORITHM:HASH] SOURCE... DESTINATION
```

| Source you give | What `ADD` does |
|-----------------|-----------------|
| A **file or folder** from the build context | Copies it, exactly like `COPY` |
| A **local `tar` archive** (`.tar`, `.tar.gz`, `.tgz`, `.tar.bz2`, `.tar.xz`) | **Unpacks it** into the destination |
| A **URL** (`https://...`) | **Downloads** the file into the destination |
| A **Git repository URL** (`https://...git`) | **Clones** the repository into the destination |

**Read the diagram:** one instruction, four different behaviours, chosen by the kind of source.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["ADD source dest"] --> B{"What is<br/>the source?"}
    B -- "plain file or folder" --> C["Copied<br/>same as COPY"]
    B -- "local tar archive" --> D["Unpacked<br/>into dest"]
    B -- "https URL" --> E["Downloaded<br/>as one file"]
    B -- "git URL" --> F["Repository<br/>cloned into dest"]
    classDef q fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef r fill:#D5F5E3,stroke:#1E8449,color:#000
    class B q
    class A a
    class C,D,E,F r
```

---

## 2. A local file: the same as `COPY`

**Input file** (`config.txt`):
```text
port=8080
```

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ADD config.txt /etc/config.txt
```

This gives exactly the result `COPY config.txt /etc/config.txt` would. Nothing special happens, so there is no reason to prefer `ADD` here.

---

## 3. A local archive is unpacked automatically

Let's say we have an archive `app.tar.gz` that contains this folder:

```text
app/
app/main.txt
app/lib/
app/lib/util.txt
```

**Command** (to see what is inside):
```bash
tar tzf app.tar.gz
```
**Sample Output:**
```text
app/
app/main.txt
app/lib/
app/lib/util.txt
```

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ADD config.txt /etc/config.txt
ADD app.tar.gz /opt/
COPY app.tar.gz /opt/copied/
```

**Command:**
```bash
docker build -q -t docs-add1 . > /dev/null
docker run --rm docs-add1 find /etc/config.txt /opt | sort
```
**Sample Output:**
```text
/etc/config.txt
/opt
/opt/app
/opt/app/lib
/opt/app/lib/util.txt
/opt/app/main.txt
/opt/copied
/opt/copied/app.tar.gz
```

Compare the two archive lines:

| Instruction | Result |
|-------------|--------|
| `ADD app.tar.gz /opt/` | The archive was **unpacked**: `/opt/app/main.txt` exists. The `.tar.gz` file itself is **not** in the image |
| `COPY app.tar.gz /opt/copied/` | The archive was **copied as one file**: `/opt/copied/app.tar.gz` |

This is the one genuine use of `ADD` that `COPY` cannot match: unpacking a tarball **without** a separate `RUN tar -xzf ...` (which would keep the archive in a lower layer). A typical example is a root filesystem or a release bundle.

> **The surprise:** the unpacking is **automatic**. If you `ADD` a `.tar.gz` that you wanted to **keep as a file**, `ADD` silently unpacks it. Use `COPY` when you want the archive itself.

---

## 4. A URL is downloaded

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ADD https://raw.githubusercontent.com/moby/moby/master/README.md /downloads/
```

**Command:**
```bash
docker build -t docs-add2 .
docker run --rm docs-add2 ls -l /downloads
docker run --rm docs-add2 head -2 /downloads/README.md
```
**Sample Output:**
```text
total 8
-rw-------    1 root     root          5487 Jan  1  1970 README.md
The Moby Project
================
```

Notice three details:

- The file name comes from the **last part of the URL** (`README.md`), because the destination `/downloads/` ends with `/`.
- The permissions are `-rw-------` (**600**): readable only by root. A non-root user cannot read it. Add `--chmod=644` when needed.
- The date is `1970` (a zero timestamp). Downloaded files carry no useful time.

### 4.1 A downloaded archive is **not** unpacked

Automatic unpacking applies to **local** archives only. A remote archive stays a single file.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ADD https://github.com/docker-library/hello-world/archive/refs/heads/master.tar.gz /remote/
```

**Command:**
```bash
docker build -q -t docs-add6 . > /dev/null
docker run --rm docs-add6 ls -l /remote
```
**Sample Output:**
```text
total 28
-rw-------    1 root     root         26792 Jan  1  1970 master.tar.gz
```

So `ADD <url-to-archive>` followed by `RUN tar -xzf ...` leaves the archive in the image forever. A better pattern is a **single `RUN`** that downloads, unpacks and removes it in one layer (page 17):

```dockerfile
RUN wget -q https://example.com/tool.tar.gz \
    && tar -xzf tool.tar.gz -C /opt \
    && rm tool.tar.gz
```

---

## 5. Verify a download: `--checksum`

A URL's content can change, and a compromised server can serve something else. `--checksum` makes the build **fail** unless the downloaded file has the hash you expect.

**Command** (find the real hash once, outside Docker):
```bash
curl -sL https://raw.githubusercontent.com/moby/moby/master/README.md | sha256sum
```
**Sample Output:**
```text
97dff8df1c816b0c115f7fcd976bbaaf9106edc0f5d8c8559c74a6bcac285b04  -
```

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ADD --checksum=sha256:97dff8df1c816b0c115f7fcd976bbaaf9106edc0f5d8c8559c74a6bcac285b04 \
    https://raw.githubusercontent.com/moby/moby/master/README.md /downloads/README.md
```

The build succeeds. Now use a **wrong** hash:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ADD --checksum=sha256:0000000000000000000000000000000000000000000000000000000000000000 \
    https://raw.githubusercontent.com/moby/moby/master/README.md /downloads/README.md
```

**Command:**
```bash
docker build .
```
**Sample Output:**
```text
#5 ERROR: digest mismatch sha256:97dff8df1c816b0c115f7fcd976bbaaf9106edc0f5d8c8559c74a6bcac285b04: sha256:0000000000000000000000000000000000000000000000000000000000000000
ERROR: failed to solve: digest mismatch sha256:97dff8df1c816b0c115f7fcd976bbaaf9106edc0f5d8c8559c74a6bcac285b04: sha256:0000000000000000000000000000000000000000000000000000000000000000
```

(The first hash in the error is the **real** hash of what was downloaded. The second is the one you wrote.) With a checksum, a changed or tampered file stops the build. **Always use `--checksum` when you `ADD` a URL**, apart from throw-away experiments. The file will not change under you, and a changed upstream file becomes a loud error instead of a silent surprise.

---

## 6. A Git repository

If the source is a Git URL ending in `.git`, BuildKit clones it.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ADD https://github.com/docker-library/hello-world.git /src
```

**Command:**
```bash
docker build -q -t docs-add5 . > /dev/null
docker run --rm docs-add5 ls -a /src
```
**Sample Output** (the first lines):
```text
.
..
.dockerignore
.gitattributes
.github
.gitignore
Dockerfile-linux.template
Dockerfile-windows.template
```

You can pick a branch, tag or commit with `#`: `ADD https://github.com/org/repo.git#v1.2.0 /src`. By default the `.git` folder is **not** kept. (Add `--keep-git-dir=true` if you need the history.)

This is handy for fetching a **pinned version** of source code to build. For private repositories you need credentials, and these must never be baked into the image (page 35).

---

## 7. `--chown` and `--chmod`

They work exactly as in `COPY` (page 18). They are especially useful with `ADD` of a URL, because of the default `600` permissions:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN adduser -D appuser
ADD --chown=appuser:appuser --chmod=640 config.txt /home/appuser/config.txt
```

**Command:**
```bash
docker build -q -t docs-add7 . > /dev/null
docker run --rm docs-add7 ls -l /home/appuser/config.txt
```
**Sample Output:**
```text
-rw-r-----    1 appuser  appuser         10 Dec 16 18:04 /home/appuser/config.txt
```

---

## 8. `ADD` or `COPY`?

Docker's own best-practice guidance is short: **use `COPY` unless you specifically need an `ADD` feature.**

| You want to... | Use |
|----------------|-----|
| Copy files from your project | **`COPY`** |
| Unpack a **local** tar archive into the image | `ADD` |
| Download a file and **verify it** | `ADD --checksum=...` (or `RUN curl` with a checksum check) |
| Fetch a Git repository at a fixed version | `ADD <git url>#<ref>` |
| Download something and **install it**, then clean up | `RUN curl ... && ... && rm ...` (one layer) |

Why prefer `COPY` for ordinary files?

- **It says what it does.** Readers know `COPY` copies, and do not have to check whether the source is an archive.
- **No surprises.** `ADD` never unpacks something you meant to keep.
- **Safer.** `ADD` with a URL downloads from the network during the build. An unverified download is a **supply-chain risk**.

---

## 9. The cache and `ADD`

For local sources, the cache works like `COPY`: it depends on the **file contents**. For a **URL** without `--checksum`, Docker cannot easily know that the remote content changed, so a rebuild may reuse the old download. Another reason to pin with `--checksum`, and to use a versioned URL.

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Using `ADD` for ordinary files | Works, but hides intent | Use `COPY` |
| `ADD app.tar.gz /app/` when you wanted the archive file | It is **unpacked** | Use `COPY` |
| `ADD <url>.tar.gz /x/` expecting it to unpack | It stays a single `.tar.gz` file | `RUN` a download-and-unpack in one step |
| `ADD <url>` with no checksum | An unverified download, and an unreliable cache | Add `--checksum=sha256:...` |
| A downloaded file unreadable by the app user | It is `600`, owned by root | `--chmod=644` and `--chown` |
| Expecting `ADD` to keep `.git` | It is removed by default | `--keep-git-dir=true` |
| `ADD` and then `RUN rm` of the big file | The file stays in the lower layer | Download and delete in **one** `RUN`, or use a multi-stage build (page 34) |
| Putting a token in the URL | It is stored in the image's history | Use a build secret (page 35) |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Auto-extraction** | `ADD` unpacking a local tar archive by itself |
| **Checksum** | A hash of a file, used to confirm it is the expected content |
| **`sha256`** | The hash algorithm used in checksums here |
| **Supply chain** | Everything you download and trust when you build |
| **Pinning** | Fixing a version, tag or hash so it cannot change silently |

---

## 12. Try it yourself

1. Create `app.tar.gz` from a small folder. Build one image with `ADD app.tar.gz /opt/` and another with `COPY app.tar.gz /opt/`. Compare `find /opt` in each.
2. `ADD` a file from a URL. Check its permissions with `ls -l`. Add `--chmod=644` and compare.
3. Compute the `sha256sum` of a downloaded file, then add `--checksum` to the `ADD`. Then change one digit of the hash and read the error.
4. Use `ADD` with a Git URL and a tag (`#v1.0.0`, or any tag from a repository you know). Check the files.
5. Write a `RUN` that downloads an archive, unpacks it and deletes it in one layer. Compare the image size with `ADD` of the same URL followed by `RUN tar`.
6. **Clean up:** remove your test images.

---

## 13. Quick recap

- `ADD` is `COPY` plus: it **unpacks local tar archives**, **downloads URLs** and **clones Git repositories**.
- A **remote archive is not unpacked**. A **local archive always is**.
- Downloaded files have `600` permissions and root ownership. Use `--chmod` and `--chown`.
- **`--checksum=sha256:...`** makes a download verifiable. Use it every time.
- For ordinary files, use **`COPY`**. Reach for `ADD` only when you need one of its extras.

**Next page:** [20 `WORKDIR`](20-WORKDIR.md)
