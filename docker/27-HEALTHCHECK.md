# `HEALTHCHECK`

> **Before this page:** you have read page [26](26-ENTRYPOINT.md). A container is "running" as long as its main process is alive.
>
> **By the end of this page** you can teach Docker how to tell whether your application is **actually working**, set the timing options, read the three health states, and explain what Docker does (and does not do) when a container becomes unhealthy.

---

## 1. "Running" is not "working"

A web server's process can be alive while the application is **stuck**: deadlocked, out of database connections, or returning errors for every request. Docker sees a running process and reports `Up`.

`HEALTHCHECK` closes that gap. You give Docker a **small command** that tests the application. Docker runs it again and again, and reports the result.

```dockerfile
HEALTHCHECK [OPTIONS] CMD command
HEALTHCHECK NONE
```

---

## 2. A first example

We reuse the small web server from page 23, and add a health endpoint: a file named `health.txt`.

**Input file** (`www/health.txt`):
```text
ok
```

**Input file** (`www/index.html`):
```html
<h1>home</h1>
```

**Input file** (`Dockerfile`):
```dockerfile
FROM python:3.12-alpine
COPY www /www
EXPOSE 8000
HEALTHCHECK --interval=3s --timeout=2s --start-period=3s --retries=2 \
  CMD wget -q --spider http://127.0.0.1:8000/health.txt || exit 1
CMD ["python", "-m", "http.server", "8000", "--directory", "/www"]
```

The check runs `wget --spider`, which asks the server for the file **without downloading it**. `wget` exits `0` if the server answers successfully, and non-zero otherwise.

**Command:**
```bash
docker build -q -t docs-hc1 . > /dev/null
docker run -d --name h1 docs-hc1
docker ps --filter name=h1 --format '{{.Names}} | {{.Status}}'
```
**Sample Output:**
```text
h1 | Up Less than a second (health: starting)
```

A few seconds later:

**Command:**
```bash
sleep 6
docker ps --filter name=h1 --format '{{.Names}} | {{.Status}}'
docker inspect -f 'status={{.State.Health.Status}} failing={{.State.Health.FailingStreak}}' h1
```
**Sample Output:**
```text
h1 | Up 6 seconds (healthy)
status=healthy failing=0
```

The status column now says **`(healthy)`**.

---

## 3. The three states

A container with a health check is always in one of three health states.

| State | Meaning |
|-------|---------|
| **`starting`** | The container just started. Failures during the **start period** do not count yet |
| **`healthy`** | The most recent check succeeded |
| **`unhealthy`** | The check failed `--retries` times in a row |

**Read the diagram:** a container begins in `starting`, reaches `healthy` after the first success, and becomes `unhealthy` after enough failures in a row. A single success returns it to `healthy`.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    S["starting"] -- "check succeeds" --> H["healthy"]
    S -- "fails after the<br/>start period" --> U["unhealthy"]
    H -- "retries failures<br/>in a row" --> U
    U -- "one check succeeds" --> H
    classDef s fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef h fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef u fill:#FADBD8,stroke:#B03A2E,color:#000
    class S s
    class H h
    class U u
```

### 3.1 Watch it fail and recover

Break the check by deleting the health file:

**Command:**
```bash
docker exec h1 rm /www/health.txt
sleep 9
docker ps --filter name=h1 --format '{{.Names}} | {{.Status}}'
docker inspect -f 'status={{.State.Health.Status}} failing={{.State.Health.FailingStreak}}' h1
```
**Sample Output:**
```text
h1 | Up 15 seconds (unhealthy)
status=unhealthy failing=3
```

**The container is still running.** Look:

**Command:**
```bash
docker inspect -f 'running={{.State.Running}} status={{.State.Status}}' h1
```
**Sample Output:**
```text
running=true status=running
```

Now fix the problem:

**Command:**
```bash
docker exec h1 sh -c 'echo ok > /www/health.txt'
sleep 5
docker ps --filter name=h1 --format '{{.Names}} | {{.Status}}'
```
**Sample Output:**
```text
h1 | Up 20 seconds (healthy)
```

One successful check was enough to return to `healthy`.

---

## 4. The options

```dockerfile
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 CMD ...
```

| Option | Default | Meaning |
|--------|---------|---------|
| `--interval` | `30s` | Time **between** checks |
| `--timeout` | `30s` | How long one check may run. A slower check counts as a failure |
| `--start-period` | `0s` | Grace time at start-up. Failures during it **do not count** toward `retries`, but a success ends it early |
| `--start-interval` | `5s` | Check interval **during** the start period |
| `--retries` | `3` | Consecutive failures before `unhealthy` |

For the example above (`interval=3s`, `retries=2`), a broken app becomes `unhealthy` after about two checks (about 6 seconds). For real applications, use longer intervals (10 to 30 seconds): a check that runs too often wastes CPU and can itself overload a struggling app.

**What the command's exit code means:**

| Exit code | Meaning |
|-----------|---------|
| `0` | **Healthy**: success |
| `1` | **Unhealthy**: failure |
| `2` | Reserved. Do not use it |

Any non-zero code fails the check in practice, but **write `exit 1`**.

---

## 5. Why a check fails: read the log

Docker keeps the **output of the last five checks**. This is the place to look when a container is `unhealthy`.

**Command** (a check against a page that does not exist):
```bash
docker run -d --name h6 \
  --health-cmd 'wget -q --spider http://127.0.0.1:8000/nothing || exit 1' \
  --health-interval 2s --health-retries 1 \
  python:3.12-alpine python -m http.server 8000
sleep 5
docker inspect -f '{{range .State.Health.Log}}exit={{.ExitCode}} out={{printf "%q" .Output}}{{"\n"}}{{end}}' h6 | head -2
```
**Sample Output:**
```text
exit=1 out="wget: server returned error: HTTP/1.0 404 File not found\n"
exit=1 out="wget: server returned error: HTTP/1.0 404 File not found\n"
```

The reason is right there: `404 File not found`. A command that does not exist gives exit code **127**:

**Sample Output** (for `--health-cmd 'nosuchtool'`):
```text
exit=127 out="/bin/sh: nosuchtool: not found\n"
```

This is a common error: **the health check tool must exist in the image**. A slim image may have no `curl` or `wget`. Install it, or write the check with something that is already there (a small script, or the application's own binary).

Clean up: `docker rm -f h1 h6`.

---

## 6. Checks you can write

The check is any command that can **exit 0 or non-zero**. Choose one that proves the application can do its job.

| App | Check |
|-----|-------|
| Web server | `wget -q --spider http://127.0.0.1:8000/health \|\| exit 1` (or `curl -fsS http://127.0.0.1:8000/health`) |
| PostgreSQL | `pg_isready -U postgres` |
| Redis | `redis-cli ping` |
| MySQL | `mysqladmin ping -h 127.0.0.1` |
| A TCP service | `nc -z 127.0.0.1 5432` |
| A background worker | `test -f /tmp/heartbeat && find /tmp/heartbeat -mmin -1 \| grep -q .` |

What a good check does:

- **Tests the real function**, not just that a port is open. A `/health` endpoint that also checks the database connection is better than the home page.
- **Is fast and cheap**, because it runs forever.
- **Runs inside the container**, so address the app as `127.0.0.1` (and make sure the app listens there).
- **Has no side effects.**

---

## 7. In the Dockerfile, or at run time

You can set or replace the check when you start the container:

**Command:**
```bash
docker run -d --name h3 \
  --health-cmd 'exit 1' --health-interval 2s --health-retries 1 \
  alpine:3.20 sleep 60
sleep 6
docker ps --filter name=h3 --format '{{.Names}} | {{.Status}}'
```
**Sample Output:**
```text
h3 | Up 6 seconds (unhealthy)
```

| Flag | Meaning |
|------|---------|
| `--health-cmd` | The check command |
| `--health-interval`, `--health-timeout`, `--health-retries`, `--health-start-period` | The same options as in the Dockerfile |
| `--no-healthcheck` | **Disable** the check, even if the image has one |

**Command:**
```bash
docker run -d --name h2 --no-healthcheck docs-hc1
sleep 2
docker ps --filter name=h2 --format '{{.Names}} | {{.Status}}'
```
**Sample Output:**
```text
h2 | Up 2 seconds
```

No health text appears at all.

To remove a check **inherited from a base image**, use `HEALTHCHECK NONE` in your Dockerfile:

**Input file** (`Dockerfile`):
```dockerfile
FROM docs-hc1
HEALTHCHECK NONE
```

**Command:**
```bash
docker image inspect docs-hc2 -f '{{json .Config.Healthcheck}}'
```
**Sample Output:**
```text
{"Test":["NONE"]}
```

Only the **last** `HEALTHCHECK` in a Dockerfile counts.

---

## 8. Reading health from outside

| You want to... | Command |
|----------------|---------|
| See health in the list | `docker ps` (the `STATUS` column) |
| List only healthy or unhealthy containers | `docker ps --filter health=healthy` and `--filter health=unhealthy` |
| Get the exact status | `docker inspect -f '{{.State.Health.Status}}' NAME` |
| See recent check output | `docker inspect -f '{{json .State.Health.Log}}' NAME` |
| Watch changes | `docker events --filter event=health_status` |

**Command:**
```bash
docker events --since 15s --until 0s --filter container=h5 --filter event=health_status
```
**Sample Output** (shortened):
```text
container health_status: unhealthy b8a0993fc9c4...
container health_status: healthy b8a0993fc9c4...
```

A script or CI job can **wait until a container is healthy** before running tests:

```bash
until [ "$(docker inspect -f '{{.State.Health.Status}}' db)" = "healthy" ]; do sleep 1; done
```

Docker Compose uses the same status for `depends_on` with `condition: service_healthy` (Part 4).

---

## 9. What Docker does when a container is unhealthy

**Nothing, by itself.** Plain Docker only **reports** the state. It does **not** restart the container (the restart policy from page 08 reacts to **exit**, not to `unhealthy`). The container keeps running, as section 3.1 showed.

| Who acts on `unhealthy` | What it does |
|-------------------------|--------------|
| **Docker (standalone)** | Reports only |
| **Docker Swarm** | Replaces the unhealthy task |
| **Docker Compose** | Other services can **wait** for `healthy`, but nothing restarts it |
| **Kubernetes** | **Ignores** the Dockerfile `HEALTHCHECK`. You define **liveness, readiness and startup probes** in the pod spec instead |
| **Load balancers (AWS ELB/ALB, etc.)** | Use their own checks against your endpoint |

So for Kubernetes, the Dockerfile `HEALTHCHECK` is useful for local development and Compose, but you still need to configure probes in the manifest.

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| The check tool (`curl`, `wget`) is not in the image | Exit 127, always `unhealthy` | Install it or use another tool |
| The app listens on `0.0.0.0` but the check uses a wrong address, or the app binds only to another interface | Always `unhealthy` | Check `127.0.0.1:PORT` from inside |
| Too short an `--interval` | Wasted CPU, and the check slows the app | 10 to 30 seconds |
| No `--start-period` for a slow app | `unhealthy` during start-up | Set it to the app's start time |
| Checking only that the port is open | Misses a broken application | Check a real `/health` endpoint |
| A very long `--timeout` | A hung app takes a long time to be noticed | A few seconds |
| Expecting Docker to **restart** an unhealthy container | It does not | Use an orchestrator, or a watchdog |
| Expecting Kubernetes to use it | It ignores it | Define probes |
| A check with a side effect (writes data) | Surprises | Read-only checks |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Health check** | A command Docker runs repeatedly to test the app |
| **Healthy / unhealthy / starting** | The three health states |
| **Interval / timeout** | How often it runs, and how long one run may take |
| **Retries** | Failures in a row before `unhealthy` |
| **Start period** | Grace time at start-up |
| **Probe** | The Kubernetes equivalent of a health check |
| **Liveness / readiness** | Kubernetes questions: "is it alive?" and "can it take traffic?" |

---

## 12. Try it yourself

1. Add a `HEALTHCHECK` to the web server image. Run it and watch `docker ps` change from `starting` to `healthy`.
2. Delete the health file inside the container. How long until it becomes `unhealthy`? Restore it.
3. Read the check log with `docker inspect -f '{{json .State.Health.Log}}'`.
4. Use `--health-cmd` and `--no-healthcheck` at run time on an image that has none.
5. Write a check that uses a tool that is **not** installed. What exit code do you get?
6. Write a loop that waits for a container to become healthy before running `curl` against it.
7. Explain in two sentences why Kubernetes does not use the Dockerfile `HEALTHCHECK`.
8. **Clean up:** remove your containers and images.

---

## 13. Quick recap

- `HEALTHCHECK CMD command` lets Docker test whether the app **works**, not just whether the process is alive.
- Exit **0** is healthy, **1** is unhealthy. States are `starting`, `healthy`, `unhealthy`.
- Options: `--interval`, `--timeout`, `--start-period`, `--retries`. Use sensible, not tiny, values.
- Read results with `docker ps`, `docker inspect` (the **Log** shows why it failed) and `docker events`.
- **Plain Docker does not restart an unhealthy container.** Kubernetes ignores the Dockerfile check and uses probes.
- The check tool **must exist inside the image**.

**Next page:** [28 `VOLUME`](28-VOLUME.md)
