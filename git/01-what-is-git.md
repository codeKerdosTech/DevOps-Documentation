# What is Git?

> **Before this page:** you can open a terminal and use `cd` and `ls`. No Git knowledge is needed.
>
> **By the end of this page** you can explain what Git does, why teams use it, and how it differs from GitHub.

---

## 1. Start with a problem: the folder full of copies

You are changing a config file. You are not sure the change will work, so you keep a copy first. Then another one.

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
port=8080
```

**Command:**
```bash
cp app.conf app.conf.bak
cp app.conf app.conf.final
cp app.conf app.conf.final-v2
ls
```
**Sample Output:**
```text
app.conf
app.conf.bak
app.conf.final
app.conf.final-v2
```

A week later, try answering these questions:

- Which copy is the one that worked?
- What exactly changed between two copies?
- Who made the change, and **why**?
- What happens when a teammate has their own set of copies?

The file names cannot answer any of them. Git can answer all of them.

---

## 2. The big idea: save points

Think of a video game with **save points**. You play, and at a good moment you save. If something goes wrong later, you go back to a save.

Git does this for a folder. Each save point is called a **commit**. A commit records:

| A commit stores | Question it answers |
|-----------------|---------------------|
| A snapshot of your tracked files | What did the project look like? |
| Author name and email | Who saved it? |
| Date and time | When? |
| A message you write | Why? |
| A link to the commit before it | What came first? |

Because each commit points to the one before it, the commits form a chain. That chain is your **history**.

**Follow the arrows:** time moves from left to right. In this picture each arrow means "was followed by".

```mermaid
flowchart LR
    A["Commit 1<br/>Add app config"] --> B["Commit 2<br/>Add deploy script"]
    B --> C["Commit 3<br/>Change port"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef ok fill:#2ECC71,stroke:#1E8449,stroke-width:2px,color:#fff
    class A start
    class B proc
    class C ok
```

---

## 3. What is version control?

**Version control** is any system that records changes to files over time. **Git** is the most widely used version control tool. It was created in 2005 by Linus Torvalds, who also created Linux.

Git is **distributed**. Every person who copies a project gets the **whole history**, not only the latest files. That means:

- Most commands work **offline**, such as saving, viewing history and creating branches.
- Most commands are fast, because they read from your own disk.
- Every full copy can help restore the project if one machine is lost.

---

## 4. Git is not GitHub

These two names are often mixed up.

| | **Git** | **GitHub** |
|--|---------|------------|
| What it is | A program on your computer | A website that hosts Git repositories |
| Needs internet | No, except to share work | Yes |
| What it does | Records history, creates branches, merges | Stores a shared copy, pull requests, reviews, automation |
| Can you use it alone | Yes | No, it is built around Git |

A short way to remember it: **Git is the tool. GitHub is a place to share what the tool made.**

**Follow the arrows:** each person works with Git on their own machine. GitHub is the meeting point.

```mermaid
flowchart LR
    A["Your laptop<br/>Git and full history"] <--> H["GitHub<br/>shared copy"]
    H <--> B["Teammate laptop<br/>Git and full history"]
    H --> C["CI pipeline<br/>builds and tests"]
    classDef start fill:#6C5CE7,stroke:#4834D4,stroke-width:2px,color:#fff
    classDef proc fill:#00B8D9,stroke:#0087A8,stroke-width:2px,color:#fff
    classDef out fill:#FD79A8,stroke:#E84393,stroke-width:2px,color:#fff
    class A,B start
    class H proc
    class C out
```

---

## 5. A word you will see everywhere: repository

A **repository** (or **repo**) is a project folder that Git is watching, together with its history. The history lives in a hidden folder called `.git`.

An ordinary folder is not a repository. Git tells you so if you ask.

**Command** (run inside an ordinary folder):
```bash
git status
```
**Sample Output:**
```text
fatal: not a git repository (or any of the parent directories): .git
```

The exact wording after `not a git repository` can differ between machines. This is one of the most common Git errors. It usually means you are in the **wrong folder**.

---

## 6. Why DevOps engineers need Git

| Where | How Git is used |
|-------|-----------------|
| Application code | Every change is recorded and reviewed |
| Infrastructure as code | Terraform and Ansible files live in repositories |
| Kubernetes | Manifests are stored in Git, and **GitOps** tools apply them from there |
| CI/CD | A push or a tag starts a pipeline |
| Incidents | History shows what changed just before something broke |

---

## 7. Common mistakes at a glance

| What you thought | What is true |
|------------------|--------------|
| Git and GitHub are the same | Git is a program, GitHub is a hosting website |
| A commit uploads my work | A commit saves **on your computer only**. Sharing is a separate step called **push** |
| Git saves every keystroke | Git saves only when **you** commit |
| Git is only for programmers | It works for any text files, such as configs, scripts and notes |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Version control** | Recording changes to files over time |
| **Repository** | A project folder plus its history |
| **Commit** | One save point |
| **History** | The chain of commits |
| **Distributed** | Each full copy has the whole history |

---

## 9. Try it yourself

1. Write down three questions that file copies such as `final-v2` cannot answer.
2. In your own words, explain the difference between Git and GitHub in one sentence each.
3. Create an empty folder, move into it, run `git status`, and read the error.

---

## 10. Quick recap

- Git records **save points** called commits.
- Each commit says **what, who, when and why**.
- Git runs on your computer. **GitHub** hosts a shared copy.
- A **repository** is a folder plus its history in `.git`.

**Next page:** [02 Install and configure Git](02-install-and-configure.md)
