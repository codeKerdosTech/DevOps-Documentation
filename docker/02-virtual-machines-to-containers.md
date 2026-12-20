# From Virtual Machines to Containers

> **Before this page:** you have read page [01](01-the-problem-before-containers.md). You know why an app and its environment should travel together.
>
> **By the end of this page** you can explain what a container really is, how it differs from a virtual machine, and which three Linux features make containers possible.

There are **no Docker commands on this page** either. We are building the mental model first.

---

## 1. Why copy a whole operating system?

Page 01 ended with virtual machines. They isolate well, but every VM carries a **complete operating system**. Ask yourself:

> Billing and Reports only needed different **Python versions**. Why did we copy a whole operating system, including its kernel, just to get that?

The answer is: we did not have to. The idea behind containers is to **isolate the application, not the whole machine**.

---

## 2. The big idea: share the kernel

An operating system has two parts:

| Part | What it is | Example |
|------|------------|---------|
| **Kernel** | The core that talks to hardware and manages processes, memory, files and network | The Linux kernel |
| **User space** | Everything else: shell, libraries, tools, package manager, your app | Ubuntu's `bash` and `apt`, Alpine's `apk`, Python, `openssl` |

Ubuntu, Debian, Alpine and Red Hat all use the **same Linux kernel** at heart. They differ in user space.

A VM duplicates **both** parts. A container duplicates **only user space** and **shares the host's kernel**.

**Read the two diagrams from the bottom up.** In the VM diagram there are two kernels on top of the host. In the container diagram there is only **one** kernel, and the containers sit directly on it.

**Virtual machines:**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    A1["Billing app<br/>Python 3.8"] --> K1["Guest OS 1<br/>with its own kernel"]
    A2["Reports app<br/>Python 3.11"] --> K2["Guest OS 2<br/>with its own kernel"]
    K1 --> HV["Hypervisor"]
    K2 --> HV
    HV --> HW["Host hardware"]
    classDef app fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef os fill:#FADBD8,stroke:#B03A2E,color:#000
    classDef hv fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef hw fill:#E5E7E9,stroke:#566573,color:#000
    class A1,A2 app
    class K1,K2 os
    class HV hv
    class HW hw
```

**Containers:**

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    C1["Container 1<br/>Billing + Python 3.8<br/>+ its libraries"] --> RT["Container runtime"]
    C2["Container 2<br/>Reports + Python 3.11<br/>+ its libraries"] --> RT
    RT --> K["ONE shared host kernel"]
    K --> HW["Host hardware"]
    classDef c fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef rt fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef k fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef hw fill:#E5E7E9,stroke:#566573,color:#000
    class C1,C2 c
    class RT rt
    class K k
    class HW hw
```

Nothing is booted. No second kernel starts. A container starts like any other program, which is why it can start in a fraction of a second.

---

## 3. Containers and VMs side by side

| | **Virtual machine** | **Container** |
|--|--------------------|---------------|
| What is virtualized | The hardware | The operating system's view (what a process can see) |
| Has its own kernel | Yes | **No**, it shares the host kernel |
| Typical size | Gigabytes | Megabytes to a few hundred megabytes |
| Start time | Often a minute | Often under a second |
| How many per server | A handful to dozens | Dozens to hundreds |
| Isolation strength | **Stronger** (hardware boundary) | Weaker (kernel is shared) |
| Can run a different OS | Yes (Windows VM on a Linux host) | No (a Linux container needs a Linux kernel) |

Neither is "better". They answer different needs. Cloud providers often run **containers inside VMs**, so you get the strong wall of a VM and the speed of containers.

---

## 4. So what is a container, really?

This is the most important sentence of the whole series:

> **A container is an ordinary Linux process (or a group of them) that has been given a private view of the system and a limit on what it can use.**

It is not a tiny VM. There is no "container" object in the Linux kernel. A container is built from **three** features that Linux already had:

| Feature | Controls | Question it answers |
|---------|----------|---------------------|
| **Namespaces** | What the process can **see** | Which processes, network interfaces, mounts and hostname exist for me? |
| **Control groups (cgroups)** | What the process can **use** | How much CPU, memory and disk I/O may I consume? |
| **A root filesystem** (from the image) | What files the process **has** | Which libraries, tools and config are on my disk? |

**Read the diagram:** the three boxes on the left are combined to make the box on the right.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    N["Namespaces<br/>what it can SEE"] --> C["Container<br/>one ordinary<br/>Linux process"]
    G["cgroups<br/>what it can USE"] --> C
    F["Image filesystem<br/>what files it HAS"] --> C
    classDef part fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ctr fill:#D5F5E3,stroke:#1E8449,color:#000
    class N,G,F part
    class C ctr
```

### 4.1 Namespaces: a private view

A **namespace** wraps a system resource so that the processes inside see their **own copy**.

| Namespace | The process gets its own... | Effect |
|-----------|-----------------------------|--------|
| `pid` | Process numbering | The first process inside is PID 1 and cannot see host processes |
| `net` | Network interfaces, IP address, routing, ports | Two containers can both listen on port 80 |
| `mnt` | Mount points (the filesystem tree) | The container sees only its own files |
| `uts` | Hostname | Each container has its own hostname |
| `ipc` | Shared memory and message queues | Containers do not share memory by accident |
| `user` | User and group ID mapping | `root` inside can be an ordinary user outside |
| `cgroup` | View of the cgroup tree | The container cannot see host resource settings |

**Same process, two views.** The nginx program started in a container is one process on the host. The host numbers it from the host's list. The container numbers it from its own list.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    P["ONE nginx process"] --> H["Host view<br/>PID 15761<br/>sees all host processes"]
    P --> I["Container view<br/>PID 1<br/>sees only itself"]
    classDef proc fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef view fill:#D6EAF8,stroke:#2874A6,color:#000
    class P proc
    class H,I view
```

You will see this with your own eyes on page [09](09-look-inside-a-container.md).

### 4.2 Control groups: a limit on use

Without limits, one container could eat all the memory of the host. A **cgroup** puts a fence around a group of processes and sets the maximum they may use.

| You can limit | Example |
|---------------|---------|
| Memory | At most 512 MB. If the process goes over, the kernel kills it (the famous **OOMKilled**) |
| CPU | At most half a CPU |
| Process count | At most 100 processes, to stop a fork bomb |
| Disk I/O | At most some read/write speed |

This is the answer to the **noisy neighbour** problem from page 01.

### 4.3 The root filesystem: its own files

A container needs to see its own `/bin`, `/lib` and `/etc`, not the host's. The **image** supplies these files, and the `mnt` namespace makes them the container's `/`. Python 3.8 for Billing and Python 3.11 for Reports can each sit in their own image, and neither sees the other.

This solves the **dependency conflict** problem.

---

## 5. A helpful picture: an apartment building

| Building | Containers |
|----------|------------|
| The foundation, pipes and electricity | The **host kernel**, shared by everyone |
| Each apartment has its own door and walls | **Namespaces**: you cannot see into your neighbour's flat |
| Each apartment has its own electricity meter and a limit | **cgroups**: you cannot use everything |
| The furniture in your flat | The **image filesystem**: your own libraries and tools |

A VM is closer to a **separate house** for every family, each with its own foundation. That is stronger, but it costs much more.

---

## 6. The cost of sharing the kernel

Because all containers on a host use **one kernel**:

| Consequence | Meaning |
|-------------|---------|
| **A Linux container needs a Linux kernel.** | You cannot run a Linux container directly on Windows or macOS. Docker Desktop quietly starts a small **Linux VM** and runs your containers inside it |
| **Containers match the CPU type.** | An image built for `amd64` does not run natively on `arm64` (Apple silicon, AWS Graviton) unless it is built for both |
| **A kernel bug can affect every container.** | The wall is thinner than a VM's wall |
| **You cannot run an older or different kernel in a container.** | Kernel modules and kernel version come from the host |

Security is handled by adding more fences, for example restricted system calls (seccomp), dropped privileges (capabilities), non-root users and rootless mode. Where isolation must be as strong as a VM, tools such as **gVisor** and **Kata Containers** add another layer. Page 04 introduces them.

---

## 7. A first look at image and container

You will meet these two words on every page from now on.

| | **Image** | **Container** |
|--|-----------|---------------|
| What it is | A **read-only package**: files plus the default command to run | A **running (or stopped) instance** made from an image |
| Compare to | A recipe, a class, a program file on disk | A meal, an object, a running program |
| Changes | Never changes once built | Has a thin writable layer on top that is thrown away with the container |
| How many | One image... | ...can start **many** containers |

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    I["One image<br/>read only"] --> A["Container A"]
    I --> B["Container B"]
    I --> C["Container C"]
    classDef img fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef ctr fill:#D5F5E3,stroke:#1E8449,color:#000
    class I img
    class A,B,C ctr
```

---

## 8. When to choose what

| Situation | Better fit |
|-----------|-----------|
| Package and ship an app the same way everywhere | Container |
| Many small services on shared hardware | Container |
| Fast scaling and short-lived jobs | Container |
| You need a different operating system or kernel | VM |
| Strong isolation between untrusted tenants | VM, or containers inside VMs, or a sandboxed runtime |
| Running a full desktop or a legacy app that expects a whole OS | VM |

---

## 9. Common mistakes in thinking

| What people think | What is true |
|-------------------|--------------|
| "A container is a lightweight VM" | It is a **process** with a private view. There is no second kernel |
| "Containers are always more secure than plain processes" | They add isolation, but the kernel is shared. Security still needs care |
| "I can run a Windows container on my Linux server" | Not without a different setup. The container uses the host's kernel |
| "Containers replace VMs" | They are used together all the time |
| "Deleting a container deletes my image" | The image stays. Only the running instance goes |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Kernel** | The core of the operating system, shared by all containers on a host |
| **User space** | Libraries, tools and your app, which differ per image |
| **Namespace** | A private view of one kind of resource (processes, network, mounts...) |
| **cgroup** | A limit on how much CPU, memory or I/O a group of processes may use |
| **Image** | A read-only package of files and a default command |
| **Container** | A running instance of an image |
| **Hypervisor** | The program that creates VMs |

---

## 11. Try it yourself

No computer is needed.

1. In your own words, finish the sentence: "A container is not a small VM, because..."
2. Draw (on paper) three Linux processes, and then draw a wall around two of them. Label the wall with the names of the three features that build it.
3. A teammate says: "I will build my container on Windows and run it on our Linux server, and the kernel will be Windows." What is wrong with this sentence?
4. Two containers both need to listen on port 80 on the same host. Which namespace makes that possible?
5. A container uses 3 GB of memory and is killed, while the other containers on the host keep running. Which feature caused this?

---

## 12. Quick recap

- A VM virtualizes **hardware** and carries its own kernel. A container isolates **processes** and **shares the host kernel**.
- A container is an **ordinary process** with three things: **namespaces** (what it sees), **cgroups** (what it can use) and an **image filesystem** (what files it has).
- Containers are small and fast, but the isolation is weaker than a VM's and they need a **Linux kernel**.
- An **image** is the read-only package. A **container** is a running instance of it.

**Next page:** [03 How Docker came into the picture](03-how-docker-came-into-the-picture.md)
