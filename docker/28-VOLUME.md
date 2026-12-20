# `VOLUME`

> **Before this page:** you have read page [27](27-HEALTHCHECK.md). Page [12](12-volumes-and-bind-mounts.md) taught volumes from the `docker run` side.
>
> **By the end of this page** you can declare in a Dockerfile which folders hold data, explain what Docker does at run time because of it, avoid the build-time trap, and decide when `VOLUME` helps and when it gets in the way.

---

## 1. What `VOLUME` does

`VOLUME` declares that a path in the image is **a place for data that must live outside the container's writable layer**.

```dockerfile
VOLUME /data
VOLUME ["/data", "/logs"]
```

It is **documentation with an effect**: when a container starts from the image, Docker automatically **creates an anonymous volume** and mounts it at that path (unless you provide your own mount).

---

## 2. What happens at run time

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN mkdir /data && echo "shipped inside the image" > /data/seed.txt
VOLUME /data
CMD ["sh", "-c", "cat /data/seed.txt; echo written at run time >> /data/log.txt; ls /data"]
```

**Command:**
```bash
docker build -q -t docs-vol1 . > /dev/null
docker image inspect docs-vol1 -f 'volumes={{json .Config.Volumes}}'
docker volume ls -q | wc -l
docker run --name v1 docs-vol1
docker volume ls -q | wc -l
```
**Sample Output:**
```text
volumes={"/data":{}}
3
shipped inside the image
log.txt
seed.txt
4
```

The number of volumes went from **3 to 4**. We never ran `docker volume create`: Docker made a new volume on its own because the image declared `VOLUME /data`. (On your computer the starting number will differ. The point is that it goes up by one.)

Look at the container's mount:

**Command:**
```bash
docker inspect -f '{{range .Mounts}}type={{.Type}} name={{.Name}} dest={{.Destination}}{{"\n"}}{{end}}' v1
```
**Sample Output:**
```text
type=volume name=<64-hex-id> dest=/data
```

The volume's name is a long random hexadecimal ID (shown here as `<64-hex-id>`). That is what **anonymous** means: it has no friendly name.

Two things from the first output deserve attention:

1. `seed.txt` is there, though the volume is **new**. When a **new, empty** volume is mounted on a path that already has files in the image, Docker **copies the image's files into the volume first**. This is called **volume initialization** (it applies to named and anonymous volumes, not to bind mounts).
2. `log.txt` was written at run time into the volume, not the container's writable layer.

---

## 3. The volume outlives the container

**Command:**
```bash
VOL=$(docker inspect -f '{{range .Mounts}}{{.Name}}{{end}}' v1)
docker rm v1
docker volume ls -q | grep -c "$VOL"
docker run --rm -v $VOL:/data docs-vol1 sh -c 'cat /data/log.txt'
```
**Sample Output:**
```text
v1
1
written at run time
```

After `docker rm v1`, the volume was **still there** (the `1` is the count), with our `log.txt` inside. We mounted it into a **new** container and read the data.

**Read the diagram:** the container and the volume have separate lives. The Dockerfile only says *where* the data folder is.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    I["Image<br/>VOLUME /data<br/>with seed.txt"] -- "docker run" --> C["Container<br/>/data is a mount"]
    C --> V["Anonymous volume<br/>seed.txt copied in<br/>log.txt added later"]
    C -. "docker rm container" .-> X["Container gone"]
    V -. "still exists" .-> V2["Reused by the<br/>next container with -v"]
    classDef img fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef ctr fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef vol fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef gone fill:#FADBD8,stroke:#B03A2E,color:#000
    class I img
    class C ctr
    class V,V2 vol
    class X gone
```

Because the volume has an unreadable name, nobody will **find** it again later. Unused anonymous volumes pile up. Two ways to avoid that:

**1. `--rm` removes anonymous volumes with the container:**

**Command:**
```bash
docker volume ls -q | wc -l
docker run --rm docs-vol1 > /dev/null
docker volume ls -q | wc -l
```
**Sample Output:**
```text
3
3
```

The count did not change: `--rm` removed the container **and** its anonymous volume.

**2. Mount **your own** volume** over the declared path, which `VOLUME` allows:

**Command:**
```bash
docker volume create app-data
docker run --rm -v app-data:/data docs-vol1 sh -c 'ls /data'
docker run --rm -v "$PWD/host":/data docs-vol1 sh -c 'ls /data'
```
**Sample Output** (with a `host` folder that contains `host.txt`):
```text
app-data
seed.txt
host.txt
```

- The **named volume** was new and empty, so Docker **copied** `seed.txt` into it.
- The **bind mount** showed only the host's own file (`host.txt`): bind mounts are **not** initialised from the image, and the image's `seed.txt` is hidden.

Clean up: `docker volume rm app-data`.

---

## 4. The trap: changes after `VOLUME` during the build

The official documentation warns: **changing the volume's contents after the `VOLUME` instruction in a Dockerfile may be discarded**. What actually happens depends on the builder.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN mkdir /data
VOLUME /data
RUN echo "written after VOLUME" > /data/late.txt
```

**Command:**
```bash
docker build -q -t docs-vol4 . > /dev/null
docker run --rm docs-vol4 ls /data
```
**Sample Output** (with the default BuildKit builder):
```text
late.txt
```

**Sample Output** (with the older, legacy builder, `DOCKER_BUILDKIT=0`):
```text
```
(nothing printed: `late.txt` is gone)

With BuildKit, the file **survived** in my test. With the legacy builder it was **discarded**. Docker does not promise either behaviour, so **do not depend on it**. The safe rule is:

> **Create the folder and put any initial files in it BEFORE the `VOLUME` line.** Put `VOLUME` **after** the data is in place, and do not change the folder afterwards.

Another BuildKit detail: `VOLUME` does **not create** the folder. If you write `VOLUME /data` and then `RUN echo x > /data/y` without a `RUN mkdir /data` first, the step fails:

**Sample Output:**
```text
/bin/sh: can't create /data/late.txt: nonexistent directory
```

---

## 5. Why `VOLUME` can be a bad idea

`VOLUME` is **less popular today** than it used to be. Many experienced authors leave it out, because:

| Problem | Explanation |
|---------|-------------|
| **Anonymous volumes pile up** | Every `docker run` without `--rm` leaves one behind. Disk space slowly disappears (page 14) |
| **It cannot be undone downstream** | An image **built `FROM` yours** cannot remove the `VOLUME` declaration |
| **Surprising behaviour** | The data goes somewhere you did not choose |
| **Build-time changes may be lost** | Section 4 |
| **Orchestrators prefer explicit volumes** | Kubernetes and Compose files name their volumes themselves |

On the other hand, `VOLUME` is **valuable for official database images**, because it prevents the most dangerous mistake: a database writing its data into the **disposable** layer, so that removing the container deletes the database. Look at what real images declare:

**Command:**
```bash
docker image inspect redis:7-alpine -f 'redis volumes={{json .Config.Volumes}}'
docker image inspect nginx:latest -f '{{json .Config.Volumes}}'
```
**Sample Output:**
```text
redis volumes={"/data":{}}
null
```

Redis declares `/data` (where it saves its data). nginx declares nothing (`null`): it holds no data of its own.

| Do this | When |
|---------|------|
| **Use `VOLUME`** | You build an image for something that **stores data** (a database, a queue), and you want a safe default |
| **Skip `VOLUME`** | A stateless app. You decide at run time (`-v name:/path`) or in Compose |
| **Always document it** | In the README: which path holds data, and how to mount it |

Whatever the Dockerfile says, you can **always** add a mount yourself at run time with `-v` (page 12). `VOLUME` is only the default behaviour.

---

## 6. Syntax notes

```dockerfile
VOLUME /data                    # one path
VOLUME /data /logs              # several paths (space separated)
VOLUME ["/data", "/logs"]       # JSON list, double quotes
```

| Rule | Detail |
|------|--------|
| A **path** only | You cannot name a host folder or a volume in the Dockerfile. That belongs to `docker run` |
| Paths are **inside the container** | Use absolute paths |
| Variables work | `VOLUME $DATA_DIR` with `ENV` or `ARG` |
| Size | `VOLUME` adds **no size** to the image (0 B) |
| Permissions | A new volume copies the **permissions** of the image folder. If the app runs as a non-root user, `chown` the folder **before** `VOLUME` |

The last point matters with `USER` (page 24):

```dockerfile
RUN mkdir /data && chown appuser:appuser /data
VOLUME /data
USER appuser
```

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Writing to the folder **after** `VOLUME` during the build | Result depends on the builder | Prepare the data **before** `VOLUME` |
| `VOLUME` without creating the folder (BuildKit) | `nonexistent directory` in a later `RUN` | `RUN mkdir` first |
| Forgetting that each run creates a new anonymous volume | Disk fills up with unnamed volumes | `docker run --rm`, or name your volume |
| Thinking `VOLUME` maps a host folder | It cannot. It makes an anonymous volume | `-v /host/path:/data` at run time |
| Expecting data in a **bind mount** to be pre-filled from the image | It is not. The mount **hides** the image's files | Use a named volume, or copy the files in |
| A non-root user cannot write to the new volume | The folder is owned by root | `chown` the folder before `VOLUME` |
| `VOLUME` in a base image you do not control | You cannot remove it downstream | Check `docker image inspect` of the base |
| Putting source code in a `VOLUME` | It is copied to a volume and does not update with builds | Do not do this |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **`VOLUME` instruction** | Declares a path that should live in a volume |
| **Anonymous volume** | A volume with a random ID instead of a name |
| **Volume initialization** | Docker copying the image's files into a **new** volume on first mount |
| **Mount** | Attaching storage at a path inside the container |
| **Stateful / stateless** | An app that stores data, or one that does not |

---

## 9. Try it yourself

1. Build the `VOLUME /data` image. Count `docker volume ls` before and after `docker run`. Then remove the container and see if the volume remains.
2. Find the volume's name with `docker inspect`. Mount the **same** volume in a second container and read the file.
3. Use `docker run --rm` and show that no anonymous volume is left.
4. Run with `-v mydata:/data` and then with a bind mount to a host folder. In which case does `seed.txt` appear?
5. Write a file **after** the `VOLUME` line in a Dockerfile (create the folder first). Does it survive in your build?
6. Run `docker image inspect` on `redis`, `postgres` and `nginx`. Which declare volumes?
7. **Clean up:** `docker volume ls`, and remove the test volumes you created. Be careful not to remove volumes you still need.

---

## 10. Quick recap

- `VOLUME /path` declares a data folder. At run time Docker mounts a **new anonymous volume** there, **unless you mount your own**.
- A new volume is **pre-filled** with the image's files at that path. A bind mount is not.
- The volume **outlives the container**. `docker run --rm` removes the anonymous volume as well.
- **Prepare files before `VOLUME`.** Changes after it may be discarded, and BuildKit does not create the folder.
- Use it for **stateful** images (databases). For other apps, mount explicitly at run time.
- You can never remove a `VOLUME` declared by a base image.

**Next page:** [29 `LABEL`](29-LABEL.md)
