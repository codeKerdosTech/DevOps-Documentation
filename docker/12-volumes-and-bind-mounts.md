# Volumes and Bind Mounts

> **Before this page:** you have finished page [11](11-ports-and-environment.md). You know a container's writable layer is deleted with the container.
>
> **By the end of this page** you can keep data after a container is removed, share a host folder with a container, choose between a **volume**, a **bind mount** and a **tmpfs**, and back up a volume.

---

## 1. The data that vanished

You run a container, write a file, remove the container, and run it again.

**Command:**
```bash
docker run --name writer alpine sh -c 'echo "important" > /data.txt; cat /data.txt'
docker rm writer
docker run --rm alpine cat /data.txt
```
**Sample Output:**
```text
important
cat: can't open '/data.txt': No such file or directory
```

The file existed while the first container lived. Once the container was removed, the file was gone. For a database, an upload folder or a log you need, that is a disaster.

---

## 2. The big idea: keep data outside the container

Page 07 showed that a container's changes live in a thin **writable layer** that is **deleted with the container**. To keep data, store it **somewhere that is not part of the container**, and **mount** it at a path inside.

Docker offers three kinds of mounts.

| Type | Where the data lives | Managed by | Best for |
|------|---------------------|------------|----------|
| **Volume** | A folder inside Docker's own storage area | Docker | Databases and application data. **The default choice** |
| **Bind mount** | **Any folder you choose** on the host | You | Source code in development, config files |
| **tmpfs** | **Memory only**, never on disk | The kernel | Temporary secrets and scratch data |

**Read the diagram.** The writable layer disappears with the container. The three mount types point **outside** the container, so they stay.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    C["Container"] --> W["Writable layer<br/>deleted with<br/>the container"]
    C --> V["Volume<br/>kept by Docker<br/>survives removal"]
    C --> B["Bind mount<br/>a host folder<br/>survives removal"]
    C --> T["tmpfs<br/>in memory only<br/>gone at stop"]
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef lost fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef kept fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef mem fill:#FDEBD0,stroke:#B9770E,color:#000
    class C c
    class W lost
    class V,B kept
    class T mem
```

---

## 3. Named volumes

A **volume** is a named storage area that Docker creates and manages. You do not need to know where it is on disk.

### 3.1 Create and use a volume

**Command:**
```bash
docker volume create app-data
docker volume ls
```
**Sample Output:**
```text
app-data
DRIVER    VOLUME NAME
local     app-data
```

Mount it with `-v NAME:/path`. The first container writes a file. The second container, which is **a different container**, reads it.

**Command:**
```bash
docker run --rm -v app-data:/data alpine sh -c 'echo "saved in a volume" > /data/note.txt'
docker run --rm -v app-data:/data alpine cat /data/note.txt
```
**Sample Output:**
```text
saved in a volume
```

Both containers were removed (`--rm`). **The data survived**, because it was in the volume.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Container 1<br/>writes note.txt<br/>then is removed"] --> V["Volume app-data<br/>keeps note.txt"]
    V --> B["Container 2<br/>reads note.txt"]
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef v fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B c
    class V v
```

### 3.2 Look at a volume

**Command:**
```bash
docker volume inspect app-data
```
**Sample Output:**
```json
[
    {
        "CreatedAt": "2026-12-16T22:19:35+05:30",
        "Driver": "local",
        "Labels": null,
        "Mountpoint": "/var/lib/docker/volumes/app-data/_data",
        "Name": "app-data",
        "Options": null,
        "Scope": "local"
    }
]
```

`Mountpoint` is where the data really is on the Linux host. You normally do not touch it directly. (On Docker Desktop that path is inside the hidden Linux VM.)

### 3.3 Shortcut: volumes created on the fly

If the volume does not exist when you use `-v NAME:/path`, Docker creates it. Many images (databases) document a path to mount, for example `-v pgdata:/var/lib/postgresql/data`.

### 3.4 Volume commands

| Command | Meaning |
|---------|---------|
| `docker volume create NAME` | Create a volume |
| `docker volume ls` | List volumes |
| `docker volume inspect NAME` | Show details, including `Mountpoint` |
| `docker volume rm NAME` | Delete a volume (must not be in use) |
| `docker volume prune` | Delete unused **anonymous** volumes (see page 14) |

A volume that is **in use** cannot be removed:

**Command:**
```bash
docker run -d --name keeper -v app-data:/data alpine sleep 60
docker volume rm app-data
```
**Sample Output:**
```text
f5fcb17338353adf8de0e6a235f7b9d785dc11b4ae950e69c26b7c812dadc6e6
Error response from daemon: remove app-data: volume is in use - [f5fcb17338353adf8de0e6a235f7b9d785dc11b4ae950e69c26b7c812dadc6e6]
```

The message ends with the **container ID** that still uses the volume.

---

## 4. Bind mounts

A **bind mount** maps a **host folder** into the container. Both sides see the **same files**, live.

Let's say we have a folder `site` with this file:

**Input file** (`site/index.html`):
```html
<h1>Served from a bind mount</h1>
```

**Command:**
```bash
docker run -d --name web -p 8083:80 -v "$PWD/site":/usr/share/nginx/html:ro nginx
curl -s localhost:8083
```
**Sample Output:**
```text
<h1>Served from a bind mount</h1>
```

Now edit the file **on the host** while the container keeps running:

**Command:**
```bash
echo '<h1>Edited on the host</h1>' > site/index.html
curl -s localhost:8083
```
**Sample Output:**
```text
<h1>Edited on the host</h1>
```

The change appeared at once. There was no rebuild and no restart. That is why bind mounts are the standard for **development**: edit code on your machine, see it run in the container.

**Read the diagram:** one folder, seen from two places.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    H["Host folder<br/>site/index.html"] <--> M["Same files<br/>live"] <--> C["Container path<br/>/usr/share/nginx/html"]
    classDef h fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef m fill:#E5E7E9,stroke:#566573,color:#000
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    class H h
    class M m
    class C c
```

### 4.1 Read-only: `:ro`

The `:ro` at the end made the mount **read-only** for the container. The container cannot change your host files:

**Command:**
```bash
docker exec web sh -c 'echo x > /usr/share/nginx/html/new.txt'
```
**Sample Output:**
```text
sh: 1: cannot create /usr/share/nginx/html/new.txt: Read-only file system
```

Use `:ro` whenever the container only needs to **read** (config files, static sites, certificates).

### 4.2 Bind mount requirements

- The **host path must be absolute**: `$PWD/site`, `/home/user/site`. A relative path such as `site` would be treated as a **volume name**.
- On Linux, the container process and the host files must agree on **permissions**. If the container runs as root, files it creates are owned by root on your host.

### 4.3 See the mounts of a container

**Command:**
```bash
docker inspect -f '{{json .Mounts}}' web
```
**Sample Output** (formatted for reading):
```json
[
  {
    "Type": "bind",
    "Source": "/home/devops/site",
    "Destination": "/usr/share/nginx/html",
    "Mode": "ro",
    "RW": false,
    "Propagation": "rprivate"
  }
]
```

Clean up the web container:

```bash
docker rm -f web
```

---

## 5. `-v` or `--mount`?

Both do the same job. `--mount` is longer but **explicit**, and it gives clearer errors.

| | `-v` / `--volume` | `--mount` |
|--|-------------------|-----------|
| Volume | `-v app-data:/data` | `--mount type=volume,source=app-data,target=/data` |
| Bind mount | `-v /host/dir:/data` | `--mount type=bind,source=/host/dir,target=/data` |
| Read-only | `-v app-data:/data:ro` | `--mount type=volume,source=app-data,target=/data,readonly` |
| tmpfs | `--tmpfs /data` | `--mount type=tmpfs,target=/data` |
| Host path missing | **Creates it** (as root) | **Error** |

**Command:**
```bash
docker run --rm --mount type=bind,source=/tmp/does-not-exist,target=/x alpine ls
```
**Sample Output:**
```text
docker: Error response from daemon: invalid mount config for type "bind": bind source path does not exist: /tmp/does-not-exist
```

With `-v`, the same missing path would be **silently created**, owned by root. A typo in a path then gives you an empty folder and no error. That is one reason to prefer `--mount` in scripts.

---

## 6. tmpfs: memory only

A **tmpfs** mount lives in RAM. Nothing is written to disk, and everything is gone when the container stops. Use it for scratch space and for data that must never touch a disk.

**Command:**
```bash
docker run --rm --tmpfs /scratch:rw,size=16m alpine sh -c 'echo temp > /scratch/a; df -h /scratch | tail -1'
```
**Sample Output:**
```text
tmpfs                    16.0M      4.0K     16.0M   0% /scratch
```

---

## 7. Backup and restore a volume

A volume has no export command. The standard trick is to use a **throwaway container** that mounts the volume and a host folder together.

**Backup:**
```bash
mkdir -p backup
docker run --rm -v app-data:/data:ro -v "$PWD/backup":/backup alpine tar czf /backup/app-data.tgz -C /data .
ls -l backup
```
**Sample Output:**
```text
total 4
-rw-r--r-- 1 root root 148 Dec 16 22:20 app-data.tgz
```

**Restore into a new volume:**
```bash
docker volume create app-data-copy
docker run --rm -v app-data-copy:/data -v "$PWD/backup":/backup alpine tar xzf /backup/app-data.tgz -C /data
docker run --rm -v app-data-copy:/data alpine cat /data/note.txt
```
**Sample Output:**
```text
app-data-copy
saved in a volume
```

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    V["Volume<br/>app-data"] -- "read only" --> T["Throwaway<br/>container runs tar"]
    T -- "writes" --> F["Host folder<br/>backup/app-data.tgz"]
    classDef v fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef t fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef f fill:#FDEBD0,stroke:#B9770E,color:#000
    class V v
    class T t
    class F f
```

(The backup file belongs to `root`, because the container ran as root. Use `sudo` to remove it.)

---

## 8. Which one should I use?

| Situation | Use |
|-----------|-----|
| Database files, uploads, any data the app owns | **Named volume** |
| Source code you edit during development | **Bind mount** |
| A config file or certificate from the host | **Bind mount, read-only** |
| Scratch space or sensitive data that must never reach disk | **tmpfs** |
| Sharing data between containers | **Named volume** mounted in both |
| Production data you must back up | A named volume and a backup routine |

---

## 9. Clean up

```bash
docker rm -f keeper
docker volume rm app-data app-data-copy
sudo rm -rf backup
```

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Storing data only in the writable layer | Lost with `docker rm` | Use a volume |
| A folder name in `-v`: `-v data:/app` meant as a host folder | It is treated as a **volume called `data`** | Use an absolute path such as `$PWD/data` |
| Bind-mounting over a folder that has files in the image | The image's files in that path are **hidden** by the mount | Mount only where you mean to |
| A typo in a `-v` host path | An empty folder is created, owned by root | Use `--mount` |
| Mounting a bind with the wrong owner | `Permission denied` for the app | Match the user (`--user`) or the file ownership |
| Removing a volume in use | `volume is in use` | Remove the container first |
| Expecting `docker rm -f` to delete named volumes | They stay | `docker volume rm` |
| Anonymous volumes piling up | Hidden disk use | Prefer **named** volumes. Check page 14 |
| `docker compose down -v` or `docker volume prune` on real data | **Deletes data** | Back up first |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Volume** | A storage area managed by Docker, kept after the container is removed |
| **Named volume** | A volume with a name you chose |
| **Anonymous volume** | A volume with a random name, created when you give only a container path |
| **Bind mount** | A host folder mapped into the container |
| **tmpfs** | A mount stored in memory |
| **Mount point** | The path inside the container where the storage appears |
| **Read-only (`:ro`)** | The container can read but not write |

---

## 12. Try it yourself

1. Repeat section 1, but this time write the file to a **volume**. Remove the container and show the file is still there.
2. Create a folder with an `index.html` file. Serve it with nginx using a bind mount. Edit the file and refresh with `curl`.
3. Add `:ro` to the mount and try to write a file from inside the container. Read the error.
4. Run `docker run --rm -v /tmp/typo-dir:/x alpine ls -ld /x`. Then check `ls -ld /tmp/typo-dir` on the host. What happened? Repeat with `--mount`.
5. Back up a volume to `.tgz` and restore it into a new volume. Compare the contents.
6. Start a container with a volume and try to remove the volume. Read the message.
7. **Clean up:** remove the containers, the volumes and the folders you made.

---

## 13. Quick recap

- A container's writable layer is **deleted with the container**. Use **volumes** for data that must survive.
- **Volume** for application data (Docker manages it). **Bind mount** for a host folder you control. **tmpfs** for memory-only data.
- `-v name:/path` is a volume. `-v /abs/path:/path` is a bind mount. `--mount` is the explicit form and **fails** instead of silently creating a path.
- Add `:ro` when the container only needs to read.
- Back up a volume with a throwaway container that runs `tar`.

**Next page:** [13 Networking basics](13-networking-basics.md)
