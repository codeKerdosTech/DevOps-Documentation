# OCI and Portable Images

> **Before this page:** you have read page [04](04-the-container-tool-landscape.md). You know that Docker, Podman, containerd and Kubernetes are different tools sitting on the same machinery.
>
> **By the end of this page** you can explain what the **Open Container Initiative (OCI)** is, name its three specifications, describe what is **inside** an image, and explain why an image built with Docker can run with Podman or containerd.

This page shows some real files from inside an image. You can **just read** them now. After page [10](10-images.md) you will be able to run the same commands yourself.

---

## 1. The problem: lock-in

Imagine it is 2014. Every container tool has its **own image format**. You build an image with Tool A. Tool B cannot read it. Your cloud provider supports only Tool C. To move your application you must **rebuild everything**.

This is **vendor lock-in**. Companies do not want to tie their whole delivery process to one product, and the container ecosystem needed a common language.

---

## 2. The solution: the Open Container Initiative

In **June 2015** Docker and other companies (CoreOS, Google, Red Hat and more) created the **Open Container Initiative (OCI)** under the **Linux Foundation**. Its goal is simple:

> Define **open standards** so that any tool can build, store, distribute and run containers in a compatible way.

Docker donated its runtime code, which became **runc**, and its image format became the base of the OCI image specification.

The OCI has **three specifications**. Each one answers one question.

| Specification | Question it answers | In plain words |
|---------------|--------------------|----------------|
| **Image spec** | What does an image look like? | The **package format**: layers, config and a manifest |
| **Distribution spec** | How do I upload and download images? | The **registry API**: how `push` and `pull` talk to a registry |
| **Runtime spec** | How do I run a container? | The **bundle format** and what a runtime must do with it |

**Read the diagram from left to right.** An image is built, pushed to a registry, pulled, and run. Each box names the one specification that covers that step. The tools at each step can be different.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Build<br/>Image spec"] --> B["Push<br/>Distribution spec"]
    B --> C["Pull<br/>Distribution spec"]
    C --> D["Run<br/>Runtime spec"]
    classDef step fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef store fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef run fill:#D5F5E3,stroke:#1E8449,color:#000
    class A step
    class B,C store
    class D run
```

---

## 3. What is inside an image?

An image is **not** a mysterious disk image. It is a set of **ordinary files**: some JSON documents and some `tar` archives. The OCI image spec defines four parts.

| Part | What it is | Think of it as |
|------|-----------|----------------|
| **Layers** | `tar` archives of files. Each layer holds the changes made by one build step | The contents |
| **Config** | A JSON file: environment variables, default command, working directory, which layers, build history | The settings |
| **Manifest** | A JSON file that lists the config and the layers, each with its **digest** and size | The table of contents |
| **Index** (optional) | A JSON file that lists several manifests, for example one per CPU type | The menu of platforms |

**Read the diagram from top to bottom.** You start at the index. The index points to one manifest per platform. The manifest points to the config and the layers.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    I["Index<br/>list of platforms"] --> M1["Manifest<br/>linux/amd64"]
    I --> M2["Manifest<br/>linux/arm64"]
    M1 --> CF["Config<br/>command, env,<br/>history"]
    M1 --> L1["Layer 1<br/>tar of files"]
    M1 --> L2["Layer 2<br/>tar of files"]
    classDef idx fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef man fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef part fill:#D5F5E3,stroke:#1E8449,color:#000
    class I idx
    class M1,M2 man
    class CF,L1,L2 part
```

### 3.1 Digests: the name is the fingerprint

Every part is stored and referenced by its **digest**: `sha256:` followed by the SHA-256 hash of its content. A digest has two useful properties:

- **Same content, same digest.** Two images that share a layer share the same digest, so the layer is stored and downloaded once.
- **Different content, different digest.** If even one byte changes, the digest changes. A registry or a runtime can **verify** that what it received is exactly what was published.

---

## 4. Look inside a real image

We will look inside the small image `alpine:3.20`. These steps use commands you will learn on pages 06 to 10, so read them as a guided tour for now.

**Command** (save the image as a file and unpack it):
```bash
docker save alpine:3.20 -o alpine.tar
mkdir x && tar -xf alpine.tar -C x
cd x
ls
```
**Sample Output:**
```text
blobs
index.json
manifest.json
oci-layout
repositories
```

The folder follows the **OCI image layout**. Two files tell us what it is.

**Command:**
```bash
cat oci-layout
```
**Sample Output:**
```text
{"imageLayoutVersion": "1.0.0"}
```

### 4.1 The index

**Command:**
```bash
cat index.json
```
**Sample Output** (line breaks added for reading):
```json
{
  "schemaVersion": 2,
  "mediaType": "application/vnd.oci.image.index.v1+json",
  "manifests": [
    {
      "mediaType": "application/vnd.oci.image.manifest.v1+json",
      "digest": "sha256:63f227048c13ddea8a12507cd21e61ad3a37da419a3fe0d1ffc318ccb9cd1fec",
      "size": 400,
      "annotations": {
        "io.containerd.image.name": "docker.io/library/alpine:3.20",
        "org.opencontainers.image.ref.name": "3.20"
      }
    }
  ]
}
```

Notice the media type: `application/vnd.oci.image.index.v1+json`. **This is the OCI format**, written by Docker.

### 4.2 The manifest

The digest above is the **file name** of the manifest inside the `blobs/sha256` folder.

**Command:**
```bash
cat blobs/sha256/63f227048c13ddea8a12507cd21e61ad3a37da419a3fe0d1ffc318ccb9cd1fec
```
**Sample Output** (line breaks added for reading):
```json
{
  "schemaVersion": 2,
  "mediaType": "application/vnd.oci.image.manifest.v1+json",
  "config": {
    "mediaType": "application/vnd.oci.image.config.v1+json",
    "digest": "sha256:bf8527eb54c3680e728d5b4b383a8ba730d72dae7236fbc8dff97ed6b224a731",
    "size": 612
  },
  "layers": [
    {
      "mediaType": "application/vnd.oci.image.layer.v1.tar",
      "digest": "sha256:08bc4e534116aa76b16015484b82eac51f9a593416feae9296c8a2d4bb7aa4a2",
      "size": 8092160
    }
  ]
}
```

It says: "this image has **one config** and **one layer**, and here are their digests."

### 4.3 The config

**Command:**
```bash
cat blobs/sha256/bf8527eb54c3680e728d5b4b383a8ba730d72dae7236fbc8dff97ed6b224a731
```
**Sample Output** (formatted for reading):
```json
{
  "architecture": "amd64",
  "config": {
    "Env": ["PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"],
    "Cmd": ["/bin/sh"],
    "WorkingDir": "/"
  },
  "history": [
    {
      "created_by": "ADD alpine-minirootfs-3.20.10-x86_64.tar.gz / # buildkit",
      "comment": "buildkit.dockerfile.v0"
    },
    {
      "created_by": "CMD [\"/bin/sh\"]",
      "comment": "buildkit.dockerfile.v0",
      "empty_layer": true
    }
  ],
  "os": "linux",
  "rootfs": {
    "type": "layers",
    "diff_ids": ["sha256:08bc4e534116aa76b16015484b82eac51f9a593416feae9296c8a2d4bb7aa4a2"]
  }
}
```

This is everything a runtime needs to know: the **default command** (`/bin/sh`), the environment and the working directory. The `history` is the recipe that built the image. You can read the two Dockerfile instructions that created it, `ADD` and `CMD`. (Some fields are left out of this listing to keep it short.)

### 4.4 The layer

The layer is a plain `tar` file.

**Command:**
```bash
tar -tf blobs/sha256/08bc4e534116aa76b16015484b82eac51f9a593416feae9296c8a2d4bb7aa4a2 | head -5
```
**Sample Output:**
```text
bin/
bin/arch
bin/ash
bin/base64
bin/bbconfig
```

These are the files of the Alpine Linux user space. **That is the container's future `/bin`.**

### 4.5 The name really is the fingerprint

**Command:**
```bash
sha256sum blobs/sha256/63f227048c13ddea8a12507cd21e61ad3a37da419a3fe0d1ffc318ccb9cd1fec | cut -c1-64
```
**Sample Output:**
```text
63f227048c13ddea8a12507cd21e61ad3a37da419a3fe0d1ffc318ccb9cd1fec
```

The hash of the file **equals its own file name**. Nobody can change the content without changing the name.

---

## 5. The runtime spec: a bundle

Now the other end. A low-level runtime such as **runc** does not understand registries or layers. It is given a **bundle**: a folder with two things.

| In the bundle | What it holds |
|---------------|---------------|
| `rootfs/` | The image's layers **unpacked into one folder**: the container's future `/` |
| `config.json` | The runtime config: which command to run, which user, which **namespaces**, which mounts, which **limits** |

So the full story of "pull and run" is:

1. A high-level runtime (containerd) pulls the image and **unpacks** the layers into `rootfs/`.
2. It writes a `config.json` from the image config and your options.
3. It tells the low-level runtime (runc): "run this bundle."
4. runc asks the kernel to create the namespaces and cgroups and start the process.

**Read the diagram:** an image is turned into a bundle, and a bundle becomes a process.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Image<br/>layers + config"] -- "unpack" --> B["Bundle<br/>rootfs folder<br/>+ config.json"]
    B -- "runc run" --> C["Container<br/>a Linux process"]
    classDef img fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef bun fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ctr fill:#D5F5E3,stroke:#1E8449,color:#000
    class A img
    class B bun
    class C ctr
```

Here is a real bundle. `runc spec` writes a default `config.json`. Its `linux.namespaces` list is page 02's list of walls, written down.

**Command:**
```bash
mkdir rootfs
docker create --name tmp alpine:3.20
docker export tmp | tar -x -C rootfs
docker rm tmp
runc spec
ls
```
**Sample Output** (the `docker` commands also print the container name):
```text
config.json
rootfs
```

**Command:**
```bash
python3 -c "import json; c=json.load(open('config.json')); print(json.dumps(c['linux']['namespaces'])); print(json.dumps(c['root']))"
```
**Sample Output:**
```text
[{"type": "pid"}, {"type": "network"}, {"type": "ipc"}, {"type": "uts"}, {"type": "mount"}, {"type": "cgroup"}]
{"path": "rootfs", "readonly": true}
```

A "container" is, in the end, **a folder of files and a JSON file** handed to the kernel.

---

## 6. Why one image runs everywhere

Because every tool follows the same three specifications:

| If a tool... | ...it must follow the... |
|--------------|--------------------------|
| builds images (Docker, Buildah, Kaniko) | **Image spec**, so the result is readable by anyone |
| pushes and pulls (Docker, Podman, skopeo, containerd) | **Distribution spec**, so every registry works with every client |
| runs containers (runc, crun, gVisor, Kata) | **Runtime spec**, so every runtime accepts the same bundle |

**Read the diagram:** three different builders on the left, one standard image in the middle, four different runners on the right.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    B1["Docker build"] --> IM["OCI image<br/>in a registry"]
    B2["Buildah"] --> IM
    B3["Kaniko or<br/>BuildKit"] --> IM
    IM --> R1["Docker"]
    IM --> R2["Podman"]
    IM --> R3["containerd"]
    IM --> R4["Kubernetes<br/>with CRI-O"]
    classDef build fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef img fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef run fill:#D5F5E3,stroke:#1E8449,color:#000
    class B1,B2,B3 build
    class IM img
    class R1,R2,R3,R4 run
```

### 6.1 A look at the real registry

The registry is the shared place. This command asks Docker Hub what `alpine:3.20` is made of.

**Command:**
```bash
docker buildx imagetools inspect alpine:3.20
```
**Sample Output** (shortened):
```text
Name:      docker.io/library/alpine:3.20
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:d9e853e87e55526f6b2917df91a2115c36dd7c696a35be12163d44e6e2a4b6bc

Manifests:
  Name:        docker.io/library/alpine:3.20@sha256:c64c687cbea9300178b30c95835354e34c4e4febc4badfe27102879de0483b5e
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    linux/amd64
```

The top-level object is an **OCI image index**. It lists a manifest for the `linux/amd64` platform. This is how one tag such as `alpine:3.20` can give you the right image on an Intel laptop and on an ARM server. (The real registry listing also shows extra entries for build attestations. Those are not images you run.)

---

## 7. Using the same image with other tools

Because of the OCI standards, these commands work with **the same image** as Docker. They are shown for reference. You need the tool installed, so they are **not run on this page**. Page [10](10-images.md) uses the first group with Docker.

**Pull straight from the registry with another tool:**
```bash
podman pull docker.io/library/alpine:3.20
podman run --rm docker.io/library/alpine:3.20 echo "hello from podman"

nerdctl run --rm docker.io/library/alpine:3.20 echo "hello from containerd"
```

**Move an image you built locally from Docker to another tool, with no registry:**
```bash
docker save alpine:3.20 -o alpine.tar

podman load -i alpine.tar
nerdctl load -i alpine.tar
sudo ctr images import alpine.tar
```

**Copy between storage types with skopeo:**
```bash
skopeo copy docker-daemon:alpine:3.20 oci-archive:alpine-oci.tar
skopeo copy docker://docker.io/library/alpine:3.20 containers-storage:alpine:3.20
```

| Tool | Command | What it does |
|------|---------|--------------|
| Podman | `podman load -i file.tar` | Reads a Docker or OCI archive |
| nerdctl | `nerdctl load -i file.tar` | Same, for containerd |
| `ctr` | `ctr images import file.tar` | containerd's low-level CLI |
| skopeo | `skopeo copy SOURCE DEST` | Copies between a registry, a Docker daemon, a folder or an archive |

Use **full image names** (`docker.io/library/alpine:3.20`) with Podman and containerd tools. They do not assume Docker Hub the way Docker does.

---

## 8. Where portability stops

OCI makes the **image** portable. A few things can still differ.

| Gotcha | Explanation |
|--------|-------------|
| **CPU type** | An `amd64` image does not run natively on `arm64`. Use multi-platform images (an index with several manifests) |
| **Operating system** | A `linux` image needs a Linux kernel. A `windows` image needs Windows |
| **Docker-only Dockerfile features** | The OCI image format has no field for `HEALTHCHECK`, `SHELL` or `ONBUILD`. When Podman or Buildah builds in OCI format, it can drop them with a warning. To keep them, build in Docker format (`--format docker`) |
| **Runtime options** | `docker run` flags are not part of the image. Port mapping, volumes and limits are given again each time you run it |
| **Older format** | Some registries still hold the older **Docker image format** (`application/vnd.docker.distribution.manifest.v2+json`). Modern tools read both |

---

## 9. Common mistakes in thinking

| What people think | What is true |
|-------------------|--------------|
| "OCI is a product" | It is a **set of standards**. Docker, Podman and containerd implement them |
| "A Docker image only works with Docker" | It is an OCI image and works with any OCI-compatible tool |
| "An image is a virtual disk" | It is a set of JSON files and `tar` layers |
| "The tag identifies the content" | A tag is a **movable label**. The **digest** identifies the content |
| "The image contains the running container" | The image is the **read-only template**. A container is created from it |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **OCI** | Open Container Initiative: the group that defines container standards |
| **Image spec** | The standard for the image format |
| **Distribution spec** | The standard for registry push and pull |
| **Runtime spec** | The standard for running a container from a bundle |
| **Layer** | A `tar` of files from one build step |
| **Manifest** | JSON listing an image's config and layers |
| **Index** | JSON listing several manifests, one per platform |
| **Digest** | `sha256:` plus the hash of the content. It identifies content exactly |
| **Bundle** | A `rootfs` folder plus a `config.json`. What runc runs |

---

## 11. Try it yourself

1. Name the three OCI specifications and say which question each answers.
2. Open the manifest in section 4.2. What are the two kinds of things it points to?
3. Why can two different images **share** a layer on disk? Which property of the digest makes this safe?
4. You change one character in a file inside a layer. What happens to the layer's digest, and what happens to the manifest's digest?
5. You build an image on an Apple silicon laptop (`arm64`) and deploy it to an `amd64` server. What could go wrong, and what feature of the index can solve it?
6. **After page 10:** run the commands in section 4 on `alpine:3.20` and check that your digests match.

---

## 12. Quick recap

- The **OCI** defines three open standards: **image**, **distribution** and **runtime**.
- An image is **JSON plus `tar` layers**: an index, manifests, a config and layers, all named by their **digest**.
- A runtime runs a **bundle**: a `rootfs` folder and a `config.json` that lists namespaces and limits.
- Because Docker, Podman, containerd and Kubernetes follow the standards, **one image runs under any of them**.
- The limits to portability are the **CPU type**, the **OS** and a few Docker-only Dockerfile features.

You now have the background. **Next you start using Docker.**

**Next page:** [06 Install and verify](06-install-and-verify.md)
