# The Problem Before Containers

**It is Friday, 6 p.m.** Asha's new feature works. She has tested it ten times on her laptop. She releases it, closes the lid and heads home.

**6:20 p.m.** Her phone rings. The website is down.

**9:45 p.m.** Three engineers are still staring at the same code, asking the same question: *"It works on my laptop. Why not on the server?"*

This is not only a beginner's problem. In August 2012 the trading company Knight Capital released new software to eight servers. **One server did not get it.** In about 45 minutes the company [lost more than 440 million dollars](https://www.sec.gov/litigation/admin/2013/34-70694.pdf). Machines that were supposed to be the same were not.

### Now look at this

```bash
docker run -d -p 8080:80 nginx
```

**One line.** After a short download, a real web server is running on your computer, and you can open it at `http://localhost:8080`. You did not install a web server. You did not edit a configuration file. The same line does the same job on a laptop, a test server or a cloud machine that has Docker.

How can one line do that? **That is what this series is about.**

### The idea in one picture: the shipping container

Before the 1950s, ships were loaded sack by sack and barrel by barrel. Every cargo had its own shape and needed its own handling. Then came one **standard steel box**. Cranes, ships and trucks no longer cared what was inside.

Docker does the same for software:

| Shipping | Software |
|----------|----------|
| Goods packed in a box | Your app packed with everything it needs |
| Any crane can lift the box | Any machine with Docker can run the package |
| The box stays closed on the journey | What you tested is what you release |

### What you will be able to do

| After | You can |
|-------|---------|
| **Part 1** (pages 01 to 05) | Explain what a container really is, not just repeat the word |
| **Part 2** (pages 06 to 14) | Run, inspect, connect and clean up containers |
| **Part 3** (pages 15 to 36) | Package **your own** application into an image |
| **Part 4** (pages 37 to 40) | Start a website, its API, database and cache with **one command** |
| **Part 5** (pages 41 and 42) | Ship images through a CI/CD pipeline and fix them when they break |

> **Before this page:** nothing. You do not need to know Docker. You only need to have seen a server, an application and a terminal.
>
> **By the end of this page** you can solve the mystery of Asha's Friday: why "it works on my machine" happens, why giving every app its own server or virtual machine is expensive, and what a better answer must look like.

You do not need to type anything on this page. **First feel the problem. Then the solution will make sense.**

---

## 1. The release that worked everywhere except production

So what happened to Asha? Her small web application ran perfectly on her laptop. Then it met two other machines.

| Where | What happens |
|-------|--------------|
| Asha's laptop | Works |
| Test server | Crashes: `ModuleNotFoundError` |
| Production server | Starts, then gives wrong results |

Nobody changed the code between the three places. **The code is the same. The surroundings are different.**

An application is never only its own code. To run, it also needs:

| It needs | Example |
|----------|---------|
| A language runtime | Python 3.11, Java 17, Node 20 |
| Libraries | A specific version of a database driver or a crypto library |
| System packages | `openssl`, `libpq`, `ffmpeg` |
| Configuration | Environment variables, config files, file paths |
| An operating system | A Linux distribution and a kernel with certain features |

Asha's laptop happened to have the right version of every item. The other two machines did not.

**Read the diagram from left to right.** The same code is sent to three machines. Only the machine that matches what the code expects works.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    C["Same code<br/>needs Python 3.11<br/>and openssl 3"] --> L["Laptop<br/>Python 3.11<br/>openssl 3<br/>WORKS"]
    C --> T["Test server<br/>Python 3.8<br/>openssl 3<br/>CRASHES"]
    C --> P["Production<br/>Python 3.11<br/>openssl 1.1<br/>WRONG RESULT"]
    classDef code fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class C code
    class L ok
    class T,P bad
```

This is the famous sentence **"but it works on my machine."** It is not an excuse. It is a real symptom: the **environment** is part of the application, and we were not shipping it.

---

## 2. Problem 1: environments drift

Even if all servers start identical, they do not stay identical.

- One engineer upgrades a package on the test server to fix a bug.
- Another installs a tool "just for a minute" on production.
- A security patch is applied to some servers and not to others.

After a year, no two servers are the same. This is called **configuration drift**. Nobody can say exactly what is installed on production, so nobody can reproduce a problem somewhere else.

---

## 3. Problem 2: two applications want different versions of the same thing

You have one server and two applications.

| Application | Needs |
|-------------|-------|
| Billing | Python 3.8 and library `requests` 2.20 |
| Reports | Python 3.11 and library `requests` 2.31 |

On a normal server there is **one** system-wide Python and **one** copy of each system library. Installing what Reports needs can break Billing.

**Read the diagram:** two applications point at one shared slot. Only one version can sit in that slot.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Billing<br/>wants Python 3.8"] --> S["ONE server<br/>ONE system Python<br/>3.8 or 3.11?"]
    B["Reports<br/>wants Python 3.11"] --> S
    classDef app fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef conflict fill:#FADBD8,stroke:#B03A2E,color:#000
    class A,B app
    class S conflict
```

This is called **dependency conflict** (some people say "dependency hell"). Language tools such as Python virtual environments help for **language libraries**, but they do not isolate system packages, system libraries or the operating system. They also differ for every language.

---

## 4. Problem 3: one application can harm its neighbours

Even if two applications get along, they still **share** the server's CPU, memory, disk and network ports.

| What goes wrong | Result |
|-----------------|--------|
| App A has a memory leak | It uses all the RAM. App B is killed by the operating system |
| App A runs a heavy job | App B becomes slow |
| Both want port 8080 | The second one fails to start |
| App A is compromised | The attacker can see App B's files and processes |

Plain processes on a shared server have **no walls** between them.

---

## 5. The first fix: one application per server

The simplest answer is: give every application its own **physical server**. No conflicts, no neighbours.

It works, but it is very wasteful:

- A server is bought for a service that uses 5% of its CPU.
- Buying and installing hardware takes weeks.
- You pay for power, space and cooling for machines that sit idle.

So the industry looked for a way to **cut one physical server into several isolated pieces**.

---

## 6. The second fix: virtual machines

A **virtual machine (VM)** is a complete computer simulated in software. A program called a **hypervisor** (VMware, KVM, Hyper-V, VirtualBox) divides one physical server into several VMs. Each VM has its **own full operating system**.

Now Billing and Reports can each live in their own VM, with their own Python.

**Read the diagram from top to bottom.** Count the operating systems: there are **two guest operating systems**, one inside each VM, on top of the host.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    H["Physical server<br/>hardware"] --> HY["Hypervisor"]
    HY --> G1["VM 1<br/>full guest OS<br/>about 2 GB"]
    HY --> G2["VM 2<br/>full guest OS<br/>about 2 GB"]
    G1 --> A1["Billing<br/>Python 3.8"]
    G2 --> A2["Reports<br/>Python 3.11"]
    classDef hw fill:#E5E7E9,stroke:#566573,color:#000
    classDef hv fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef vm fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef app fill:#D5F5E3,stroke:#1E8449,color:#000
    class H hw
    class HY hv
    class G1,G2 vm
    class A1,A2 app
```

VMs solved real problems. Isolation became strong, and servers were used better. They are still used everywhere today. But they have costs:

| Cost | Why |
|------|-----|
| **Heavy** | Every VM carries a complete operating system, often gigabytes |
| **Slow to start** | Booting an operating system can take a minute or more |
| **Wasteful** | Ten small apps means ten operating systems to patch and keep running |
| **Hard to move** | A VM image is large, so copying it between places is slow |

In the diagram, the guest operating systems do nothing useful for the business. They exist only to create a wall.

---

## 7. The third attempt: automation

Teams also tried to fight drift with automation: shell scripts, then tools such as Ansible, Chef and Puppet. These tools **describe how to configure a server** and apply that description.

This helped a lot. But the weakness remains:

- The script runs on a server that already has history (old packages, leftover files). The result depends on what was there before.
- Running the script today and in six months can install different versions.
- You still configure a **server**, then put the application on it. The application and its environment are still two separate things.

---

## 8. What we actually want

Look back at the three problems. They have one cause: **the application and its environment travel separately**.

A good solution would let us:

| Wish | Fixes |
|------|-------|
| **Package the app with everything it needs** (runtime, libraries, config) into one unit | "Works on my machine" |
| Run that unit on **any** Linux machine and get the **same** behaviour | Drift |
| Run many units on one machine, each with **its own** view of files, processes and network | Dependency conflict |
| Put **limits** on each unit's CPU and memory | Noisy neighbours |
| Make units **small and fast to start**, like an ordinary process | The cost of VMs |

**Read the diagram:** build the package once, then run the same package everywhere.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    B["Build ONCE<br/>app + runtime<br/>+ libraries"] --> PK["One package"]
    PK --> L["Laptop<br/>same behaviour"]
    PK --> T["Test server<br/>same behaviour"]
    PK --> P["Production<br/>same behaviour"]
    classDef build fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef pkg fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class B build
    class PK pkg
    class L,T,P ok
```

Compare this diagram with the one in section 1. There, the **machine** decided what the code got. Here, the **package** carries what the code needs.

That idea, packaging an application together with its environment and running it in an isolated, lightweight way, is called **containerization**. The next page shows how it differs from a virtual machine and how the isolation works.

---

## 9. Summary of the problems

| Problem | What you see | Cause |
|---------|--------------|-------|
| Works on my machine | Same code, different result | The environment is not shipped with the code |
| Configuration drift | Servers that should match, but do not | Manual changes over time |
| Dependency conflict | Two apps cannot share a server | One system-wide set of libraries |
| Noisy neighbours | One app slows or kills another | No limits and no walls |
| VM overhead | Slow, large, expensive | A whole operating system per app |

---

## 10. Common mistakes in thinking

| What people think | What is true |
|-------------------|--------------|
| "It is a code problem, the developer must fix it" | Often the code is fine. The **environment** differs |
| "A virtual environment (`venv`) solves this" | It isolates **language libraries** only, not system packages or the operating system |
| "VMs are obsolete" | They are not. Containers and VMs are often used together |
| "Scripts make servers identical" | They help, but old state on the server still changes the result |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Environment** | Everything an application needs around its code: runtime, libraries, packages, config, OS |
| **Configuration drift** | Servers slowly becoming different from each other |
| **Dependency conflict** | Two applications need different versions of the same thing |
| **Noisy neighbour** | An application that takes resources other applications need |
| **Virtual machine** | A whole computer simulated in software, with its own operating system |
| **Hypervisor** | The program that creates and runs VMs |

---

## 12. Try it yourself

No computer is needed.

1. Think of an application you have used or built. List five things in its **environment** that are not part of its code.
2. Server X has Python 3.8. Your new tool needs Python 3.12. Write down **three** ways to solve this without containers, and one weakness of each.
3. A VM image is 4 GB. You want to start ten copies of it on ten servers. What takes time? What does this suggest about the need for something smaller?
4. In section 1, the same code gave three different results. Which three differences would you check first?

---

## 13. Quick recap

- An application is **code plus environment**. We used to ship only the code.
- That gives **works on my machine**, **drift**, **dependency conflicts** and **noisy neighbours**.
- **One server per app** works but wastes hardware.
- **Virtual machines** isolate well, but each carries a full operating system, so they are heavy and slow to start.
- **Automation scripts** reduce manual work, but do not make the application and its environment one unit.
- We want to **package an app with everything it needs, and run it isolated, light and fast**. That idea is **containerization**.

**Next page:** [02 From virtual machines to containers](02-virtual-machines-to-containers.md)
