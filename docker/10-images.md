# Images

> **Before this page:** you have finished page [09](09-look-inside-a-container.md). You have used images such as `alpine` and `nginx` without looking at them closely.
>
> **By the end of this page** you can read an image name, pull and list images, explain tags and digests, see an image's layers, save an image to a file, and move an image to Podman or containerd.

---

## 1. "Which nginx did I just run?"

You wrote `docker run nginx` in a script. Next month a colleague runs the same script and gets **a different version** of nginx. Nothing in the script changed. What happened?

The word `nginx` is not a version. It is an **image name with a default tag**, and the tag moved. To use images safely you must understand how they are **named**.

---

## 2. Anatomy of an image name

An image reference has up to four parts.

```text
docker.io / library / alpine : 3.20 @ sha256:d9e853...
 registry   namespace  repository  tag     digest
```

| Part | Example | Meaning | If you leave it out |
|------|---------|---------|---------------------|
| **Registry** | `docker.io` | The server that stores the image | Docker Hub (`docker.io`) |
| **Namespace** | `library` | The owner (a user, organisation or `library` for official images) | `library` on Docker Hub |
| **Repository** | `alpine` | The name of the image | (required) |
| **Tag** | `3.20` | A human-friendly label, often a version | **`latest`** |
| **Digest** | `sha256:d9e853...` | The exact content fingerprint | Not used |

So these three names mean the same image:

| You write | Docker understands |
|-----------|--------------------|
| `alpine` | `docker.io/library/alpine:latest` |
| `alpine:3.20` | `docker.io/library/alpine:3.20` |
| `nginx/nginx-prometheus-exporter` | `docker.io/nginx/nginx-prometheus-exporter:latest` |

Images from other registries need the registry name: `ghcr.io/owner/app:1.4`, `quay.io/org/tool:2`, `registry.example.com/team/api:v7`.

### 2.1 Tags move. Digests do not.

A **tag** is a label that points to an image, and its owner can move it. `latest` and `3.20` are both labels. A **digest** is the fingerprint of the content (page 05). It never changes.

**Read the diagram:** the tag `3.20` pointed to one image before an update and points to a new one after it, while `latest` is a separate label. The digest of an image never moves.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    T1["tag latest"] --> I1["image<br/>sha256:deacde..."]
    T2["tag 3.20"] -. "before the update" .-> I2["old image<br/>sha256:d9e853..."]
    T2 -- "after the update" --> I3["new image<br/>sha256:5ba1f0..."]
    classDef tag fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef img fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef new fill:#D5F5E3,stroke:#1E8449,color:#000
    class T1,T2 tag
    class I1,I2 img
    class I3 new
```

| Tag choice | Behaviour | Use for |
|------------|-----------|---------|
| `nginx` or `nginx:latest` | Whatever is newest today. Changes without warning | Quick tests only |
| `nginx:1.27` | A version line. Patch updates may arrive | Many apps |
| `nginx:1.27.3` | A specific version. Stable | Production, but check for rebuilds |
| `nginx@sha256:...` | **Exactly this content, always** | Strict reproducibility and security |

> **`latest` is not "the latest version".** It is only a tag whose name happens to be `latest`. It is what you get when you do not name a tag, and it can be old or unexpected.

This answers the problem from section 1: **pin a version tag** (or a digest) in scripts.

---

## 3. `docker pull` and `docker images`

`docker pull` downloads an image **without** running it.

**Command:**
```bash
docker pull alpine:3.20
```
**Sample Output:**
```text
3.20: Pulling from library/alpine
25f1d6b1951a: Pull complete
Digest: sha256:d9e853e87e55526f6b2917df91a2115c36dd7c696a35be12163d44e6e2a4b6bc
Status: Downloaded newer image for alpine:3.20
docker.io/library/alpine:3.20
```

The `Pull complete` line is **one layer**. An image with many layers shows many lines. Layers that you already have show `Already exists`, and are not downloaded again.

**Command:**
```bash
docker images
```
**Sample Output:**
```text
REPOSITORY   TAG       IMAGE ID       CREATED        SIZE
alpine       latest    846446f1570e   16 hours ago   8.46MB
alpine       3.20      bf8527eb54c3   8 months ago   7.81MB
nginx        latest    6bbe1989cba4   6 days ago     171MB
```

(Your list will have different images, IDs and dates.)

> **On Docker 29 or newer**, `docker images` shows a new view by default, so the columns differ from this sample. A fresh installation also uses the **containerd image store**, where the image ID is the digest of the image's **manifest or index** instead of its config. The ideas on this page stay the same.

| Column | Meaning |
|--------|---------|
| `REPOSITORY` | The image name |
| `TAG` | The tag |
| `IMAGE ID` | A short form of the image's ID (the digest of its **config**, page 05) |
| `CREATED` | When the image was **built**, not when you pulled it |
| `SIZE` | The size on disk, with all layers |

Show digests with `--digests`:

**Command:**
```bash
docker images --digests alpine
```
**Sample Output:**
```text
REPOSITORY   TAG       DIGEST                                                                    IMAGE ID       CREATED        SIZE
alpine       latest    sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e   846446f1570e   16 hours ago   8.46MB
alpine       3.20      sha256:d9e853e87e55526f6b2917df91a2115c36dd7c696a35be12163d44e6e2a4b6bc   bf8527eb54c3   8 months ago   7.81MB
```

Pull by digest to get exactly that content:

```bash
docker pull alpine@sha256:d9e853e87e55526f6b2917df91a2115c36dd7c696a35be12163d44e6e2a4b6bc
```

### 3.1 Useful `docker images` options

| Option | Meaning |
|--------|---------|
| `docker images alpine` | Only the `alpine` repository |
| `-q` | Print only image IDs |
| `--filter dangling=true` | Images with no tag (leftovers) |
| `--filter reference='alpine:*'` | Filter by name pattern |
| `--format '{{.Repository}}:{{.Tag}} {{.Size}}'` | Your own columns |
| `docker image ls` | The same command, in the newer form |

---

## 4. Image or container? Seeing the difference

| | **`docker images`** | **`docker ps -a`** |
|--|---------------------|--------------------|
| Lists | Templates stored on disk | Containers made from templates |
| Delete with | `docker rmi` | `docker rm` |
| Many from one | One image | ... can make many containers |

You **cannot remove an image while a container made from it still exists** (even a stopped one), unless you use `-f`.

---

## 5. `docker tag`: more than one name

A tag is just another **name** for the same image. Tagging does **not copy** data.

**Command:**
```bash
docker tag alpine:3.20 myteam/alpine:v1
docker images --filter reference=alpine --filter reference='myteam/alpine'
```
**Sample Output:**
```text
REPOSITORY      TAG       IMAGE ID       CREATED        SIZE
alpine          latest    846446f1570e   16 hours ago   8.46MB
alpine          3.20      bf8527eb54c3   8 months ago   7.81MB
myteam/alpine   v1        bf8527eb54c3   8 months ago   7.81MB
```

Notice that `alpine:3.20` and `myteam/alpine:v1` have the **same IMAGE ID** and use no extra disk space. You use `docker tag` before you push an image to a registry (page 36).

---

## 6. Inside the image: layers and history

An image is made of **layers**, as page 05 showed. `docker history` lists them, newest first.

**Command:**
```bash
docker history alpine:3.20
```
**Sample Output:**
```text
IMAGE          CREATED        CREATED BY                                      SIZE      COMMENT
bf8527eb54c3   8 months ago   CMD ["/bin/sh"]                                 0B        buildkit.dockerfile.v0
<missing>      8 months ago   ADD alpine-minirootfs-3.20.10-x86_64.tar.gz …   7.81MB    buildkit.dockerfile.v0
```

Each row is a build step. Two steps here: `ADD` added the Alpine files (7.81 MB), and `CMD` set the default command (0 B, since it changes only metadata). A bigger image such as nginx has many more rows. Page 15 uses this to explain how images are built.

**Command:**
```bash
docker image inspect alpine:3.20 --format 'os={{.Os}} arch={{.Architecture}} layers={{len .RootFS.Layers}} size={{.Size}}'
```
**Sample Output:**
```text
os=linux arch=amd64 layers=1 size=7807582
```

| Field | Meaning |
|-------|---------|
| `os` and `arch` | The platform the image was built for. It must match your host |
| `layers` | Number of layers |
| `size` | Size in bytes |

**Layers are shared.** Two images that start from the same base share its layers on disk and in downloads.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    A["Image A<br/>web app"] --> A1["App layer A"]
    B["Image B<br/>worker"] --> B1["App layer B"]
    A1 --> S["Shared base layers<br/>stored ONCE"]
    B1 --> S
    classDef img fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef lay fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef base fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B img
    class A1,B1 lay
    class S base
```

---

## 7. Removing images: `docker rmi`

**Command:**
```bash
docker rmi myteam/alpine:v1
```
**Sample Output:**
```text
Untagged: myteam/alpine:v1
```

It only **untagged** one name. The image remains, because `alpine:3.20` still points to it. The image data is deleted only when **no tag and no container** uses it.

| Command | What it does |
|---------|--------------|
| `docker rmi IMAGE` | Remove a tag. Delete the image when it was the last tag |
| `docker rmi -f IMAGE` | Force removal |
| `docker image prune` | Remove dangling images (no tag) |
| `docker image prune -a` | Remove **all** images not used by a container |

Cleanup is covered on page 14.

---

## 8. Saving and loading: an image as a file

Sometimes there is no registry: an air-gapped server, a USB stick, or a tool you want to test. You can turn an image into a **single `tar` file** and load it elsewhere.

**Command:**
```bash
docker save alpine:3.20 -o alpine.tar
ls -l alpine.tar
```
**Sample Output:**
```text
-rw-r--r-- 1 devops devops 8102912 Dec 16 22:30 alpine.tar
```

Load it on another machine with:

```bash
docker load -i alpine.tar
```

| Command | Works on | Result |
|---------|----------|--------|
| `docker save IMAGE -o file.tar` | An **image** | A tar with all layers and tags |
| `docker load -i file.tar` | A saved image | Restores the image and its tags |
| `docker export CONTAINER -o fs.tar` | A **container** | Only its **filesystem**. No image metadata |
| `docker import fs.tar NAME` | An exported filesystem | Creates a new image from one layer |

Use `save`/`load` for **images**, and `export`/`import` for a **container's files**. They are not interchangeable.

---

## 9. The same image with Podman and containerd

Page 05 explained why this works: the saved archive follows the **OCI image layout**. Let's see that it really is OCI.

**Command:**
```bash
mkdir x && tar -xf alpine.tar -C x
cat x/oci-layout
cat x/index.json
```
**Sample Output:**
```text
{"imageLayoutVersion": "1.0.0"}
{"schemaVersion":2,"mediaType":"application/vnd.oci.image.index.v1+json","manifests":[{"mediaType":"application/vnd.oci.image.manifest.v1+json","digest":"sha256:63f227048c13ddea8a12507cd21e61ad3a37da419a3fe0d1ffc318ccb9cd1fec","size":400,"annotations":{"io.containerd.image.name":"docker.io/library/alpine:3.20","org.opencontainers.image.ref.name":"3.20"}}]}
```

Docker wrote an **OCI image layout**. Any OCI-aware tool can read it.

The commands below move the **same image** to other tools. They need Podman, nerdctl or containerd installed, so they are shown **for reference** and not run in this series.

**Option 1: load the saved file into another tool.**
```bash
podman load -i alpine.tar
podman images

nerdctl load -i alpine.tar
nerdctl images

sudo ctr images import alpine.tar
sudo ctr images ls
```

**Option 2: skip Docker and pull the same image from the registry.**
```bash
podman pull docker.io/library/alpine:3.20
podman run --rm docker.io/library/alpine:3.20 echo "hello from podman"

nerdctl run --rm docker.io/library/alpine:3.20 echo "hello from containerd"
```

**Option 3: use skopeo to copy without any runtime.**
```bash
skopeo copy docker-daemon:alpine:3.20 oci-archive:alpine-oci.tar
skopeo copy docker://docker.io/library/alpine:3.20 dir:./alpine-dir
```

**How to know it is the same image:** the **digest** of what you pulled is the same everywhere.

```bash
docker inspect --format '{{index .RepoDigests 0}}' alpine:3.20
podman inspect --format '{{index .RepoDigests 0}}' alpine:3.20
```

Both should print `alpine@sha256:d9e853...` (the same digest for the same tag at the same time).

| Tool | Why use it |
|------|-----------|
| **Podman** | Same commands as Docker. No daemon. Rootless |
| **nerdctl** | A Docker-like CLI for containerd. Common on Kubernetes nodes |
| **`ctr`** | containerd's own low-level debugging tool |
| **skopeo** | Copy and inspect images between registries and formats |

> **Tip:** with Podman and containerd tools, write the **full name** (`docker.io/library/alpine:3.20`). They do not assume Docker Hub.

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Using `latest` in production | A rebuild changes your app unexpectedly | Pin a version tag or a digest |
| Thinking `docker pull` runs the image | It only downloads | `docker run` to start |
| `docker rmi` fails: `image is being used by stopped container` | A container still refers to it | `docker rm` the container first |
| Confusing `save` with `export` | `export` has no image metadata, so `docker run` has no default command | Use `save` for images |
| Pulling the wrong CPU type | `exec format error` when the container starts | Use an image for your architecture or `--platform` |
| Big images from big base images | Slow pulls and more attack surface | Choose slim bases (page 35) |
| `docker images` shows `<none>` | Dangling image (lost its tag when a new one took the name) | `docker image prune` |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Registry** | A server that stores images (Docker Hub, GHCR, ECR...) |
| **Repository** | A named collection of one image's versions |
| **Tag** | A movable, human-friendly label for an image version |
| **Digest** | The exact fingerprint of an image's content |
| **`latest`** | The default tag. Just a label |
| **Layer** | One stackable slice of an image's files |
| **Dangling image** | An image with no tag |
| **Archive (`save`)** | An image saved as one `tar` file |

---

## 12. Try it yourself

1. Pull `alpine:3.20` and `alpine:3.19`. Run `docker images alpine`. How do the image IDs and sizes differ?
2. Run `docker history nginx`. Count the rows. Which step added the most size?
3. Run `docker inspect -f '{{.Config.Cmd}}' alpine:3.20`. What is the default command? Compare with the `CMD` row in `docker history`.
4. Tag `alpine:3.20` as `practice/tools:1`. Check that both tags have the **same IMAGE ID**. Remove the new tag and check that `alpine:3.20` is still there.
5. Run `docker save alpine:3.20 -o a.tar`, then `docker rmi alpine:3.20`, then `docker load -i a.tar`. Is the image back?
6. Explain why `FROM nginx` today and `FROM nginx` in six months may give different results.
7. **Clean up:** remove the images you pulled for these exercises, and `a.tar`.

---

## 13. Quick recap

- An image name is `registry/namespace/repository:tag@digest`. Missing parts default to Docker Hub, `library` and `latest`.
- **Tags move. Digests do not.** Pin versions in anything that matters.
- `docker pull`, `images`, `tag`, `history`, `rmi` manage images. An image is **layers plus a config**.
- `docker save` and `docker load` move an image as a **file**. The file is an **OCI layout**, so Podman, containerd and skopeo can read it.
- The same image runs under Docker, Podman and containerd, because of the **OCI standards** (page 05).

**Next page:** [11 Ports and environment variables](11-ports-and-environment.md)
