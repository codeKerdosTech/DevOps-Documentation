# `STOPSIGNAL`

> **Before this page:** you have read page [30](30-SHELL.md). Pages 08 and 25 explained that `docker stop` sends **SIGTERM** to PID 1 and, after ten seconds, **SIGKILL**.
>
> **By the end of this page** you can choose which signal tells your application to shut down, see why some programs need something other than SIGTERM, set the signal in the Dockerfile or at run time, and tune the grace period.

---

## 1. What `STOPSIGNAL` does

`STOPSIGNAL` sets **which signal `docker stop` sends** to the container's main process (PID 1).

```dockerfile
STOPSIGNAL SIGQUIT
STOPSIGNAL SIGINT
STOPSIGNAL 10          # a signal number also works
```

If you do not set it, the signal is **SIGTERM**.

A **signal** is a short message the operating system delivers to a process. Programs choose how to react: shut down tidily, reload their configuration, or ignore it. Different programs listen for **different** signals as their "please finish up".

| Signal | Number | Usual meaning |
|--------|--------|---------------|
| `SIGTERM` | 15 | "Please terminate." The default for `docker stop` |
| `SIGINT` | 2 | Interrupt. What Ctrl+C sends |
| `SIGQUIT` | 3 | Quit. **nginx uses it for a graceful shutdown** |
| `SIGHUP` | 1 | Hang up. Often means "reload configuration" |
| `SIGUSR1` / `SIGUSR2` | 10 / 12 | User-defined. Meaning is chosen by the program |
| `SIGKILL` | 9 | Cannot be caught. The process is destroyed |

---

## 2. A program that reports which signal it received

To see the effect, we need an application that tells us what it heard.

**Input file** (`sigapp.sh`):
```sh
#!/bin/sh
for s in TERM INT QUIT USR1 HUP; do
  trap "echo 'app: received SIG$s'; exit 0" $s
done
echo "app: ready, waiting for a signal"
while true; do sleep 1; done
```

The script traps five signals, prints which one arrived, and exits cleanly.

### 2.1 The default: SIGTERM

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY sigapp.sh /sigapp.sh
CMD ["/sigapp.sh"]
```

**Command:**
```bash
docker build -q -t docs-sig1 . > /dev/null
docker image inspect docs-sig1 -f 'stopsignal=[{{.Config.StopSignal}}]'
docker run -d --name s1 docs-sig1
sleep 1
docker stop s1
docker logs s1
docker rm s1
```
**Sample Output:**
```text
stopsignal=[]
s1
app: ready, waiting for a signal
app: received SIGTERM
s1
```

The setting is empty (`[]`), and the app received **SIGTERM**.

### 2.2 `STOPSIGNAL SIGQUIT`

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY sigapp.sh /sigapp.sh
STOPSIGNAL SIGQUIT
CMD ["/sigapp.sh"]
```

**Command:**
```bash
docker build -q -t docs-sig2 . > /dev/null
docker image inspect docs-sig2 -f 'stopsignal=[{{.Config.StopSignal}}]'
docker run -d --name s2 docs-sig2
sleep 1
docker stop s2
docker logs s2
docker rm s2
```
**Sample Output:**
```text
stopsignal=[SIGQUIT]
s2
app: ready, waiting for a signal
app: received SIGQUIT
s2
```

The same command, `docker stop`, now delivered **SIGQUIT**.

### 2.3 A number instead of a name

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
COPY sigapp.sh /sigapp.sh
STOPSIGNAL 10
CMD ["/sigapp.sh"]
```

**Sample Output** (after build, run, `docker stop`, `docker logs`):
```text
stopsignal=[10]
app: ready, waiting for a signal
app: received SIGUSR1
```

Signal **10** is **SIGUSR1** on Linux. Names are clearer, so **prefer names** (`SIGUSR1`). Numbers can differ between operating systems.

**Read the diagram:** `docker stop` always does two things in order. The signal in step 1 is what you control.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    S["docker stop"] --> A["1. Send the stop signal<br/>SIGTERM by default<br/>or STOPSIGNAL"]
    A --> B{"Exited within<br/>10 seconds?"}
    B -- "yes" --> C["Clean stop"]
    B -- "no" --> D["2. Send SIGKILL<br/>exit code 137"]
    classDef s fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef a fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef bad fill:#FADBD8,stroke:#B03A2E,color:#000
    class S s
    class A,B a
    class C ok
    class D bad
```

---

## 3. Why you would change it

Some programs use a signal **other than SIGTERM** for a graceful stop. Sending them SIGTERM would stop them **abruptly**.

Look at nginx:

**Command:**
```bash
docker image inspect nginx:latest -f 'nginx stopsignal={{.Config.StopSignal}}'
```
**Sample Output:**
```text
nginx stopsignal=SIGQUIT
```

nginx treats **SIGQUIT as a graceful shutdown** (finish current requests, then exit) and SIGTERM as a fast shutdown. The official image sets `STOPSIGNAL SIGQUIT`, so `docker stop` gives nginx the polite kind.

| Program | Graceful stop signal | Notes |
|---------|---------------------|-------|
| nginx | `SIGQUIT` | `SIGTERM` is a fast stop |
| Apache httpd | `SIGWINCH` | `SIGTERM` is a fast stop |
| PostgreSQL | `SIGINT` ("fast shutdown") | `SIGTERM` is "smart shutdown": waits for all clients to leave |
| Java and most apps | `SIGTERM` | The default is correct |
| Node.js, Python, Go | `SIGTERM` | The app must install a handler for it |

Always check the **documentation of the program** for its recommended stop signal.

---

## 4. Setting it at run time, and the other ways to send a signal

You do not have to rebuild the image to change the signal for one container:

**Command:**
```bash
docker run -d --name s6 --stop-signal SIGINT docs-sig1
sleep 1
docker stop s6
docker logs s6
docker rm s6
```
**Sample Output:**
```text
s6
app: ready, waiting for a signal
app: received SIGINT
s6
```

You can also give a signal for **one** `docker stop`:

**Command:**
```bash
docker run -d --name s4 docs-sig1
sleep 1
docker stop -s SIGHUP s4
docker logs s4
docker rm s4
```
**Sample Output:**
```text
s4
app: ready, waiting for a signal
app: received SIGHUP
s4
```

| You want | Command |
|----------|---------|
| The default signal for **every** container of an image | `STOPSIGNAL` in the Dockerfile |
| A signal for **one** container | `docker run --stop-signal SIGINT ...` |
| A signal for **one stop** | `docker stop -s SIGHUP NAME` |
| Send a signal **without** stopping | `docker kill -s SIGUSR1 NAME` (below) |

`docker kill` can send **any signal** without a stop sequence. For example, "reload your configuration":

**Command:**
```bash
docker run -d --name s5 docs-sig1
sleep 1
docker kill -s SIGUSR1 s5
sleep 1
docker logs s5
docker inspect -f 'status={{.State.Status}}' s5
docker rm s5
```
**Sample Output:**
```text
s5
app: ready, waiting for a signal
app: received SIGUSR1
status=exited
```

(Our test app exits on any signal. A real application would reload its settings and keep running. `docker kill -s HUP NAME` is a standard way to ask nginx or HAProxy to **reload** a changed config without stopping.)

---

## 5. The grace period: when the signal is ignored

If the process does not exit after the stop signal, Docker waits and then sends **SIGKILL**. The wait defaults to **10 seconds**. You can change it for a single stop:

**Command:**
```bash
docker run -d --name s7 alpine:3.20 sleep 300
time docker stop -t 3 s7
docker rm s7
```
**Sample Output:**
```text
s7

real	0m3.2s
s7
```

`-t 3` shortened the grace period to three seconds. Now an application that deliberately **ignores** SIGTERM:

**Input file** (`deaf.sh`):
```sh
#!/bin/sh
trap '' TERM
echo "deaf: ignoring SIGTERM"
while true; do sleep 1; done
```

**Command** (container built from an image that runs `/deaf.sh`):
```bash
docker run -d --name s8 docs-sig4
sleep 1
time docker stop -t 3 s8
docker inspect -f 'exit={{.State.ExitCode}}' s8
docker rm s8
```
**Sample Output:**
```text
s8

real	0m3.1s
exit=137
```

After three seconds, SIGKILL. Exit code **137** means "killed". The program never got to clean up.

The grace period can be set permanently: `docker run --stop-timeout 30 ...` (or `stop_grace_period` in Compose). **Slow shutdowns need longer**: a database flushing data, or a worker finishing a job, may need 30 to 60 seconds. In Kubernetes the equivalent is `terminationGracePeriodSeconds`.

---

## 6. `STOPSIGNAL` does not fix the PID 1 problem

`STOPSIGNAL` chooses **which** signal. It does not choose **who receives it**. The signal still goes to **PID 1**. If a shell is PID 1 and does not forward the signal (page 25), your application never hears it, whichever signal you choose.

Before blaming the signal, check:

1. Is your application PID 1? (`docker top` or `docker exec NAME ps`.) Use the **exec form** and `exec "$@"` in scripts (pages 25 and 26).
2. Does the application **handle** the signal? Many frameworks need a handler installed. Test it by `docker stop` and see if it takes the full 10 seconds.

---

## 7. A summary in one table

| Question | Answer |
|----------|--------|
| What is the default stop signal? | `SIGTERM` |
| Where do I change it for the image? | `STOPSIGNAL` in the Dockerfile |
| How do I see the current setting? | `docker image inspect -f '{{.Config.StopSignal}}'` (empty means the default) |
| How long does Docker wait before `SIGKILL`? | 10 seconds. Change with `-t`, `--stop-timeout` or `stop_grace_period` |
| What does exit code 137 mean? | The process was killed (it did not stop in time, or ran out of memory) |
| Does it change which process gets the signal? | No. Always PID 1 |

---

## 8. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Using the default signal for nginx or Apache in your **own** image | A fast, not graceful, shutdown | Set the program's recommended signal |
| A shell script as PID 1 without `exec` | The signal never reaches the app | `exec "$@"` |
| A shell-form `CMD` with a pipe or `&&` | Same | Exec form |
| An app with no signal handler | `docker stop` always takes 10 seconds | Handle SIGTERM in the code |
| A too-short grace period | Data loss, half-finished jobs | A longer `--stop-timeout` |
| A signal **number** that differs between systems | A different signal than intended | Use names (`SIGQUIT`) |
| Using `docker kill` to stop things | No graceful chance (it sends SIGKILL by default) | `docker stop` |
| Setting `STOPSIGNAL SIGKILL` | The app can never clean up | Pick a catchable signal |
| Assuming `docker stop` and a Kubernetes pod delete behave identically | Kubernetes has its own signal and grace-period settings | Read the pod spec |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Signal** | A message from the operating system to a process |
| **SIGTERM** | "Please terminate." The default stop signal |
| **SIGKILL** | "Die now." It cannot be caught or ignored |
| **SIGQUIT / SIGINT / SIGHUP** | Quit, interrupt, hang up |
| **Graceful shutdown** | Finishing current work before exiting |
| **Grace period** | The time allowed between the stop signal and SIGKILL |
| **Trap** | A shell command that reacts to a signal |

---

## 10. Try it yourself

1. Write the `sigapp.sh` script from section 2. Run it with the default stop signal and read the log after `docker stop`.
2. Add `STOPSIGNAL SIGQUIT` and repeat.
3. Use `docker run --stop-signal SIGINT` without changing the Dockerfile.
4. Use `docker stop -s SIGHUP`, and `docker kill -s SIGUSR1`. What is the difference in the container's final state?
5. Check the stop signal of the official `nginx` and `postgres` images with `docker image inspect`.
6. Make a script that ignores SIGTERM, and measure `docker stop` with and without `-t 2`. What exit code do you see?
7. Run `docker stop` on a container whose `CMD` is a shell form with a pipe. How long does it take?
8. **Clean up:** remove your containers and images.

---

## 11. Quick recap

- `STOPSIGNAL` sets the signal `docker stop` sends. The default is **SIGTERM**.
- Some programs need a **different** graceful signal: **nginx** uses `SIGQUIT`, and PostgreSQL's fast shutdown uses `SIGINT`.
- Override at run time with `--stop-signal`, or for one stop with `docker stop -s`. `docker kill -s` sends any signal without the stop sequence.
- If the process does not exit within the grace period (**10 seconds** by default), Docker sends **SIGKILL** (exit **137**).
- `STOPSIGNAL` does **not** fix a shell-as-PID-1 problem: make the app PID 1.
- Prefer signal **names** over numbers.

**Next page:** [32 `ONBUILD`](32-ONBUILD.md)
