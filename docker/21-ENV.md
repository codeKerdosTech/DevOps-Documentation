# `ENV`

> **Before this page:** you have read page [20](20-WORKDIR.md). On page [11](11-ports-and-environment.md) you passed environment variables with `docker run -e`.
>
> **By the end of this page** you can bake default environment variables into an image, explain how they reach both the build and the running container, override them at run time, update `PATH`, and avoid putting secrets in them.

---

## 1. What `ENV` does

`ENV` sets an **environment variable** in the image. The value is available to every **later build step** and to **every container** started from the image.

```dockerfile
ENV KEY=value
ENV KEY1=value1 KEY2=value2
```

Use it for **default configuration** that the application reads from the environment: a port, a mode, a folder, a log level.

---

## 2. A first example

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENV APP_NAME=billing
ENV APP_PORT=8080 APP_MODE="production mode"
ENV GREETING="Hello from $APP_NAME"
RUN echo "build time: $GREETING / port $APP_PORT"
CMD ["sh", "-c", "echo \"run time: $GREETING / $APP_MODE\""]
```

**Command:**
```bash
docker build --progress=plain --no-cache -t docs-env1 .
```
**Sample Output** (the line from the `RUN` step):
```text
#5 0.193 build time: Hello from billing / port 8080
```

**Command:**
```bash
docker run --rm docs-env1
```
**Sample Output:**
```text
run time: Hello from billing / production mode
```

The same variables worked at **build time** (`RUN`) and at **run time** (`CMD`). That is the key difference from `ARG` (page 22), which only exists during the build.

Notes on the syntax:

| Written | Meaning |
|---------|---------|
| `ENV APP_PORT=8080 APP_MODE="production mode"` | Several variables in one line. Quote values with spaces |
| `ENV GREETING="Hello from $APP_NAME"` | A value can use an **earlier** variable |
| `ENV KEY value with spaces` | The **old** syntax (no `=`). The rest of the line is the value. It works, but prefer `KEY=value` |

**Command** (the old syntax):
```dockerfile
FROM alpine:3.20
ENV OLD_STYLE some value with spaces
CMD ["sh","-c","echo [$OLD_STYLE]"]
```
**Sample Output** (after building and running):
```text
[some value with spaces]
```

---

## 3. Where the values live

`ENV` values are stored in the image's configuration (page 05). They are visible in several places:

**Command:**
```bash
docker run --rm docs-env1 env | grep -E "APP_|GREETING"
```
**Sample Output:**
```text
APP_NAME=billing
APP_PORT=8080
APP_MODE=production mode
GREETING=Hello from billing
```

**Command:**
```bash
docker history docs-env1 --no-trunc --format '{{.CreatedBy}}' | grep ENV
```
**Sample Output:**
```text
ENV GREETING=Hello from billing
ENV APP_PORT=8080 APP_MODE=production mode
ENV APP_NAME=billing
```

Anyone who can pull the image can read these with `docker inspect` or `docker history`. **Remember this when you choose what to put in `ENV`** (section 8).

---

## 4. Overriding at run time

An `ENV` value is a **default**. `docker run -e` replaces it for that container.

**Command:**
```bash
docker run --rm -e APP_MODE=debug docs-env1
docker run --rm -e GREETING="Hi there" docs-env1
```
**Sample Output:**
```text
run time: Hello from billing / debug
run time: Hi there / production mode
```

The first command changed `APP_MODE`. The second changed `GREETING` (which was built from `APP_NAME`): the new value **replaced** it completely, and it was **not** re-computed.

An empty override sets the variable to an empty string, and does not unset it:

**Command:**
```bash
docker run --rm -e APP_NAME= docs-env1 sh -c 'echo "[$APP_NAME]"'
```
**Sample Output:**
```text
[]
```

**Read the diagram:** the image provides defaults. The person running the container may replace any of them. The program sees the final set.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["ENV in the image<br/>defaults"] --> C["Final environment<br/>of the container"]
    B["docker run -e<br/>or --env-file<br/>overrides"] --> C
    C --> P["Your program<br/>reads the variables"]
    classDef img fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef run fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef out fill:#D5F5E3,stroke:#1E8449,color:#000
    class A img
    class B run
    class C,P out
```

This is the standard way to make **one image** work in development, test and production: the image holds sensible defaults, and each environment overrides what differs.

---

## 5. A common use: `PATH`

`PATH` is an environment variable too. Add your tools to it **without losing the existing value**:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN mkdir -p /opt/tools/bin && printf '#!/bin/sh\necho tool is running\n' > /opt/tools/bin/mytool && chmod +x /opt/tools/bin/mytool
ENV PATH="/opt/tools/bin:${PATH}"
CMD ["mytool"]
```

**Command:**
```bash
docker build -q -t docs-env4 . > /dev/null
docker run --rm docs-env4
docker run --rm docs-env4 sh -c 'echo $PATH'
```
**Sample Output:**
```text
tool is running
/opt/tools/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
```

Your folder came **first**, followed by the original value. If you wrote `ENV PATH="/opt/tools/bin"` alone, you would **lose** `/usr/bin` and `ls` would stop working.

Other typical uses: `ENV NODE_ENV=production`, `ENV PYTHONUNBUFFERED=1`, `ENV JAVA_OPTS="-Xmx512m"`, `ENV TZ=Asia/Kolkata`.

---

## 6. Variable expansion: where `$VAR` works

Docker expands `$VAR` (and `${VAR}`) **itself** in some instructions, and passes it to a **shell** in others.

| Instruction | Who expands `$VAR`? |
|-------------|---------------------|
| `ENV`, `WORKDIR`, `COPY`, `ADD`, `EXPOSE`, `USER`, `LABEL`, `VOLUME`, `STOPSIGNAL`, `FROM` | **Docker**, at build time |
| `RUN` (shell form) | The **shell**, at build time |
| `CMD` / `ENTRYPOINT` **shell form** | The **shell**, at run time |
| `CMD` / `ENTRYPOINT` **exec form** | **Nobody.** There is no shell |

The last row is the famous trap:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENV NAME=world
CMD ["echo", "hello $NAME"]
```

**Command:**
```bash
docker build -q -t docs-env2 . > /dev/null
docker run --rm docs-env2
```
**Sample Output:**
```text
hello $NAME
```

`$NAME` was printed **literally**. Fix it by using the shell form, or by starting a shell yourself:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENV NAME=world
CMD echo "hello $NAME"
```

**Sample Output:**
```text
hello world
```

Or keep the exec form: `CMD ["sh", "-c", "echo hello $NAME"]`.

---

## 7. A gotcha: variables set in the **same** `ENV` line

All variables in one `ENV` instruction are computed **before** any of them is set. So they cannot refer to each other in that line.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ENV A=1 B=$A
RUN echo "A=$A B=[$B]"
ENV C=1
ENV D=$C
RUN echo "C=$C D=$D"
```

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output** (the two printed lines):
```text
#5 0.281 A=1 B=[]
#6 0.305 C=1 D=1
```

`B` is **empty**, because `$A` did not exist yet when `ENV A=1 B=$A` was read. When `D=$C` is a **separate** instruction, `C` already exists, so it works. If one variable depends on another, put them in **separate** `ENV` lines.

---

## 8. Do not put secrets in `ENV`

```dockerfile
ENV DB_PASSWORD=supersecret
```

This is a bad idea. The password is stored in the image, in plain text, in every layer's metadata. BuildKit warns you:

**Command:**
```bash
docker build -t docs-env6 .
docker inspect -f '{{.Config.Env}}' docs-env6
```
**Sample Output:**
```text
#1 WARN: SecretsUsedInArgOrEnv: Do not use ARG or ENV instructions for sensitive data (ENV "DB_PASSWORD") (line 2)
[PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin DB_PASSWORD=supersecret]
```

Anyone who pulls the image reads the password. Instead:

| Instead of... | Do this |
|---------------|---------|
| A password in `ENV` | Pass it at run time: `docker run -e DB_PASSWORD` (page 11), or `--env-file`, or an orchestrator's secret store |
| A token needed **during the build** | A build secret: `RUN --mount=type=secret,...` (page 35) |

`ENV` is for **non-sensitive defaults**: ports, modes, paths, feature flags.

---

## 9. `ENV` and the build cache

Changing an `ENV` line invalidates the cache for **that step and everything after it**, like any other instruction. If a value changes often, such as a build number, put it **late** in the Dockerfile.

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `ENV PATH="/my/bin"` | The original `PATH` is lost, and basic commands disappear | `ENV PATH="/my/bin:${PATH}"` |
| `$VAR` in exec-form `CMD` | Printed literally | Shell form, or `["sh","-c","..."]` |
| `ENV A=1 B=$A` | `B` is empty | Two `ENV` instructions |
| Passwords or tokens in `ENV` | Readable by anyone with the image | Pass at run time, or use secrets |
| A value with spaces and no quotes (new syntax) | Parse error or wrong value | `ENV KEY="a b c"` |
| Expecting `docker run -e X=...` to change an earlier **build** step | It cannot. The build already finished | Use `ARG` for build-time choices |
| Setting a variable with `RUN export X=1` | It is lost after that step | Use `ENV` |
| Using `ENV` just for a build-only value | It leaks into every container | Use `ARG` |

The `export` mistake in detail: `RUN export X=1` sets `X` only for that single shell, which ends with the step. Only `ENV` persists.

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Environment variable** | A named value passed to a process |
| **Default** | A value the image provides when no override is given |
| **Override** | A value supplied at `docker run` that replaces the default |
| **Expansion** | Replacing `$VAR` with its value |
| **`PATH`** | The list of folders searched for commands |

---

## 12. Try it yourself

1. Write a Dockerfile with `ENV GREETING=hello` and `CMD ["sh","-c","echo $GREETING"]`. Run it, then override with `-e GREETING=namaste`.
2. Run `docker inspect -f '{{.Config.Env}}' IMAGE` and `docker history --no-trunc IMAGE`. Find your variable in both.
3. Write `CMD ["echo", "$HOME"]`. What does it print? Fix it in two ways.
4. Write `ENV A=1 B=$A` and print `B`. Then fix it.
5. Add a folder to `PATH` the right way, and run a script from it by name only.
6. Put `ENV SECRET=abc` in an image and find it with `docker inspect`. Then explain how you would pass it safely.
7. **Clean up:** remove your test images.

---

## 13. Quick recap

- `ENV KEY=value` sets a **default** variable that exists at **build time and run time**.
- `docker run -e` and `--env-file` **override** it. The program sees the final result.
- Add to `PATH` as `ENV PATH="/new:${PATH}"`.
- **Exec-form `CMD` does not expand `$VAR`.** Use the shell form or `sh -c`.
- Variables in **one** `ENV` line cannot refer to each other.
- **Never put secrets in `ENV`**: they are readable from the image.

**Next page:** [22 `ARG`](22-ARG.md)
