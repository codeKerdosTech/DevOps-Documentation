# Cleaning Up

> **Before this page:** you have finished page [13](13-networking-basics.md). You have created many containers, images, volumes and networks.
>
> **By the end of this page** you can see what Docker is using on disk, remove what you no longer need, **safely**, and avoid deleting data you still want. This finishes Part 2.

---

## 1. "No space left on device"

A server's disk is full. The cause is not your application's data. It is **Docker leftovers**: stopped containers, old images from every deployment, unused volumes and networks. This is one of the most common reasons a CI server or a development laptop suddenly stops working.

Docker never deletes anything on its own. Every `docker run` without `--rm` leaves a container. Every `docker pull` and `docker build` leaves an image. Cleaning up is **your job**, and it has a danger: the commands that free disk space can also **destroy data**. So this page teaches you to **look first**, then delete **precisely**.

---

## 2. Step one: see what uses space

**Command:**
```bash
docker system df
```
**Sample Output:**
```text
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          7         2         2.504GB   618.1MB (24%)
Containers      4         3         1.8GB     8.446MB (0%)
Local Volumes   3         3         8.387GB   0B (0%)
Build Cache     0         0         0B        0B
```

(Yours will show different numbers.) Each row is one kind of object.

| Column | Meaning |
|--------|---------|
| `TOTAL` | How many exist |
| `ACTIVE` | How many are **in use** by a running container |
| `SIZE` | Disk space used |
| `RECLAIMABLE` | Space you can get back by removing unused ones |

For a detailed list add `-v`:

**Command:**
```bash
docker system df -v | head -5
```
**Sample Output:**
```text
Images space usage:

REPOSITORY          TAG            IMAGE ID       CREATED        SIZE      SHARED SIZE   UNIQUE SIZE   CONTAINERS
alpine              latest         846446f1570e   16 hours ago   8.46MB    0B            8.464MB       0
nginx               latest         6bbe1989cba4   6 days ago     171MB     0B            171.5MB       0
```

The `CONTAINERS` column tells you whether an image is **in use**. `0` means nothing uses it, so it is a candidate for removal.

Other read-only helpers:

| Command | Shows |
|---------|-------|
| `docker ps -a -s` | Containers with the size of their writable layer |
| `docker images` | Images and sizes |
| `docker volume ls` | Volumes |
| `docker network ls` | Networks |

---

## 3. The five kinds of leftovers

**Read the diagram.** Each box is one kind of object that can pile up, and the command that removes it. The last row is **the dangerous one**.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    A["Stopped<br/>containers"] --> A1["docker container prune"]
    B["Unused<br/>images"] --> B1["docker image prune"]
    C["Unused<br/>networks"] --> C1["docker network prune"]
    D["Build<br/>cache"] --> D1["docker builder prune"]
    E["Volumes<br/>your DATA"] --> E1["docker volume prune<br/>can destroy data"]
    classDef obj fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef cmd fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef danger fill:#FADBD8,stroke:#B03A2E,color:#000
    class A,B,C,D,E obj
    class A1,B1,C1,D1 cmd
    class E1 danger
```

| Leftover | Remove one | Remove all unused |
|----------|-----------|-------------------|
| **Containers** | `docker rm NAME` | `docker container prune` |
| **Images** | `docker rmi IMAGE` | `docker image prune` (dangling) or `docker image prune -a` (all unused) |
| **Volumes** | `docker volume rm NAME` | `docker volume prune` (anonymous only) or with `-a` (all unused) |
| **Networks** | `docker network rm NAME` | `docker network prune` |
| **Build cache** | | `docker builder prune` |
| **Everything above** | | `docker system prune` |

> **"Unused" means no container uses it.** A **stopped** container still counts as using its image, so remove stopped containers **before** you prune images.

---

## 4. A safe lab: prune only what you created

`prune` commands remove objects from your **whole** Docker host, including things you made last month. To practise safely, we will **label** our test objects and tell `prune` to touch only those. Labels are a built-in way to tag any Docker object.

**Command** (create some test objects, all labelled `lab=cleanup`):
```bash
docker run --name junk1 --label lab=cleanup alpine echo one
docker run --name junk2 --label lab=cleanup alpine echo two
docker run -d --name keeper --label lab=cleanup alpine sleep 600
docker volume create --label lab=cleanup unused-vol
docker network create --label lab=cleanup old-net
docker run --name img-src alpine sh -c 'echo layer > /f'
docker commit --change 'LABEL lab=cleanup' img-src
docker commit --change 'LABEL lab=cleanup' --change 'ENV X=1' img-src tagged-img:1
docker rm img-src
```

(`docker commit` makes an image from a container. Here it only gives us two small test images: one without a name, and one named `tagged-img:1`. You will not use `commit` in real work.)

**Command** (list only our test objects with a filter):
```bash
docker ps -a --filter label=lab=cleanup --format 'table {{.Names}}\t{{.Status}}'
docker images --filter label=lab=cleanup
docker volume ls --filter label=lab=cleanup
docker network ls --filter label=lab=cleanup
```
**Sample Output:**
```text
NAMES    STATUS
keeper   Up 1 second
junk2    Exited (0) 1 second ago
junk1    Exited (0) 2 seconds ago
REPOSITORY   TAG       IMAGE ID       CREATED                  SIZE
tagged-img   1         4d0bb1b56770   Less than a second ago   8.46MB
<none>       <none>    b1bddf48fb65   Less than a second ago   8.46MB
DRIVER    VOLUME NAME
local     unused-vol
NETWORK ID     NAME      DRIVER    SCOPE
939510013c6c   old-net   bridge    local
```

The image with `<none>` for both name and tag is a **dangling image**.

### 4.1 Containers: `docker container prune`

**Command:**
```bash
docker container prune --filter label=lab=cleanup -f
```
**Sample Output:**
```text
Deleted Containers:
9d2f1125929db35273dc0b2ade33b200c748f3c747b574b06b0edba96a137467
7a9ee47650c38df4c10781a845bb6b8d7595bde71c99c3aa32ddb5fab8539222

Total reclaimed space: 0B
```

It removed `junk1` and `junk2` (stopped). It **did not touch `keeper`**, because that one is still running. `prune` for containers removes only **stopped** ones.

| Option | Meaning |
|--------|---------|
| `-f` | Do not ask for confirmation (use it in scripts only) |
| `--filter label=...` | Only objects with this label |
| `--filter until=24h` | Only objects older than 24 hours. Useful for cron jobs |

### 4.2 Images: dangling and unused

**Dangling images** have no name and no tag. They appear when a new build takes the name of an older image.

**Command:**
```bash
docker image prune --filter label=lab=cleanup -f
```
**Sample Output:**
```text
Deleted Images:
deleted: sha256:b1bddf48fb6506510a6573a46ed32f8cebbd201b2bade2fd6fec50f620c224c7

Total reclaimed space: 0B
```

Only the **dangling** image went. `tagged-img:1` stays, because it has a name. To remove **every image that no container uses**, add `-a`.

**Command:**
```bash
docker image prune -a --filter label=lab=cleanup -f
```
**Sample Output:**
```text
Deleted Images:
untagged: tagged-img:1
deleted: sha256:4d0bb1b56770a0f37d18072bd8b1dda1871f66aa82345c5ff015f4ddf2003f72
deleted: sha256:bd1d1dc88d5895a55ef4474062f3ba67b493819557815bb3c839e05b78447f8b

Total reclaimed space: 6B
```

> **Careful:** without a filter, `docker image prune -a` removes **every image not used by a container**, including images you pulled for later. You will have to download them again.

### 4.3 Volumes: the dangerous one

Page 12 showed that volumes hold **data**. A volume is "unused" when **no container uses it right now**. That does **not** mean "no longer needed". A database volume looks the same when its container is stopped.

Since Docker 23, plain `docker volume prune` removes only **anonymous** volumes (random names). **Named** volumes need `-a`.

**Command:**
```bash
docker volume prune --filter label=lab=cleanup -f
docker volume ls --filter label=lab=cleanup
```
**Sample Output:**
```text
Total reclaimed space: 0B
DRIVER    VOLUME NAME
local     unused-vol
```

Nothing happened. `unused-vol` has a name, so the default prune **kept it**. Now with `-a`:

**Command:**
```bash
docker volume prune --all --filter label=lab=cleanup -f
```
**Sample Output:**
```text
Deleted Volumes:
unused-vol

Total reclaimed space: 0B
```

Without the `--filter`, this command deletes **every named volume that no container uses**, which can include a stopped database's only copy of your data. **Back up first (page 12).**

### 4.4 Networks

**Command:**
```bash
docker network prune --filter label=lab=cleanup -f
```
**Sample Output:**
```text
Deleted Networks:
old-net
```

Unused networks take no real disk space, but they use a subnet range each. Too many of them can cause address conflicts.

### 4.5 Build cache

`docker builder prune` removes the cache from image builds (page 33). The cache can grow to many gigabytes on a CI machine.

```bash
docker builder prune
docker builder prune --filter until=168h
```

The second form removes cache older than one week.

---

## 5. The big one: `docker system prune`

**`docker system prune`** removes, in one go: stopped containers, unused networks, dangling images and dangling build cache. Add `-a` for all unused images, and `--volumes` to include volumes.

```bash
docker system prune                  # stopped containers, unused networks, dangling images
docker system prune -a               # ... plus ALL unused images
docker system prune -a --volumes     # ... plus unused volumes: can destroy data
```

These commands are shown **for reference** and are **not run** in this series, because they act on **everything** on the host. Docker asks for confirmation unless you add `-f`:

```text
WARNING! This will remove:
  - all stopped containers
  - all networks not used by at least one container
  - all dangling images
  - unused build cache

Are you sure you want to continue? [y/N]
```

**Rules of thumb:**

| Where | Advice |
|-------|--------|
| Your laptop | Use `docker system prune`. Be careful with `-a` and `--volumes` |
| CI runners | Safe and common. Run it on a schedule, for example `docker system prune -af --filter until=48h` |
| Production | **Do not run it by hand.** Use a scheduled job with filters, and never `--volumes` |
| A host with databases in containers | Do not use `--volumes` |

---

## 6. Preventing the mess

Cleaning is good. **Not making the mess** is better.

| Habit | Effect |
|-------|--------|
| `docker run --rm` for one-off commands | No stopped containers left behind |
| Use **named** volumes for important data, and **back them up** | Safe to prune anonymous volumes |
| Tag images with versions, not just `latest` | Fewer dangling images |
| Add **labels** to things you create for tests | Precise pruning with `--filter label=` |
| Use `--filter until=` in scheduled cleanup | Keep recent work, remove old |
| Set a **log size limit** | Container logs can grow without limit |

### 6.1 Container logs can fill a disk too

The default logging driver keeps a container's logs in a JSON file that grows forever. Set limits per container:

```bash
docker run -d --log-opt max-size=10m --log-opt max-file=3 nginx
```

This keeps at most three files of 10 MB each. You can also set it for the whole daemon in `/etc/docker/daemon.json`.

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `docker system prune -a --volumes` on a server | Removes data volumes and every unused image | Do not. Prune by type, with filters |
| Pruning images while stopped containers exist | The images stay, because containers still use them | `docker container prune` **first** |
| Believing "unused volume" means "no longer needed" | A stopped database's volume is deleted | Back up. Use names and labels |
| `docker rm $(docker ps -aq)` | Fails on running containers, and removes stopped ones you wanted | Filter first with `docker ps -a --filter` |
| Never cleaning CI runners | Builds start to fail with "no space left on device" | A scheduled `docker system prune -af --filter until=48h` |
| Running `prune -f` in a script without a filter | It deletes more than you meant | Test the filter with the `ls` command first |
| Checking only `docker images` for disk use | Misses volumes, containers and logs | `docker system df -v` |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Prune** | Remove all unused objects of one kind |
| **Dangling image** | An image with no name and no tag |
| **Unused** | Not used by any container right now |
| **Reclaimable** | Space you could get back by removing unused objects |
| **Label** | A key=value tag you can put on Docker objects and filter by |
| **Build cache** | Saved results of earlier build steps (page 33) |
| **Anonymous volume** | A volume with a random name |

---

## 9. Try it yourself

1. Run `docker system df` and `docker system df -v`. Which object type uses the most space?
2. Create three containers with `--label lab=practice` (two of them stopped). Use `docker ps -a --filter label=lab=practice` to list them. Then `docker container prune --filter label=lab=practice` and check which ones remain.
3. Create two volumes with the label `lab=practice`, one used by a running container and one unused. Run `docker volume prune --filter label=lab=practice` and then with `-a`. Explain the difference.
4. Pull `alpine:3.19`, run a container from it, stop it, and try `docker rmi alpine:3.19`. Read the error. Remove the container, then try again.
5. Write the command that removes every stopped container **older than 24 hours** and nothing else.
6. Write a one-line cron entry that cleans a CI runner every night at 02:00 and keeps anything from the last two days.
7. **Final clean up:** remove everything you created in Part 2.

---

## 10. Quick recap

- Docker never cleans up for you. Leftovers fill disks.
- **Look first** with `docker system df`. **Delete precisely** with `container prune`, `image prune`, `volume prune`, `network prune` and `builder prune`.
- Add `--filter label=...` or `--filter until=...` to limit what a prune touches.
- Stopped containers hold images. Remove **containers first**, then images.
- **Volumes hold data.** Since Docker 23 plain `volume prune` removes only anonymous volumes, and `-a` removes all unused ones.
- `docker system prune -a --volumes` removes the most, and is **the most dangerous**.
- Prevent mess: `--rm`, named volumes, labels, version tags and log limits.

---

## 11. You have finished Part 2

You can now run, inspect, connect, store data for and clean up containers using images made by others. In **Part 3** you will build your **own** images with a Dockerfile, with one page for each instruction.

**Next page:** [15 How an image is built](15-how-an-image-is-built.md)
