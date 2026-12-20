# `run`, `create` and `start`

> **Before this page:** you have finished page [07](07-docker-run-and-lifecycle.md). You can run, list, stop and remove containers.
>
> **By the end of this page** you can explain that `docker run` is **`create` plus `start`**, use `-it`, `--rm` and `--name`, stop containers politely or by force, and set CPU and memory limits.

---

## 1. What is `docker run` really doing?

Page 07 showed a state diagram with **Created**, **Running** and **Exited**. But `docker run` seemed to jump straight to Running. Where did Created go?

It happened too fast to see. `docker run` is a **shortcut** for two commands.

---

## 2. The big idea: `run` = `create` + `start`

| Command | What it does | State afterwards |
|---------|--------------|------------------|
| `docker create IMAGE` | Makes the container (its writable layer, its settings). Does **not** start it | **Created** |
| `docker start NAME` | Starts the main process of an existing container | **Running** |
| `docker run IMAGE` | `create` and then `start` (and it pulls the image first if needed) | **Running** |

**Read the diagram:** the top row is the long way. The bottom arrow is the shortcut.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    I["Image"] -- "docker create" --> C["Created<br/>container exists<br/>not running"]
    C -- "docker start" --> R["Running"]
    I -. "docker run does both" .-> R
    classDef img fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef st fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef run fill:#D5F5E3,stroke:#1E8449,color:#000
    class I img
    class C st
    class R run
```

---

## 3. See it step by step

**Command:**
```bash
docker create --name step alpine echo "created, then started"
```
**Sample Output:**
```text
b89ada2a0083581aa8447a41752d0e28aa385a9301fb53b3d3d7176748b43ab6
```

`create` prints the new container's ID. Nothing ran. Look at its state:

**Command:**
```bash
docker ps -a --filter name=step --format 'table {{.Names}}\t{{.Status}}'
```
**Sample Output:**
```text
NAMES     STATUS
step      Created
```

Now start it.

**Command:**
```bash
docker start step
```
**Sample Output:**
```text
step
```

`start` printed only the name. The `echo` output is not on your screen, because `start` runs the container **in the background** by default. The output went to the container's log (see page 09). To see it, start with `-a` (attach).

**Command:**
```bash
docker start -a step
```
**Sample Output:**
```text
created, then started
```

You can start the same container as many times as you like. Each start runs the same command again, **in the same container**.

| Option | Meaning |
|--------|---------|
| `-a` | Attach: connect your terminal to the container's output |
| `-i` | Interactive: also connect your keyboard (stdin) |

Clean up:

```bash
docker rm step
```

### 3.1 `run` vs `create` and `start`: which one do I use?

| Situation | Use |
|-----------|-----|
| Normal day-to-day work | `docker run` |
| Configure a container now, start it later or from a script | `docker create`, then `docker start` |
| Restart a container that already exists, with its files and settings | `docker start` or `docker restart` |
| A fresh clean container every time | `docker run --rm` |

Important: **`docker run` always makes a new container.** Running it ten times makes ten containers. `docker start` re-uses an existing one.

---

## 4. The options you will use daily

### 4.1 `--name`

Gives a container a fixed name. Without it Docker picks a random one. Names must be **unique** across all containers on the host, including stopped ones.

```bash
docker run -d --name web nginx
```

### 4.2 `-d`: detached

Runs in the background. You get your prompt back. This is for servers and other long-running programs.

### 4.3 `-i` and `-t`: an interactive terminal

| Flag | Meaning |
|------|---------|
| `-i` (interactive) | Keep the container's stdin open, so it can read what you type |
| `-t` (tty) | Allocate a terminal, so you get a prompt and colours |
| `-it` | Both. Used to get a shell **inside** a container |

**Command:**
```bash
docker run -it alpine sh
```

This opens a shell prompt **inside** a new Alpine container. Type commands, and type `exit` to leave. A session looks like this (what you type is after the prompt):

```text
/ # hostname
476e8b851e33
/ # id -u
0
/ # cat /etc/os-release | head -2
NAME="Alpine Linux"
ID=alpine
/ # exit
```

Notes:

- The hostname is the **short container ID**. It will differ for you.
- You are `root` inside (user ID 0), but inside a namespace.
- When you type `exit`, the **shell** (the main process) ends, so the **container stops**.

> `-t` needs a real terminal. In scripts and CI jobs, where no terminal exists, use `-i` without `-t` (or neither).

### 4.4 `--rm`: delete when finished

A container normally stays after it exits. `--rm` deletes it **automatically** when it stops, so nothing piles up.

**Command:**
```bash
docker run --rm --name once alpine echo bye
docker ps -a --filter name=once
```
**Sample Output:**
```text
bye
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
```

The container is gone. Use `--rm` for one-off commands, tests and scripts.

### 4.5 Overriding the command

Everything after the image replaces the image's default command.

**Command:**
```bash
docker run --rm alpine cat /etc/os-release | head -3
```
**Sample Output:**
```text
NAME="Alpine Linux"
ID=alpine
VERSION_ID=3.25.1
```

(The exact version differs.) The **same Alpine image** produces different output depending on the command you give it.

---

## 5. Stopping: `stop`, `kill` and what really happens

Stopping is not instant magic. It follows the Linux **signals** you may know from `kill`.

| Command | What Docker sends | Result |
|---------|-------------------|--------|
| `docker stop NAME` | **SIGTERM** ("please exit"). If the process is still alive after **10 seconds**, **SIGKILL** | Graceful shutdown, if the app handles SIGTERM |
| `docker kill NAME` | **SIGKILL** at once | Immediate, with no cleanup |
| `docker stop -t 30 NAME` | SIGTERM, then SIGKILL after 30 seconds | Longer grace period for slow apps |
| `docker restart NAME` | `stop`, then `start` | Fresh start of the same container |

**Read the diagram:** the grace period is the difference between a clean exit and a forced one.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    S["docker stop"] --> T["Send SIGTERM"]
    T --> Q{"Exited<br/>within<br/>10 seconds?"}
    Q -- "yes" --> OK["Clean exit<br/>code 0 or the<br/>app's own code"]
    Q -- "no" --> K["Send SIGKILL"]
    K --> F["Forced exit<br/>code 137"]
    classDef step fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef choice fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class S,T,K step
    class Q choice
    class OK ok
    class F bad
```

### 5.1 A slow stop: a real example

Nginx handles SIGTERM, so it stops at once:

**Command:**
```bash
docker run -d --name web nginx
time docker stop web
docker inspect -f 'exit={{.State.ExitCode}}' web
```
**Sample Output:**
```text
2fa2afcb6fe7d560280a281014a3af0b9feda17ff336f402f37c3de9cd81b403
web

real	0m0.330s
exit=0
```

Now a program that **ignores SIGTERM**. In a container, the main process is **PID 1**. Linux gives PID 1 no default signal handlers, so a plain `sleep` does nothing when it receives SIGTERM:

**Command:**
```bash
docker run -d --name sleeper alpine sleep 300
time docker stop sleeper
docker inspect -f 'exit={{.State.ExitCode}}' sleeper
```
**Sample Output:**
```text
859451d2a6a698f1524116549617d48a5f316d029300c46824d1b6fa3bbc799c
sleeper

real	0m10.352s
exit=137
```

It took **ten seconds**, and the exit code is **137**. That is 128 plus 9, where 9 is SIGKILL. Remember **137**: it means "killed by SIGKILL". It often means a timeout during `docker stop`, or the memory limit (section 7).

**Lesson for DevOps work:** an application should handle SIGTERM and shut down cleanly (close connections, finish requests). Otherwise every deployment waits ten seconds and then kills your app. Page 26 on `ENTRYPOINT` returns to this.

Clean up:

```bash
docker rm web sleeper
```

### 5.2 Pause and unpause

`docker pause` freezes every process in a container, without ending them. It is rarely used, but shows a state from the diagram on page 07.

**Command:**
```bash
docker run -d --name freeze alpine sleep 300
docker pause freeze
docker ps --filter name=freeze --format '{{.Names}} {{.Status}}'
docker unpause freeze
docker ps --filter name=freeze --format '{{.Names}} {{.Status}}'
docker rm -f freeze
```
**Sample Output:**
```text
b8b2919fc9037d407fc8c4c20ba3046acf13ac7cbb96ee9fd36eeba637ba3044
freeze
freeze Up Less than a second (Paused)
freeze
freeze Up Less than a second
freeze
```

---

## 6. Restart policies: surviving failure and reboot

By default a stopped container stays stopped. For servers you often want Docker to **restart it automatically**.

| Policy | Behaviour |
|--------|-----------|
| `--restart no` | Never restart (the default) |
| `--restart on-failure[:N]` | Restart only if it exits with an error, at most N times |
| `--restart always` | Always restart, including after the daemon starts |
| `--restart unless-stopped` | Like `always`, but not if **you** stopped it |

**Command** (a container that fails after two seconds, every time):
```bash
docker run -d --name flaky --restart unless-stopped alpine sh -c 'sleep 2; exit 1'
sleep 6
docker inspect -f 'restarts={{.RestartCount}} policy={{.HostConfig.RestartPolicy.Name}}' flaky
docker rm -f flaky
```
**Sample Output:**
```text
d009ea4b2aebc0d918f4406a5314fbfd270eccdcfb4a9f20d3b9a670febd9e0b
restarts=2 policy=unless-stopped
flaky
```

(Your restart count depends on timing. Docker waits a little longer between each restart.)

For a service, `unless-stopped` is a good default. A restart policy handles **crashes**, but it does not fix a **crash loop**. If a container keeps restarting, look at `docker logs` (page 09).

---

## 7. Resource limits: cgroups in action

Page 02 said cgroups limit what a container may **use**. Here you set them with flags.

| Flag | Limits |
|------|--------|
| `--memory 64m` (`-m`) | The most RAM the container may use |
| `--cpus 0.5` | At most half of one CPU core |
| `--pids-limit 100` | The most processes in the container |

**Command** (the container reads its own limits from the cgroup files):
```bash
docker run --rm --memory 64m --cpus 0.5 alpine sh -c 'cat /sys/fs/cgroup/memory.max; cat /sys/fs/cgroup/cpu.max'
```
**Sample Output:**
```text
67108864
50000 100000
```

- `67108864` is 64 megabytes in bytes (64 × 1024 × 1024).
- `50000 100000` means "50 000 microseconds of CPU in every 100 000 microsecond period", that is **half a CPU**.

Without limits, `memory.max` says `max`, which means "no limit".

### 7.1 What happens when the memory limit is exceeded

**Command** (a program that eats memory, with a 20 MB limit):
```bash
docker run --name hungry --memory 20m alpine sh -c 'tail /dev/zero'
echo "exit code: $?"
docker inspect -f 'oom={{.State.OOMKilled}} exit={{.State.ExitCode}}' hungry
docker rm hungry
```
**Sample Output:**
```text
exit code: 137
oom=true exit=137
hungry
```

The kernel killed the process because it went over its limit (an **OOM kill**, "out of memory"). Docker records it as `OOMKilled=true` and the exit code is **137** again. **Other containers on the host were not touched**: this is the noisy-neighbour protection from page 01.

---

## 8. Exit codes you will see

| Code | Meaning | Typical cause |
|------|---------|---------------|
| **0** | Success | The command finished normally |
| **1** and other small numbers | The program's own failure | The app crashed or reported an error |
| **125** | Docker itself failed | Bad flag, image not found, name conflict |
| **126** | The command was found but cannot run | No execute permission |
| **127** | The command was not found | Typo in the command, or the program is not in the image |
| **137** | Killed by SIGKILL (128 + 9) | `docker kill`, a stop timeout, or an out-of-memory kill |
| **143** | Ended by SIGTERM (128 + 15) | The app did not handle a clean stop itself |

Real examples:

**Command:**
```bash
docker run --rm alpine nosuchcmd
echo "exit code: $?"
```
**Sample Output:**
```text
docker: Error response from daemon: failed to create task for container: failed to create shim task: OCI runtime create failed: runc create failed: unable to start container process: error during container init: exec: "nosuchcmd": executable file not found in $PATH: unknown

Run 'docker run --help' for more information
exit code: 127
```

**Command:**
```bash
docker run --rm alpine sh -c 'exit 3'
echo "exit code: $?"
```
**Sample Output:**
```text
exit code: 3
```

`docker run` returns the **container's exit code** as its own. This is how a CI pipeline notices that a containerised test failed.

---

## 9. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Expecting `docker start` to show output | It runs in the background | Use `docker start -a NAME` or `docker logs NAME` |
| Thinking `docker run` re-uses a container | It creates a **new** one every time | Use `docker start NAME` to re-use |
| Many leftover `Exited` containers | Clutter and wasted disk | `docker run --rm`, or `docker container prune` (page 14) |
| `docker run -it` in a CI job | `the input device is not a TTY` | Drop `-t` |
| A container with `-d` and `sh` as its command | It exits at once, because the shell has no input | Use `-it`, or a command that keeps running |
| Ignoring exit code 137 | You miss out-of-memory problems | Check `docker inspect -f '{{.State.OOMKilled}}'` |
| `--restart always` hiding a crash loop | The container keeps restarting forever | Read `docker logs` |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **create** | Make the container, but do not start it |
| **start** | Run the main process of an existing container |
| **run** | `create` + `start` in one command (always a new container) |
| **TTY (`-t`)** | A terminal attached to the container |
| **SIGTERM / SIGKILL** | The polite and the forced "please stop" signals |
| **Exit code** | A number the process returns. `0` means success |
| **OOM kill** | The kernel kills a process that exceeds its memory limit |
| **Restart policy** | Rule for when Docker restarts a stopped container |

---

## 11. Try it yourself

1. Run `docker create --name t1 alpine echo hi`, then `docker ps -a`. What is the status? Run `docker start -a t1`. What do you see? Run `docker start t1` again. What changed?
2. Run `docker run -it alpine sh`. Run `hostname`, `ps` and `ls /`. Then `exit`. Is the container still running? Check with `docker ps -a`.
3. Run `docker run --rm alpine echo hello` three times. How many containers exist afterwards?
4. Start `docker run -d --name s1 alpine sleep 300`, then time `docker stop s1`. Do the same with `docker kill s1` on a new container. What is the difference in time and in exit code?
5. Run `docker run --rm --memory 32m alpine cat /sys/fs/cgroup/memory.max`. Check that the number equals 32 × 1024 × 1024.
6. Predict the exit code of `docker run alpine sh -c 'exit 42'`, then check it with `echo $?`.
7. **Clean up:** remove every container you created.

---

## 12. Quick recap

- `docker run` = `docker create` + `docker start`. It **always creates a new container**.
- `-d` runs in the background. `-it` gives an interactive shell. `--rm` deletes the container when it exits. `--name` gives it a name.
- `docker stop` sends **SIGTERM**, waits 10 seconds, then sends **SIGKILL**. `docker kill` sends SIGKILL at once.
- Exit code **137** means SIGKILL, often a stop timeout or an **out-of-memory** kill.
- `--restart unless-stopped` keeps services alive. `--memory` and `--cpus` set cgroup limits.
- `docker run` returns the container's exit code. Pipelines depend on that.

**Next page:** [09 Look inside a container](09-look-inside-a-container.md)
