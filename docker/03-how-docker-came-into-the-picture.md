# How Docker Came Into the Picture

> **Before this page:** you have read page [02](02-virtual-machines-to-containers.md). You know a container is a process with namespaces, cgroups and its own filesystem.
>
> **By the end of this page** you can explain that containers existed **before** Docker, what Docker added that made them popular, and how the Docker project changed between 2013 and today.

---

## 1. Docker did not invent containers

Many people think containers began with Docker. They did not. Isolating processes on Unix and Linux is an old idea. In 2013 Docker made it **easy**.

To see why that mattered, look at what came before.

---

## 2. The building blocks (1979 to 2008)

Over thirty years, operating systems collected the pieces you met on page 02.

| Year | Technology | What it added |
|------|-----------|---------------|
| 1979 | **`chroot`** (Unix) | A process sees a chosen folder as its `/`. The first step towards "its own files" |
| 2000 | **FreeBSD jails** | Isolated processes, users and network for each "jail" |
| 2004 | **Solaris Zones** | Containers as a feature of an enterprise operating system |
| 2001 to 2005 | **Linux-VServer, OpenVZ** | Container-like isolation for Linux, but as patches outside the main kernel |
| 2002 onwards | **Linux namespaces** | Private views of mounts, processes, network, hostname and more, added to the kernel step by step |
| 2006 to 2008 | **Linux cgroups** | Limits on CPU, memory and I/O. Merged into the main kernel in 2008 |
| 2008 | **LXC (Linux Containers)** | The first complete container manager built on the **standard** Linux kernel features |

**Read the timeline from left to right.** Each step added one capability. By 2008 Linux had everything needed for containers.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["1979<br/>chroot<br/>own root folder"] --> B["2000<br/>jails<br/>own processes<br/>and network"]
    B --> C["2002 to 2013<br/>namespaces<br/>private views"]
    C --> D["2008<br/>cgroups<br/>resource limits"]
    D --> E["2008<br/>LXC<br/>first full manager"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef milestone fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C,D info
    class E milestone
```

---

## 3. If LXC existed in 2008, why did nothing change?

LXC worked, but it was a tool for **system administrators**. Using it felt like this:

| Task | The LXC-era reality |
|------|---------------------|
| Create a container | Pick or write a **template** script that builds a root filesystem. It varies by distribution |
| Move an app to another host | Copy a big filesystem and its configuration by hand. There was **no standard package format** |
| Share a ready-made environment | No central place to download one from |
| Rebuild the same environment | Re-run scripts and hope the result is the same |
| Understand what is inside | Little tooling to inspect or compare |

The kernel could isolate processes. What was missing was a way for an ordinary **developer** to **package, share and run** an application with a few simple commands.

---

## 4. Docker appears (2013)

A small company called **dotCloud** (founded in 2008) ran a platform-as-a-service. It ran customers' applications in containers, and it needed a good way to build and manage them.

In **March 2013**, at the PyCon conference, dotCloud's founder **Solomon Hykes** gave a five-minute lightning talk and showed a tool called **Docker**. He ran one command, and an application in its own container started. The project was released as **open source**, and interest grew very fast. The company later renamed itself **Docker, Inc.**

Docker did not add a new kernel feature. At first it used LXC underneath. What it added was **everything around the kernel features**.

**Read the diagram:** the five boxes on the left were separate or missing. Docker joined them into one tool.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    K["Kernel features<br/>namespaces<br/>cgroups"] --> D["Docker"]
    I["Image format<br/>layered<br/>and shareable"] --> D
    F["Dockerfile<br/>repeatable build<br/>recipe"] --> D
    R["Docker Hub<br/>a public place<br/>to share images"] --> D
    U["Simple CLI<br/>docker run<br/>docker build"] --> D
    classDef part fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef dock fill:#D5F5E3,stroke:#1E8449,color:#000
    class K,I,F,R,U part
    class D dock
```

| What Docker added | Why it mattered |
|-------------------|-----------------|
| **A layered image format** | Images are built from layers. Shared layers are downloaded and stored once, so images are small to move and quick to rebuild |
| **The `Dockerfile`** | The recipe for an environment is a short text file in version control. Anyone can rebuild the same image |
| **Docker Hub (2014)** | `docker pull` downloads a ready-made image. Common software became available in seconds |
| **A simple command line** | One command to start something. No need to know about namespaces or cgroups |
| **Developer focus** | Developers could run the same image on a laptop and in production. This helped DevOps teams |

The same task in both eras:

| | **Before Docker** | **With Docker** |
|--|-------------------|-----------------|
| Get a database to try | Install packages, edit config, hope nothing conflicts | `docker run` one image |
| Share your app environment | A long README of install steps | Share an image or a Dockerfile |
| Same environment in test and production | Hope the servers match | Run the same image |
| Remove it all again | Hunt for leftover files | Remove the container |

---

## 5. Why it spread so fast

The timing helped as much as the tool.

| Trend | How Docker fitted |
|-------|-------------------|
| **DevOps** | Developers and operations needed one shared artefact to hand over. The image became that artefact |
| **Cloud** | Servers could be created in minutes. Apps needed to be as quick to deploy |
| **Microservices** | Many small services, each with different dependencies, are painful without isolation |
| **Continuous delivery** | Building an image in a pipeline and deploying that exact image gives repeatable releases |
| **Open source** | Anyone could use it, improve it and build tools around it |

---

## 6. What happened next (2014 to today)

Docker grew quickly. Many parts were later split out into separate projects, which is why you will meet several names on the next two pages.

| Year | Event | Why it matters |
|------|-------|----------------|
| 2014 | **Docker 1.0** is released. Docker replaces LXC with its own library, **libcontainer**, written in Go | Docker no longer depends on LXC |
| 2014 | Google open-sources **Kubernetes**. Version 1.0 follows in 2015 | Kubernetes becomes the standard way to run many containers on many machines |
| 2015 | The **Open Container Initiative (OCI)** is formed. Docker donates its runtime code, which becomes **runc** | Vendors agree on **open standards** for images and runtimes. Page 05 explains this |
| 2016 | **Docker 1.11** splits the engine into pieces, including **containerd** and **runc** | The engine is no longer one big program |
| 2017 | Docker gives **containerd** to the **CNCF** (Cloud Native Computing Foundation). The **Moby** project is created as the open-source base of Docker | A neutral home. Other tools can reuse containerd |
| 2018 | **Podman** (Red Hat) and other daemonless tools appear | Alternatives to the Docker engine grow |
| 2022 | Kubernetes **1.24** removes **dockershim**, the built-in bridge to the Docker engine | Kubernetes talks to containerd or CRI-O directly. **Images built with Docker keep working** |

**Read the diagram:** one program became a set of smaller parts with standard interfaces.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["2013<br/>Docker<br/>one program<br/>uses LXC"] --> B["2014<br/>Docker<br/>own library<br/>libcontainer"]
    B --> C["2016<br/>Docker<br/>split into parts<br/>containerd and runc"]
    C --> D["2017 and later<br/>parts live in open<br/>projects with<br/>OCI standards"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef now fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C info
    class D now
```

### What "Kubernetes removed Docker" really meant

In 2020 the announcement that Kubernetes would drop **dockershim** caused panic. The facts:

- Kubernetes did **not** stop running Docker-built images. An image is just an OCI image.
- What ended was an old built-in adapter. Kubernetes now uses **containerd** or **CRI-O** directly, and Docker itself already uses containerd inside.
- You can still use Docker on your laptop and in CI to **build** images. Your cluster **runs** them with another runtime.

---

## 7. Docker the company, Docker the tool

The word "Docker" is used for several things. It helps to separate them.

| Name | What it is |
|------|------------|
| **Docker Engine** | The open-source engine that runs on Linux: the `dockerd` daemon, the `docker` CLI and related parts |
| **Docker CLI** | The `docker` command you type |
| **Docker Desktop** | An application for Windows, macOS and Linux that bundles a Linux VM, the engine, the CLI and extra tools. Larger companies need a paid subscription for it |
| **Docker Hub** | The most widely used public image registry |
| **Docker, Inc.** | The company behind these products |
| **Moby** | The open-source project that Docker Engine is assembled from |

---

## 8. Common mistakes in thinking

| What people think | What is true |
|-------------------|--------------|
| "Docker invented containers" | It made containers **easy and portable**. The kernel features and LXC came first |
| "Docker is a kernel feature" | It is a **tool** built on kernel features |
| "Kubernetes dropped Docker, so my Docker images are useless" | Images follow an open standard. They run on containerd, CRI-O and others |
| "Docker and Docker Desktop are the same thing" | Desktop is a product that bundles the engine. On Linux servers you often install only the engine |
| "Docker = container" | A container can be created by other tools too (Podman, containerd, Kubernetes) |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **chroot** | The oldest step: give a process a different root folder |
| **LXC** | An early Linux container manager built on namespaces and cgroups |
| **dotCloud** | The company where Docker started |
| **Docker Hub** | A public registry of images |
| **Dockerfile** | A text recipe for building an image |
| **libcontainer / runc** | Docker's own code for starting containers, later donated as **runc** |
| **containerd** | The part of Docker that manages containers and images, now an independent project |
| **dockershim** | The old adapter that let Kubernetes talk to Docker |

---

## 10. Try it yourself

No computer is needed.

1. Which three things did **Docker** add that LXC did not offer in a simple way?
2. Put these in order: Docker released, cgroups merged, OCI formed, containerd donated to CNCF.
3. A colleague says "Kubernetes dropped Docker, so we must rebuild all our images." Write two sentences to correct them.
4. Why does the existence of the Dockerfile matter for the "works on my machine" problem from page 01?

---

## 11. Quick recap

- Containers were built from kernel features that took about **thirty years** to appear: `chroot`, jails, namespaces, cgroups.
- **LXC** (2008) used them, but was hard to use and had no standard package format.
- **Docker** (2013) added the **image format, Dockerfile, Docker Hub and a simple CLI**, and made containers easy for developers.
- Docker then **split into smaller parts** (containerd, runc) and helped create **open standards** (OCI).
- Kubernetes removing **dockershim** did **not** break Docker-built images.

**Next page:** [04 The container tool landscape](04-the-container-tool-landscape.md)
