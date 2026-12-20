# `WORKDIR`

> **Before this page:** you have read page [19](19-ADD.md). You have used `WORKDIR /app` in examples without a full explanation.
>
> **By the end of this page** you can set the working directory of an image, explain why `RUN cd` does not work as expected, predict where a relative `COPY` lands, and avoid the permission trap when `WORKDIR` and `USER` are used together.

---

## 1. What `WORKDIR` does

`WORKDIR` sets the **current directory** for every instruction that comes after it, and for the **running container**. If the directory does not exist, Docker **creates it**.

```dockerfile
WORKDIR /app
```

| Instructions that use it | How |
|--------------------------|-----|
| `RUN` | The command runs in this directory |
| `COPY` and `ADD` | A **relative destination** is relative to it |
| `CMD` and `ENTRYPOINT` | The command starts in this directory |
| `docker run`, `docker exec` | The container's process starts in it |

---

## 2. Without `WORKDIR`, everything lands in `/`

If you never set a working directory, it is the root of the filesystem:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY note.txt .
```

**Command:**
```bash
docker build -q -t docs-wd4 . > /dev/null
docker run --rm docs-wd4 ls /note.txt
```
**Sample Output:**
```text
/note.txt
```

`note.txt` is now loose in `/`, next to `bin`, `etc` and `usr`. That works, but it clutters the system folders. An application should have **its own folder**.

---

## 3. Using `WORKDIR`

**Input file** (`note.txt`):
```text
hello
```

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN pwd
WORKDIR /app
RUN pwd
COPY note.txt .
WORKDIR src
WORKDIR utils
RUN pwd
CMD ["pwd"]
```

**Command:**
```bash
docker build --progress=plain --no-cache -t docs-wd1 .
```
**Sample Output** (only the lines printed by the three `RUN pwd` steps):
```text
#6 0.176 /
#8 0.230 /app
#12 0.176 /app/src/utils
```

**Command:**
```bash
docker run --rm docs-wd1
docker run --rm docs-wd1 ls -la /app
```
**Sample Output:**
```text
/app/src/utils
total 20
drwxr-xr-x    1 root     root          4096 Dec 16 18:04 .
drwxr-xr-x    1 root     root          4096 Dec 16 18:04 ..
-rw-r--r--    1 root     root             6 Dec 16 18:04 note.txt
drwxr-xr-x    1 root     root          4096 Dec 16 18:04 src
```

What happened, step by step:

| Instruction | Working directory afterwards | Note |
|-------------|------------------------------|------|
| (none yet) | `/` | The default |
| `WORKDIR /app` | `/app` | Created, because it did not exist |
| `COPY note.txt .` | `/app` | `.` means "the current directory", so the file is `/app/note.txt` |
| `WORKDIR src` | `/app/src` | **Relative** to the previous `WORKDIR` |
| `WORKDIR utils` | `/app/src/utils` | Relative again. Each relative `WORKDIR` builds on the last |

**Read the diagram:** the working directory moves with each `WORKDIR` and stays there. The last value is where your container starts.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["start<br/>in /"] --> B["WORKDIR /app<br/>now in /app"]
    B --> C["WORKDIR src<br/>now in /app/src"]
    C --> D["WORKDIR utils<br/>now in /app/src/utils"]
    classDef a fill:#E5E7E9,stroke:#566573,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef c fill:#D5F5E3,stroke:#1E8449,color:#000
    class A a
    class B,C b
    class D c
```

> **Use absolute paths** (`/app`) for the first `WORKDIR`, and avoid chains of relative ones. They are easy to get wrong. Notice above: `note.txt` is in `/app`, but the container starts in `/app/src/utils`, so `cat note.txt` there fails.

`WORKDIR` adds **no size** to the image (it only changes a setting):

**Command:**
```bash
docker history docs-wd1 --format 'table {{.Size}}\t{{.CreatedBy}}' | cut -c1-60
```
**Sample Output:**
```text
SIZE      CREATED BY
0B        CMD ["pwd"]
0B        RUN /bin/sh -c pwd # buildkit
0B        WORKDIR /app/src/utils
0B        WORKDIR /app/src
6B        COPY note.txt . # buildkit
0B        RUN /bin/sh -c pwd # buildkit
0B        WORKDIR /app
0B        RUN /bin/sh -c pwd # buildkit
0B        CMD ["/bin/sh"]
7.81MB    ADD alpine-minirootfs-3.20.10-x86_64.tar.gz …
```

---

## 4. Why `RUN cd` does not work

Many people write `RUN cd /app` hoping to change directory for later steps. It does not work: **each `RUN` starts fresh** in the working directory set by `WORKDIR` (or `/`).

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN mkdir /data && cd /data
RUN pwd
```

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output** (the line printed by `RUN pwd`):
```text
#6 0.254 /
```

The `cd /data` only lasted until the end of that `RUN`. The next `RUN` began in `/` again.

| You want | Wrong | Right |
|----------|-------|-------|
| Run one command in a folder | `RUN cd /app` then `RUN ls` | `WORKDIR /app` then `RUN ls` |
| Run a **single** command in another folder | | `RUN cd /app && make` (the `cd` and `make` share one `RUN`) |

---

## 5. Overriding at run time

`docker run -w` (or `--workdir`) changes the directory for **one container**:

**Command:**
```bash
docker run --rm -w /tmp docs-wd1 pwd
```
**Sample Output:**
```text
/tmp
```

`docker exec -w /path` does the same for an extra command in a running container (page 09). If the folder does not exist, Docker creates it at start-up.

You can see the setting stored in the image:

**Command:**
```bash
docker inspect -f '{{.Config.WorkingDir}}' docs-wd1
```
**Sample Output:**
```text
/app/src/utils
```

---

## 6. Variables in `WORKDIR`

`WORKDIR` understands variables set with `ENV` (page 21) or `ARG` (page 22):

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENV APP_HOME=/srv/myapp
WORKDIR $APP_HOME/bin
CMD ["pwd"]
```

**Command:**
```bash
docker build -q -t docs-wd3 . > /dev/null
docker run --rm docs-wd3
```
**Sample Output:**
```text
/srv/myapp/bin
```

---

## 7. The trap: `WORKDIR`, `USER` and permissions

The directory `WORKDIR` creates is owned by whoever is the **current `USER`** at that moment (with the default BuildKit builder). The order of the two instructions therefore matters.

**Order 1: `WORKDIR` first, then `USER`.** The folder belongs to **root**, and the app user cannot write to it.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN adduser -D appuser
WORKDIR /home/appuser/app
USER appuser
RUN touch /home/appuser/app/test.txt
```

**Sample Output:**
```text
#7 0.278 touch: /home/appuser/app/test.txt: Permission denied
#7 ERROR: process "/bin/sh -c touch /home/appuser/app/test.txt" did not complete successfully: exit code: 1
```

**Order 2: `USER` first, then `WORKDIR`.** The folder belongs to `appuser`.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN adduser -D appuser
USER appuser
WORKDIR /home/appuser/app
RUN touch test.txt && ls -ld .
```

**Sample Output** (the line printed by `ls`):
```text
#7 0.258 drwxr-sr-x    1 appuser  appuser       4096 Dec 16 18:04 .
```

The same applies to other folders. Two safe patterns:

```dockerfile
# Pattern A: USER first, then WORKDIR
USER appuser
WORKDIR /app

# Pattern B: WORKDIR as root, then fix the owner explicitly
WORKDIR /app
RUN chown appuser:appuser /app
USER appuser
```

Remember also that `COPY` always creates files owned by **root**, even after `USER` (page 24). Use `COPY --chown=...`.

---

## 8. Good habits

| Habit | Why |
|-------|-----|
| Always set `WORKDIR` for an application | Keeps the app's files together and out of `/` |
| Use an **absolute** path for the first `WORKDIR` | A relative one is relative to the base image's `WORKDIR`, which you may not know |
| Use `WORKDIR` instead of `RUN cd` | It really persists |
| Use `WORKDIR` instead of `RUN mkdir` + `cd` | It creates the folder for you |
| Put `WORKDIR` **before** `COPY` | So `COPY . .` lands in the right place |
| Choose conventional folders | `/app` (or `/usr/src/app`) for applications |

---

## 9. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `RUN cd /app` | The directory change is lost after that step | `WORKDIR /app` |
| Forgetting `WORKDIR`, then `COPY . .` | Your project spills into `/` | Set `WORKDIR` first |
| Chains of relative `WORKDIR`s | A path you did not expect | Use absolute paths |
| `WORKDIR` before `USER` and then writing as the user | `Permission denied` | `USER` first, or `chown` |
| Expecting `WORKDIR` to change where files already copied are | It only affects **later** steps | Order the instructions correctly |
| A `WORKDIR` inside a `RUN` shell (`RUN WORKDIR /app`) | `WORKDIR: not found` | `WORKDIR` is an instruction, not a shell command |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Working directory** | The folder a process starts in |
| **Absolute path** | Starts with `/`, such as `/app` |
| **Relative path** | Does not start with `/`. It builds on the working directory |
| **`pwd`** | A command that prints the working directory |

---

## 11. Try it yourself

1. Build an image with `WORKDIR /app`, `COPY . .` and `CMD ["ls"]`. Run it. Where are your files?
2. Remove the `WORKDIR` and build again. Where are your files now?
3. Write `RUN cd /tmp` followed by `RUN pwd` and show that the directory is `/`. Fix it with `WORKDIR`.
4. Use `docker run -w /etc IMAGE pwd`. Which value wins, yours or the image's?
5. Create a user and put `WORKDIR` before and after `USER`. Which order lets the user write files? Check with `ls -ld`.
6. Use an `ENV` variable inside `WORKDIR` and show the result with `docker inspect`.
7. **Clean up:** remove your test images.

---

## 12. Quick recap

- `WORKDIR` sets the directory for **later** instructions and for the **container**. It creates the folder if needed.
- Relative `COPY`/`ADD` destinations, `RUN`, `CMD` and `ENTRYPOINT` all use it.
- **`RUN cd` does not persist.** Use `WORKDIR`.
- `docker run -w` and `docker exec -w` override it.
- `WORKDIR` creates folders owned by the **current `USER`**. Put `USER` first, or `chown` the folder.
- It adds **no size** to the image.

**Next page:** [21 `ENV`](21-ENV.md)
