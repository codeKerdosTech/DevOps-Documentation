# Why Ansible?

**It is 2 a.m.** Your phone buzzes. A serious security hole has been found in `sudo`, and your company runs **100 servers**. All of them must be updated before morning.

You start the old way:

```bash
ssh admin@server1
sudo apt-get update
sudo apt-get install --only-upgrade sudo
exit
ssh admin@server2
...
```

At three minutes a server, that is **five hours** of typing. At server 47 you are tired. Did you finish server 46? Was it server 52 that asked a strange question? By sunrise you are not sure, and "not sure" is the worst answer in security.

### Now look at this

```bash
ansible all -m apt -a "name=sudo state=latest update_cache=true" --become
```

**One line. All 100 servers.** Ansible connects to many servers at the same time, does the job on each, and tells you exactly which ones **changed**, which were **already correct** and which **failed**.

By page 04 you will be able to read every word of that line.

> **Before this page:** nothing about Ansible. You should know a few Linux commands such as `ssh`, `sudo` and `apt-get`.
>
> **By the end of this page** you can explain what problem Ansible solves, what "desired state" means and when to use Ansible.

---

## 1. Three problems with doing it by hand

| Problem | What happens |
|---------|--------------|
| **Slow** | Work grows with every new server |
| **Mistakes** | People skip a step or mistype one, and nobody notices |
| **No record** | Nobody can say what was done on which server |

The third one hurts most. Six months later, two "identical" web servers behave differently, and nobody knows why. This is called **configuration drift**.

---

## 2. "Can't I just write a shell script?"

You can, and it is a good first step. Then the questions start:

| Question | With your own script |
|----------|----------------------|
| What if it runs **twice**? | It may add the same line to a file twice |
| What if one server is **down**? | You write that handling yourself |
| What **changed**? | You print messages and hope |
| Servers that run **different** Linux versions? | More `if` statements every month |

Ansible helps with all four.

---

## 3. The big idea: describe the result, not the steps

A script says **what to do**: "add this user". Ansible lets you say **what must be true**: "this user exists".

```yaml
- name: The deploy user exists
  ansible.builtin.user:
    name: deploy
    state: present
```

Do not worry about the spelling yet. Read it as a sentence. Ansible checks the server first. If the user is missing, it creates it. If the user is already there, it **does nothing**.

**Read the diagram from left to right.** Ansible looks before it acts.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    W["What you want<br/>user exists"] --> Q{"Already<br/>true?"}
    Q -- "yes" --> OK["ok<br/>nothing to do"]
    Q -- "no" --> CH["changed<br/>Ansible fixes it"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef c fill:#FDEBD0,stroke:#B9770E,color:#000
    class W,Q a
    class OK b
    class CH c
```

This is called **idempotency**: running it once or ten times gives the same result. You can safely run your work again whenever you are unsure.

---

## 4. What people use Ansible for

| Job | Example |
|-----|---------|
| **Configure servers** | Install nginx, create users, write config files |
| **Deploy applications** | Copy the new version and restart it, one server at a time |
| **Patch** | Update a package everywhere |
| **Check** | Report which servers differ from what you expect |

### Ansible, Docker and Terraform

| Tool | Its usual job |
|------|---------------|
| **Terraform** | **Creates** the servers and networks |
| **Ansible** | **Configures** the servers and deploys onto them |
| **Docker** | **Packages** one application with what it needs |

They work together. In this series Docker only provides your practice servers.

---

## 5. A short history

Michael DeHaan released Ansible in 2012, and Red Hat bought the company behind it in 2015. The name comes from science fiction: in Ursula K. Le Guin's novels, an *ansible* is a device that sends messages instantly across space.

---

## 6. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Automation** | Letting a program do repeated work |
| **Desired state** | A description of how a server should be |
| **Idempotency** | Running it again changes nothing if all is already correct |
| **Configuration drift** | Servers slowly becoming different |

---

## 7. Try it yourself

No computer needed.

1. Name three jobs you have done by hand on a Linux machine that you would not want to do 100 times.
2. A script runs `echo "PermitRootLogin no" >> /etc/ssh/sshd_config`. What happens if it runs three times?
3. Which sentence describes a desired state: "start nginx" or "nginx is running"?

<details>
<summary>Answers</summary>

1. Many answers are right. For example: creating users, installing packages, changing a config file.
2. The file gets the same line **three times**. The script is not idempotent.
3. "nginx is running". It describes what must be true, so it can be checked first.

</details>

---

## 8. Quick recap

- Doing server work by hand is slow, error-prone and leaves no record.
- With Ansible you describe the **result** you want, and it changes only what differs.
- One command can work on one server or a hundred.
- Terraform creates servers, Ansible configures them, Docker packages applications.

**Next page:** [02 How Ansible works](02-how-ansible-works.md)
