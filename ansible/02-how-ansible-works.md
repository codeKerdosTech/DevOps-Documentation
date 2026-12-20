# How Ansible Works

> **Before this page:** page [01](01-why-ansible.md). You know what "desired state" means.
>
> **By the end of this page** you can name the parts of Ansible and describe what happens between pressing Enter and seeing the result.

Imagine a head chef with a kitchen in another building. The chef does not move there. They send a note, someone cooks, a short report comes back, and the note is thrown away. Ansible works in a very similar way.

---

## 1. Two kinds of machines

| Name | What it is | What it needs |
|------|------------|---------------|
| **Control node** | The one machine where you type Ansible commands | Ansible and Python. It can be Linux or macOS. On Windows, use WSL |
| **Managed node** | A server that Ansible changes | SSH access and Python. **No Ansible** |

**Read the diagram from left to right.** One control node manages many servers.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 40, "padding": 6}}}%%
flowchart LR
    C["Control node<br/>Ansible installed"] -- "SSH" --> A["web1"]
    C -- "SSH" --> B["web2"]
    C -- "SSH" --> D["db1"]
    classDef c fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef n fill:#D6EAF8,stroke:#2874A6,color:#000
    class C c
    class A,B,D n
```

Because nothing extra is installed or kept running on the servers, Ansible is called **agentless**. A new server is ready as soon as you can log in to it with SSH and it has Python.

---

## 2. What happens when you run a task

**Read the diagram from top to bottom.** These steps happen on every server, for every task.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 20, "padding": 6}}}%%
flowchart TD
    S1["1. Connect with SSH"] --> S2["2. Copy a small program<br/>to the server"]
    S2 --> S3["3. Run it there<br/>it checks, then changes"]
    S3 --> S4["4. It reports back"]
    S4 --> S5["5. The program is deleted"]
    classDef s fill:#D6EAF8,stroke:#2874A6,color:#000
    class S1,S2,S3,S4,S5 s
```

The small program is called a **module**. There is a module for installing packages, one for copying files, one for users, and thousands more. **You rarely write them. You choose one and tell it what you want.**

The report comes back in a text format called JSON. In the lab you will see reports like this:

```text
web1 | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
```

`"changed": false` means "I looked, and I did not have to change anything".

---

## 3. The words you will use every day

| Word | Meaning | Like in a kitchen |
|------|---------|-------------------|
| **Inventory** | The list of your servers, in groups | Which kitchens exist |
| **Module** | A tool that does one kind of job | An oven, a knife |
| **Task** | One use of a module | "Bake at 200 degrees" |
| **Play** | Tasks for a chosen group of servers | The dinner menu for one kitchen |
| **Playbook** | A file with one or more plays | The recipe book |
| **Ad-hoc command** | One task typed directly, without a file | A quick shout to the kitchen |

**Read the diagram from left to right.** A playbook holds plays, and a play holds tasks.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 30, "padding": 6}}}%%
flowchart LR
    PB["Playbook<br/>a file"] --> PL["Play<br/>for group web"]
    PL --> T1["Task<br/>install nginx"]
    PL --> T2["Task<br/>start nginx"]
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef b fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef c fill:#D5F5E3,stroke:#1E8449,color:#000
    class PB a
    class PL b
    class T1,T2 c
```

You will use ad-hoc commands on page 04 and write playbooks from page 07.

---

## 4. Push, not pull

Ansible **pushes**: nothing happens until you (or a scheduler or pipeline) run it. Some other tools install an agent on every server that **pulls** its instructions at regular times.

| | Push, as Ansible does | Pull, with agents |
|--|-----------------------|-------------------|
| Set up on each server | SSH and Python | An agent to install and update |
| When changes happen | When you run it | On the agent's timer |

---

## 5. Common mistakes in thinking

| What people think | What is true |
|-------------------|--------------|
| "I must install Ansible on every server" | Only on the control node |
| "Ansible watches my servers all the time" | It acts only when you run it |
| "Ansible is a programming language" | You mostly **describe** results in a simple format called YAML |

---

## 6. Try it yourself

1. What two things does a managed node need?
2. You have 3 web servers and 1 database server. How many machines need Ansible installed?
3. Put in order, biggest first: task, playbook, play.

<details>
<summary>Answers</summary>

1. SSH access and Python.
2. **One**: the control node.
3. A **playbook** holds **plays**, and a play holds **tasks**.

</details>

---

## 7. Quick recap

- A **control node** manages **managed nodes** over SSH. It is **agentless**.
- For each task Ansible copies a **module** to the server, runs it, reads the report and deletes it.
- **Inventory**, **module**, **task**, **play** and **playbook** are the everyday words.

**Next page:** [03 Build your practice lab](03-build-the-lab.md)
