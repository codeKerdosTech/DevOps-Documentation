# The Container Tool Landscape

> **Before this page:** you have read page [03](03-how-docker-came-into-the-picture.md). You know Docker was split into smaller parts and that other tools exist.
>
> **By the end of this page** you can name the main container tools used in industry, say what each one does, and explain which tool sits at which **layer**.

---

## 1. Too many names

Read this sentence from a job advert:

> "Experience with Docker, containerd, Podman, Buildah, CRI-O and Kubernetes."

It sounds like six competing products. They are **not**. Some of them do different jobs and work together. Some replace each other. To tell which, we need to ask: **what job does this tool do?**

---

## 2. The five jobs

Running containers involves five different jobs. A tool may do one of them or several.

| Job | The question | Examples |
|-----|--------------|----------|
| **1. Developer tool (CLI and engine)** | "How do I run and manage containers by typing commands?" | Docker Engine, Podman, nerdctl |
| **2. High-level runtime** | "Who pulls images, keeps them on disk, and manages container life?" | containerd, CRI-O |
| **3. Low-level runtime** | "Who actually creates the isolated process using the kernel?" | runc, crun, gVisor (`runsc`), Kata Containers |
| **4. Image builder** | "How do I build an image?" | BuildKit (inside Docker), Buildah, Kaniko |
| **5. Orchestrator** | "How do I run thousands of containers across many machines?" | Kubernetes, Docker Swarm, Nomad |

A sixth helper job is **moving images around** without running them. The tool for that is **skopeo**.

---

## 3. The stack: who calls whom

Tools call each other in a chain. The tool you type at is on the left. The kernel is on the right.

**Read the diagram in three rows.** Each row is one real way to start a container. All three end at **the same low-level runtime and the same kernel**.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    D1["docker CLI"] --> D2["dockerd<br/>Docker engine"] --> D3["containerd"] --> R["runc<br/>or crun"]
    P1["podman CLI"] --> P2["no daemon<br/>runs directly"] --> R
    K1["kubelet<br/>Kubernetes"] --> K2["containerd<br/>or CRI-O"] --> R
    R --> KN["Linux kernel<br/>namespaces<br/>cgroups"]
    classDef cli fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef mid fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef low fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef kern fill:#E5E7E9,stroke:#566573,color:#000
    class D1,P1,K1 cli
    class D2,D3,P2,K2 mid
    class R low
    class KN kern
```

This is the key idea behind the whole page: **different tools at the top, the same machinery underneath.** That is why an image built by one tool runs under another.

---

## 4. The tools, one by one

### 4.1 Docker Engine

The tool you will learn in this series.

| | |
|--|--|
| **Layer** | Developer tool and engine. Contains the `docker` CLI and the `dockerd` daemon |
| **Underneath** | It uses **containerd**, which uses **runc** |
| **Builds images** | Yes, with **BuildKit** |
| **Needs a background daemon** | Yes (`dockerd`) |
| **Good at** | The best-known developer experience, huge documentation, Docker Hub integration, Docker Compose |
| **Watch out** | A single always-running daemon, usually run as root. Docker Desktop needs a paid plan for larger companies |

### 4.2 containerd

| | |
|--|--|
| **Layer** | High-level runtime |
| **What it does** | Pulls images, stores them, creates containers and manages their lifecycle, then asks **runc** to start them |
| **Used by** | Docker Engine (inside), Kubernetes on most managed clouds such as EKS, GKE and AKS |
| **CLI** | `ctr` (for debugging) and `nerdctl` (a Docker-compatible CLI) |
| **Status** | Graduated project of the **CNCF** |

### 4.3 CRI-O

| | |
|--|--|
| **Layer** | High-level runtime made **only for Kubernetes** |
| **What it does** | Implements the Kubernetes **CRI** (Container Runtime Interface) and nothing more |
| **Used by** | Red Hat OpenShift and other Kubernetes distributions |
| **CLI** | `crictl` for troubleshooting, not a friendly everyday tool |

### 4.4 Podman

| | |
|--|--|
| **Layer** | Developer tool, like Docker |
| **Difference** | **Daemonless**: each `podman` command starts the container directly. **Rootless** by design, so a normal user can run containers without root |
| **Commands** | Almost the same as Docker, so `podman run` and `podman ps` feel familiar |
| **Extra** | Can group containers into **pods** (like Kubernetes pods) and generate Kubernetes YAML |
| **Made by** | Red Hat. Common on RHEL, Fedora and CentOS Stream |

### 4.5 runc, crun and sandboxed runtimes

These are the **low-level runtimes**. They read an OCI bundle and make the kernel create the isolated process. Page 05 shows what a bundle is.

| Runtime | Idea |
|---------|------|
| **runc** | The reference OCI runtime, written in Go. Used by Docker and most others |
| **crun** | The same job written in C. Lighter and faster. Default in Podman on many systems |
| **gVisor (`runsc`)** | Puts a user-space "mini kernel" between the container and the real kernel, for stronger isolation |
| **Kata Containers** | Runs each container inside a very small VM, to get VM-level isolation with a container workflow |
| **Firecracker** | A micro-VM technology designed for fast-starting, isolated workloads, used by AWS in services such as Lambda and Fargate |

### 4.6 Image builders

| Builder | What it is |
|---------|------------|
| **BuildKit** | The modern builder inside Docker (the default since Docker 23). Faster, runs steps in parallel, better caching. Can also run on its own |
| **Buildah** | Builds OCI images **without a daemon**. Can build from a Dockerfile or step by step in a script. Works well with Podman |
| **Kaniko** | Built images **inside a Kubernetes pod** without Docker or root access. The original Google project has been archived, and community forks continue. Check its status before you choose it |
| **Cloud builders** | Services such as Google Cloud Build, GitHub Actions and similar run builds for you |

### 4.7 Image tools: skopeo

**skopeo** copies and inspects images **between registries and storage**, without starting a container and without a daemon. For example, it can copy an image from Docker Hub to your private registry, or look at an image's details before you pull it.

### 4.8 Orchestrators

An **orchestrator** decides **which machine** runs **which container**, restarts failed ones and scales them.

| Orchestrator | Notes |
|--------------|-------|
| **Kubernetes** | The industry standard. Talks to a runtime through the **CRI**, usually containerd or CRI-O |
| **Docker Swarm** | Built into Docker. Simpler, but far less common today |
| **Nomad** | HashiCorp's scheduler. Can run containers and other workloads |
| **Managed services** | AWS ECS and Fargate, Google Cloud Run, Azure Container Apps |

### 4.9 Other names you may hear

| Name | What it is |
|------|------------|
| **LXC / LXD / Incus** | **System containers**. They behave like a lightweight VM (a full init system, many processes) rather than a single application |
| **Apptainer (Singularity)** | Containers for **high-performance computing** and science clusters |
| **Windows containers** | Containers that share the **Windows** kernel. They only run on Windows hosts |
| **Rancher Desktop, Podman Desktop, Colima, OrbStack** | Desktop applications that give you a Linux VM and a container runtime on a laptop. Alternatives to Docker Desktop |
| **rkt** | An early rival from CoreOS. It was discontinued. It mattered because it pushed the industry towards open standards |

---

## 5. How Kubernetes fits

Kubernetes does not run containers by itself. Each node has an agent called the **kubelet**. The kubelet speaks the **CRI** to a runtime. The runtime does the real work.

**Read the diagram from left to right.** Kubernetes decides, the runtime does.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Kubernetes<br/>control plane<br/>decides what runs"] --> B["kubelet<br/>on each node"]
    B -- "CRI" --> C["containerd<br/>or CRI-O"]
    C --> D["runc<br/>creates the<br/>containers"]
    classDef k fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef rt fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef low fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B k
    class C rt
    class D low
```

On your **laptop** you build and test with Docker. In the **cluster**, Kubernetes pulls the same image and runs it with containerd or CRI-O. The image is the same in both places.

---

## 6. Which tool for which person?

| You are... | You will most often use |
|-----------|-------------------------|
| A developer on a laptop | Docker Desktop, or Podman Desktop, Rancher Desktop, Colima |
| Building images in a CI pipeline | Docker with BuildKit, or Buildah |
| Building images inside Kubernetes without a daemon | Buildah, or a Kaniko fork, or BuildKit in a pod |
| Running a Kubernetes cluster | containerd or CRI-O |
| On RHEL, Fedora or an environment that avoids a root daemon | Podman |
| Moving images between registries | skopeo |
| Needing stronger isolation | gVisor, Kata Containers or Firecracker |

**Why learn Docker first?** It has the clearest commands and the most documentation. The ideas (images, containers, registries, layers) are the same everywhere. After this series, switching to Podman is mostly a matter of changing the word `docker` to `podman`.

---

## 7. Common mistakes in thinking

| What people think | What is true |
|-------------------|--------------|
| "containerd and Docker are rivals" | Docker **uses** containerd inside |
| "Podman can't run Docker images" | It can. Images follow the OCI standard |
| "CRI-O is a Docker alternative for developers" | It is built only for Kubernetes |
| "runc is a competitor to Docker" | It is a small part that Docker, containerd and CRI-O all call |
| "Kubernetes needs Docker installed" | Not any more. It needs a CRI runtime, usually containerd |
| "The daemonless tool is always better" | It avoids a root daemon, but the Docker experience and ecosystem are still the most common |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Container engine** | The tool you type at, such as Docker or Podman |
| **High-level runtime** | Manages images and container lifecycle (containerd, CRI-O) |
| **Low-level runtime** | Asks the kernel to create the isolated process (runc, crun) |
| **Daemon** | A program that runs in the background and waits for commands |
| **Daemonless** | No background program. The command starts the container itself |
| **Rootless** | Runs containers without root privileges |
| **CRI** | The interface Kubernetes uses to talk to a container runtime |
| **Orchestrator** | Decides where many containers run and keeps them healthy |

---

## 9. Try it yourself

No computer is needed.

1. Copy the five jobs from section 2 and write one tool name next to each from memory.
2. In the stack diagram, which element appears in **all three** rows? What does that tell you about running one image with different tools?
3. A cluster uses CRI-O. Your team builds images with Docker. Will the cluster run them? Why?
4. You must build an image inside a CI job that has **no Docker daemon** and no root access. Which tools from this page could you consider?
5. Explain in one sentence the difference between **containerd** and **runc**.

---

## 10. Quick recap

- Container tools do **five jobs**: developer CLI, high-level runtime, low-level runtime, image builder and orchestrator.
- **Docker** = CLI + engine, built on **containerd**, which uses **runc**.
- **Podman** does the developer job **without a daemon** and can run without root.
- **containerd** and **CRI-O** are the runtimes Kubernetes uses.
- **runc** or **crun** do the final step: ask the kernel to create the container.
- **Buildah, BuildKit and Kaniko** build images. **skopeo** moves them.
- Different tools on top, **the same standards underneath**. The next page explains those standards.

**Next page:** [05 OCI and portable images](05-oci-and-portable-images.md)
