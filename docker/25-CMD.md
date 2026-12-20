# `CMD`

> **Before this page:** you have read page [24](24-USER.md). You have used `CMD` in many examples. Now the details.
>
> **By the end of this page** you can set the default command of an image, explain the **exec form** and the **shell form**, predict which process becomes PID 1, override `CMD` at run time, and make a container stop cleanly.

---

## 1. What `CMD` does

`CMD` sets the **default command** that runs when a container starts from the image. It is **not** run during the build (that is `RUN`).

```dockerfile
CMD ["executable", "arg1", "arg2"]     # exec form (preferred)
CMD command arg1 arg2                  # shell form
CMD ["arg1", "arg2"]                   # default arguments for ENTRYPOINT (page 26)
```

It is a **default**: whoever runs the container can replace it with their own command.

---

## 2. The two forms

**Input file** (`Dockerfile.1`):
```dockerfile
FROM alpine:3.20
CMD ["echo", "hello from exec form"]
```

**Input file** (`Dockerfile.2`):
```dockerfile
FROM alpine:3.20
CMD echo "hello from shell form" && echo "second command"
```

**Command:**
```bash
docker build -q -f Dockerfile.1 -t docs-cmd1 . > /dev/null
docker build -q -f Dockerfile.2 -t docs-cmd2 . > /dev/null
docker run --rm docs-cmd1
docker run --rm docs-cmd2
```
**Sample Output:**
```text
hello from exec form
hello from shell form
second command
```

Both work. The difference is **how Docker stores and starts them**:

**Command:**
```bash
docker image inspect docs-cmd1 -f 'cmd1={{json .Config.Cmd}}'
docker image inspect docs-cmd2 -f 'cmd2={{json .Config.Cmd}}'
```
**Sample Output:**
```text
cmd1=["echo","hello from exec form"]
cmd2=["/bin/sh","-c","echo \"hello from shell form\" && echo \"second command\""]
```

| | Exec form | Shell form |
|--|-----------|------------|
| Written | `CMD ["echo", "hi"]` | `CMD echo hi` |
| Stored as | Exactly the list you wrote | `["/bin/sh", "-c", "echo hi"]` |
| A shell is started | **No** | **Yes** (`/bin/sh -c`) |
| `$VARIABLES`, `&&`, `\|`, `>` | **Do not work** | Work |
| Needs a shell in the image | No | **Yes** |
| Your program is PID 1 | **Yes** | Sometimes (section 5) |

The exec form must be **valid JSON**: **double** quotes, commas, square brackets. A single-quoted list is **not** JSON, and Docker quietly treats it as shell form:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
CMD ['echo', 'single quotes']
```

**Command:**
```bash
docker build -q -t docs-cmd9 . > /dev/null
docker run --rm docs-cmd9
docker image inspect docs-cmd9 -f '{{json .Config.Cmd}}'
```
**Sample Output:**
```text
/bin/sh: [echo,: not found
["/bin/sh","-c","['echo', 'single quotes']"]
```

The whole line became one shell command, and the shell tried to run a program called `[echo,`. **Always use double quotes in the exec form.**

---

## 3. Variables: a classic trap

In the exec form there is **no shell**, so `$NAME` is not expanded.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENV WHO=world
CMD ["echo", "hello $WHO"]
```

**Command:**
```bash
docker build -q -t docs-cmd7 . > /dev/null
docker run --rm docs-cmd7
```
**Sample Output:**
```text
hello $WHO
```

Solutions:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENV WHO=world
CMD ["sh", "-c", "echo hello $WHO"]
```

**Sample Output:**
```text
hello world
```

Or write the shell form. In both cases, a **shell** now expands the variable.

---

## 4. Overriding `CMD` at run time

Anything you write **after the image name** in `docker run` **replaces `CMD`**:

**Command:**
```bash
docker run --rm docs-cmd1
docker run --rm docs-cmd1 echo "I replaced the CMD"
docker run --rm docs-cmd1 cat /etc/alpine-release
```
**Sample Output:**
```text
hello from exec form
I replaced the CMD
3.20.10
```

The default ran only when we gave no command. This is why `docker run alpine ls /` and `docker run ubuntu bash` work: the **image name selects the files**, and the trailing words select the **program**.

**Only the last `CMD` counts.** If a Dockerfile has two, the earlier one is ignored:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
CMD ["echo", "first"]
CMD ["echo", "second"]
```

**Sample Output:**
```text
second
```

**An image with no `CMD` of its own inherits it** from the base image. Alpine's `CMD` is `["/bin/sh"]`, so `docker run alpine` starts a shell, which has no input and exits at once with code 0.

---

## 5. The PID 1 question: which process receives the stop signal?

Page 08 explained that `docker stop` sends **SIGTERM** to the container's **PID 1**. The form of `CMD` decides **which process that is**. We will use a small script that handles SIGTERM and prints a message.

**Input file** (`app.sh`):
```sh
#!/bin/sh
trap 'echo "app: got SIGTERM, cleaning up"; exit 0' TERM
echo "app: started as PID $$"
while true; do sleep 1; done
```

Three Dockerfiles run it in three ways:

| File | The `CMD` line |
|------|----------------|
| `Dockerfile.4` | `CMD ["/app.sh"]` (exec form) |
| `Dockerfile.5` | `CMD /app.sh` (shell form) |
| `Dockerfile.6` | `CMD /app.sh \| cat` (shell form with a pipe) |

Each one starts with `FROM alpine:3.20` and `COPY app.sh /app.sh`. For each image, we list the processes, stop the container, and read the log.

**Command** (for each of the three images):
```bash
docker run -d --name c docs-cmd4          # then docs-cmd5, then docs-cmd6
docker exec c ps -o pid,args
time docker stop c
docker logs c
docker inspect -f 'exit={{.State.ExitCode}}' c
docker rm c
```

**Sample Output** (summarised from the three runs):

**`docs-cmd4`** (exec form):
```text
PID   COMMAND
    1 {app.sh} /bin/sh /app.sh
stop took: 0.6 s    exit=0
app: started as PID 1
app: got SIGTERM, cleaning up
```

**`docs-cmd5`** (shell form, one command):
```text
PID   COMMAND
    1 {app.sh} /bin/sh /app.sh
stop took: 0.6 s    exit=0
app: started as PID 1
app: got SIGTERM, cleaning up
```

**`docs-cmd6`** (shell form with a pipe):
```text
PID   COMMAND
    1 /bin/sh -c /app.sh | cat
    7 {app.sh} /bin/sh /app.sh
    8 cat
stop took: 10.2 s   exit=137
app: started as PID 7
```

Reading the results:

- In the first two, our script **is PID 1**. It received SIGTERM, printed its cleanup message, and the container stopped in about half a second with exit code 0. (Alpine's shell is smart: for a simple one-command `sh -c`, it **replaces itself** with the command, so even the shell form ended up with the app as PID 1.)
- In the third, **`/bin/sh` is PID 1**, and our script is a child (PID 7). `docker stop` sent SIGTERM to the **shell**, which does not pass it on. Our script never heard it. After 10 seconds, Docker sent SIGKILL: exit code **137**, and **no cleanup message**.

**Read the diagram:** the stop signal always goes to PID 1. If PID 1 is a shell that does not forward it, the app never hears it.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    S["docker stop<br/>sends SIGTERM to PID 1"] --> Q{"Is PID 1 your<br/>application?"}
    Q -- "yes<br/>exec form" --> A["App handles SIGTERM<br/>clean exit in seconds"]
    Q -- "no<br/>a shell is PID 1" --> B["Shell ignores it<br/>app never hears it"]
    B --> K["After 10 seconds<br/>SIGKILL, exit 137<br/>no cleanup"]
    classDef s fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef q fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class S s
    class Q q
    class A ok
    class B,K bad
```

> **Rule:** use the **exec form** for `CMD` (and `ENTRYPOINT`). Then your application is PID 1, receives signals, and shuts down gracefully. Use the shell form (or `sh -c`) only when you **need** shell features, and then start the real program with `exec`:
>
> ```dockerfile
> CMD ["sh", "-c", "echo starting; exec python app.py"]
> ```
>
> `exec` makes the shell **replace itself** with the program, so the program becomes PID 1.

Also remember page 08: even in the exec form, a program that **does not handle SIGTERM** (like `sleep`) is not stopped by it when it is PID 1, because Linux gives PID 1 no default signal behaviour. For such cases, `docker run --init` adds a tiny init process that forwards signals and reaps zombies.

---

## 6. `CMD` provides arguments to `ENTRYPOINT`

When an image also has an `ENTRYPOINT` (next page), `CMD` becomes the **default arguments** to it.

```dockerfile
ENTRYPOINT ["python", "app.py"]
CMD ["--port", "8000"]
```

`docker run IMAGE` runs `python app.py --port 8000`, and `docker run IMAGE --port 9000` runs `python app.py --port 9000`. Page 26 covers the full table.

---

## 7. What a good `CMD` looks like

```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY . .
EXPOSE 8000
USER 10001:10001
CMD ["python", "app.py"]
```

| Guideline | Why |
|-----------|-----|
| **One `CMD`, last in the file** | It rarely changes, but is easy to find |
| **Exec form with double quotes** | PID 1 and signals work |
| **Run the app in the foreground** | A container lives only while PID 1 runs. A command that **daemonizes** (`nginx` without `-g "daemon off;"`) exits at once, and the container stops |
| **Log to stdout and stderr** | So `docker logs` works (page 09) |
| **Give a useful default** | `docker run IMAGE` should do the normal thing |

The foreground rule in practice: the official nginx image uses `CMD ["nginx", "-g", "daemon off;"]` for this reason.

---

## 8. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Single quotes in the exec form | Treated as shell form, and the command is not found | Use **double** quotes |
| `$VAR` in the exec form | Printed literally | `["sh","-c","... $VAR"]`, or shell form |
| A shell-form `CMD` with a pipe or `&&` | The shell is PID 1. Signals are lost. Exit 137 on stop | Exec form, or `exec` in a script |
| Starting a background service (`CMD service nginx start`) | PID 1 exits, so the container stops | Run it in the **foreground** |
| Two `CMD` lines | Only the last one counts | Keep one |
| Confusing `RUN` and `CMD` | `RUN` happens at build, `CMD` at start | Page 15, section 8 |
| Expecting `docker run IMAGE arg` to **append** to `CMD` | It **replaces** it | Use `ENTRYPOINT` for a fixed program |
| `CMD` with a command that exits immediately | The container stops at once | Check that PID 1 keeps running |
| `tail -f /dev/null` to "keep it alive" | Hides a real problem, and ignores signals | Fix the real command |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Default command** | What a container runs when you give no command |
| **Exec form** | A JSON list. The program starts directly |
| **Shell form** | A plain string. Run through `/bin/sh -c` |
| **PID 1** | The first process in the container. It gets the stop signal |
| **Foreground** | A program that keeps running in the terminal, not in the background |
| **Daemonize** | A program forking itself into the background (bad in containers) |
| **`exec`** | A shell command that replaces the shell with the program |

---

## 10. Try it yourself

1. Write one image with `CMD ["echo","hi"]` and one with `CMD echo hi`. Compare `docker image inspect -f '{{json .Config.Cmd}}'`.
2. Use `CMD ["echo", "$HOME"]`. What is printed? Fix it in two ways.
3. Run `docker run IMAGE echo different`. Which command ran?
4. Write the script from section 5. Run it with the exec form, and with `CMD /app.sh | cat`. Stop each one with `time docker stop` and read the exit codes.
5. Use `docker run --init` with the slow-stopping container. Does the stop time change?
6. Put two `CMD` lines in a Dockerfile. Which one runs?
7. Start `nginx` without `-g "daemon off;"` as `CMD`, and see what happens to the container.
8. **Clean up:** remove your containers and images.

---

## 11. Quick recap

- `CMD` is the **default command** of the container. It runs **at start**, and `docker run IMAGE other-command` **replaces** it.
- **Exec form** (`["a","b"]`, double quotes) starts your program directly. **Shell form** wraps it in `/bin/sh -c`.
- Variables, pipes and `&&` need a **shell**. The exec form has none.
- `docker stop` signals **PID 1**. With a shell as PID 1, the app may never hear the signal and gets killed after 10 seconds (exit 137).
- Use the **exec form**, or `exec` inside a shell script, so your app is PID 1.
- Run the app in the **foreground**, and log to stdout.

**Next page:** [26 `ENTRYPOINT`](26-ENTRYPOINT.md)
