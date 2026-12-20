# `USER`

> **Before this page:** you have read page [23](23-EXPOSE.md). Every container you have run so far ran as `root`.
>
> **By the end of this page** you can run an application as an ordinary user, create that user safely, give it the files it needs, override the user at run time, and explain why this is one of the most valuable security habits for images.

---

## 1. What `USER` does

`USER` sets which **user** (and optionally group) runs the **later `RUN` steps** and the **container's main process**.

```dockerfile
USER appuser
USER appuser:appgroup
USER 10001
USER 10001:10001
```

If you never write `USER`, everything runs as **`root`**.

**Command:**
```bash
docker run --rm alpine:3.20 id
```
**Sample Output:**
```text
uid=0(root) gid=0(root) groups=0(root),1(bin),2(daemon),3(sys),4(adm),6(disk),10(wheel),11(floppy),20(dialout),26(tape),27(video)
```

---

## 2. Why root is a problem

Root inside a container is not the same as root on the host: it is confined by the namespaces and capabilities from page 02. But it is still **more power than the application needs**.

| If the app runs as root and is compromised... | If it runs as a normal user... |
|----------------------------------------------|---------------------------------|
| It can change any file in the container | It can change only files it owns |
| It can install tools (`apk add`, `apt-get`) | It cannot |
| A kernel or runtime bug can lead to host root more easily | The attacker needs one more step |
| Files it writes to a bind mount are owned by **root on the host** | They are owned by an ordinary user |
| Many security checks and Kubernetes policies **reject** it | Accepted |

**Principle of least privilege:** give a program only the rights it needs to do its job.

---

## 3. Create a user and switch to it

`USER` does not create users. The user must **already exist** in the image (or you may use a number).

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN addgroup -S appgroup && adduser -S -G appgroup -u 10001 appuser
USER appuser
CMD ["sh", "-c", "id; whoami; echo home=$HOME; pwd"]
```

The `RUN` line is **Alpine's** syntax:

| Flag | Meaning |
|------|---------|
| `addgroup -S appgroup` | Create a **system** group |
| `adduser -S` | Create a **system** user (no password, no login shell) |
| `-G appgroup` | Put the user in that group |
| `-u 10001` | A fixed numeric user ID |

On **Debian or Ubuntu** the equivalent is:

```dockerfile
RUN groupadd --system --gid 10001 appgroup \
 && useradd --system --uid 10001 --gid appgroup --no-create-home appuser
```

**Command:**
```bash
docker build -q -t docs-user1 . > /dev/null
docker run --rm docs-user1
```
**Sample Output:**
```text
uid=10001(appuser) gid=101(appgroup) groups=101(appgroup)
appuser
home=/home/appuser
/
```

The process runs as `appuser` (user ID 10001), with no extra groups. `USER` also affects **`docker exec`**:

**Command:**
```bash
docker run -d --name u1 docs-user1 sleep 30
docker exec u1 id
docker exec -u root u1 id
docker exec u1 sh -c 'echo test > /etc/test.txt'
```
**Sample Output:**
```text
uid=10001(appuser) gid=101(appgroup) groups=101(appgroup)
uid=0(root) gid=0(root) groups=0(root),1(bin),2(daemon),3(sys),4(adm),6(disk),10(wheel),11(floppy),20(dialout),26(tape),27(video)
sh: can't create /etc/test.txt: Permission denied
```

The non-root user **cannot write to `/etc`**. That is the protection at work.

On the host, the process is a plain user process, with the same numeric ID:

**Command:**
```bash
docker top u1 -o user,pid,cmd
```
**Sample Output:**
```text
USER                PID                 CMD
10001               22908               sleep 30
```

Clean up: `docker rm -f u1`.

---

## 4. Numbers or names?

You can write `USER 10001` with **no user in `/etc/passwd`**:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
USER 10001
CMD ["id"]
```

**Command:**
```bash
docker build -q -t docs-user2 . > /dev/null
docker run --rm docs-user2
```
**Sample Output:**
```text
uid=10001 gid=0(root) groups=0(root)
```

It works, but notice `gid=0(root)`: with a **numeric user and no group**, the group is **root**. Always give a group as well: `USER 10001:10001`.

If you use a **name** that does not exist, the build fails:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
USER nosuchuser
RUN id
```

**Sample Output:**
```text
#5 ERROR: process "/bin/sh -c id" did not complete successfully: unable to find user nosuchuser: no matching entries in passwd file
```

| Form | When it is good |
|------|-----------------|
| `USER appuser` | Readable. The user must exist in the image |
| `USER 10001:10001` | Works even if the user is not in `/etc/passwd`. **Kubernetes can verify a numeric user is non-root**, but not a name. Preferred for security policies |

---

## 5. The big problem: file ownership

Once you switch to a non-root user, that user must be **able to read and write** the files it needs. Two details cause most of the trouble.

### 5.1 `COPY` always makes files owned by root

Even **after** `USER`, `COPY` creates files owned by **root**:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN adduser -D appuser
USER appuser
COPY data.txt /home/appuser/data.txt
RUN ls -l /home/appuser/data.txt
```

**Sample Output** (the line printed by `ls`):
```text
#8 0.242 -rw-r--r--    1 root     root             9 Dec 16 18:06 /home/appuser/data.txt
```

The file belongs to **root**. The user can still **read** it (the permission is `r--` for others), but cannot **change** it. If the app needs to write, use `--chown`:

```dockerfile
COPY --chown=appuser:appuser data.txt /home/appuser/data.txt
```

### 5.2 A folder the user cannot write to

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN adduser -D appuser
WORKDIR /app
COPY data.txt .
USER appuser
RUN echo "new" > /app/new.txt
```

**Sample Output:**
```text
#9 0.259 /bin/sh: can't create /app/new.txt: Permission denied
#9 ERROR: process "/bin/sh -c echo \"new\" > /app/new.txt" did not complete successfully: exit code: 1
```

`/app` was created by root, so `appuser` cannot create files in it. The fix is to give the user ownership:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN adduser -D appuser
WORKDIR /app
COPY --chown=appuser:appuser data.txt .
RUN chown appuser:appuser /app
USER appuser
RUN echo "new" > /app/new.txt && ls -l /app
CMD ["cat", "/app/new.txt"]
```

**Command:**
```bash
docker build --progress=plain --no-cache -t docs-user5 .
docker run --rm docs-user5
```
**Sample Output:**
```text
#10 0.240 total 8
#10 0.240 -rw-r--r--    1 appuser  appuser          9 Dec 16 18:06 data.txt
#10 0.240 -rw-r--r--    1 appuser  appuser          4 Dec 16 18:06 new.txt
new
```

(As page 20 showed, placing `USER` **before** `WORKDIR` also makes the folder belong to the user.)

**Read the diagram.** The order of instructions decides who owns what. Do the privileged work as root first, then drop privileges.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["As root<br/>install packages<br/>create the user"] --> B["As root<br/>COPY --chown<br/>fix folder owners"]
    B --> C["USER appuser<br/>drop privileges"]
    C --> D["App runs as<br/>appuser<br/>CMD ENTRYPOINT"]
    classDef root fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef user fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B root
    class C,D user
```

A reliable skeleton:

```dockerfile
FROM python:3.12-slim
RUN groupadd --system --gid 10001 app && useradd --system --uid 10001 --gid app app   # 1 root: create user
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt                                     # 2 root: install
COPY --chown=app:app . .                                                               # 3 root: copy with owner
USER app:app                                                                           # 4 drop privileges
CMD ["python", "app.py"]
```

---

## 6. Overriding at run time

`docker run --user` (or `-u`) replaces the image's `USER` for one container:

**Command:**
```bash
docker run --rm --user root docs-user1 id
docker run --rm -u 1234:5678 docs-user1 id
```
**Sample Output:**
```text
uid=0(root) gid=0(root) groups=0(root),1(bin),2(daemon),3(sys),4(adm),6(disk),10(wheel),11(floppy),20(dialout),26(tape),27(video)
uid=1234 gid=5678 groups=5678
```

This is how you **debug as root** in an image that normally runs as a normal user, and how you choose a user ID that matches your **host** user when sharing files.

You can read the image's setting:

**Command:**
```bash
docker image inspect docs-user1 -f 'user={{.Config.User}}'
docker image inspect alpine:3.20 -f 'user=[{{.Config.User}}]'
```
**Sample Output:**
```text
user=appuser
user=[]
```

An empty value means "root".

---

## 7. Bind mounts and user IDs

When a container writes to a **bind mount** (page 12), the files get the **numeric** user ID of the container process. The host sees that number.

**Command** (as root in the container, then as your own user ID):
```bash
mkdir shared
docker run --rm -v "$PWD/shared":/out alpine:3.20 sh -c 'echo x > /out/rootfile.txt'
ls -ln shared | tail -1 | awk '{print "owner uid:", $3}'
docker run --rm -u $(id -u):$(id -g) -v "$PWD/shared":/out alpine:3.20 sh -c 'echo x > /out/mine.txt'
ls -ln shared | grep mine | awk '{print "owner uid:", $3}'
id -u
```
**Sample Output:**
```text
owner uid: 0
owner uid: 1000
1000
```

The first file belongs to **uid 0 (root) on your host**: you now need `sudo` to delete it. The second belongs to **your own user** (1000), because the container ran with `-u $(id -u):$(id -g)`. For development with bind mounts, passing `-u $(id -u):$(id -g)` avoids root-owned files in your project.

---

## 8. Low ports as non-root

Historically, only root could listen on ports below 1024. Modern Docker lowers that limit inside containers:

**Command:**
```bash
docker run --rm -u 10001 alpine:3.20 sh -c 'cat /proc/sys/net/ipv4/ip_unprivileged_port_start'
```
**Sample Output:**
```text
0
```

`0` means **any user may bind any port**, including 80 and 443, so a non-root container can still serve on port 80. (On older runtimes the value is 1024. In that case, have the app listen on a high port such as 8080 and map it with `-p 80:8080`.)

---

## 9. What `USER` does not do

| Fact | Detail |
|------|--------|
| It does **not** create the user | Use `adduser` or `useradd` in a `RUN` first |
| It does **not** change file owners | Use `COPY --chown` and `chown` |
| Only affects **later** instructions | Steps before it still run as root |
| It is **not** a full sandbox | Combine with a read-only filesystem, dropped capabilities and a minimal base (page 35) |
| Some official images start as root and switch user themselves | Their start-up script drops privileges. Read the image's documentation |

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Never writing `USER` | The app runs as root | Add a non-root `USER` |
| `USER appuser` before the user is created | `unable to find user` | `RUN adduser ...` first |
| `USER` too early, then `RUN apk add` | `Permission denied` (installing needs root) | Install first, then `USER` |
| `COPY` without `--chown` and an app that writes | `Permission denied` at run time | `COPY --chown=...` |
| Using a numeric user without a group | The group is **root** (gid 0) | `USER 10001:10001` |
| Running `RUN chown -R` on a big folder | The files are stored a second time | `COPY --chown` |
| Debugging with `docker exec` as the app user | You cannot install or inspect everything | `docker exec -u root` |
| Bind mounts with root-written files | Files you cannot delete without `sudo` | `-u $(id -u):$(id -g)` |
| Assuming a non-root container is "secure enough" | Other holes remain | Combine with other hardening (page 35) |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **root** | The all-powerful user, user ID 0 |
| **UID / GID** | Numeric user ID and group ID |
| **Least privilege** | Give a process only the rights it needs |
| **System user** | A user for running a service, with no login and no password |
| **`--chown`** | Set the owner of copied files |
| **Rootless** | Running the **Docker daemon itself** without root (a different, host-level idea) |

---

## 12. Try it yourself

1. Run `docker run --rm alpine id`. Then build an image with a non-root user and run it. Compare.
2. As the non-root user, try to write a file into `/etc`. Read the error.
3. `COPY` a file after `USER`, and check who owns it with `ls -l`. Fix it with `--chown`.
4. Make the app folder writable by the user: first with `chown`, then with `USER` before `WORKDIR`.
5. Run `docker run --rm -u 4321:4321 IMAGE id`. Does the container start with a user ID that is not in `/etc/passwd`?
6. Write a file to a bind mount as root, and again with `-u $(id -u):$(id -g)`. Compare the owners on the host.
7. Write a Debian or Ubuntu version of the user-creation step, and test it.
8. **Clean up:** remove your containers, images and test folders (use `sudo` for root-owned files, or remove them with a container).

---

## 13. Quick recap

- Without `USER`, the app runs as **root**. Add a non-root `USER` to every image that does not need root.
- `USER` does not create the user: create it first with `adduser` or `useradd`.
- Use a **numeric** `UID:GID` for the strongest compatibility with security policies.
- `COPY` makes root-owned files even after `USER`. Use **`COPY --chown`** and fix folder owners.
- Do the privileged steps first, then drop privileges.
- `docker run -u` overrides the user. `docker exec -u root` is the way to debug.

**Next page:** [25 `CMD`](25-CMD.md)
