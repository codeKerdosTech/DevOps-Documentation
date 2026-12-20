# `SHELL`

> **Before this page:** you have read page [29](29-LABEL.md). Pages 17 and 25 explained that the **shell form** of `RUN`, `CMD` and `ENTRYPOINT` runs through `/bin/sh -c`.
>
> **By the end of this page** you can change the shell that the shell form uses, turn on `pipefail` for the whole Dockerfile, use bash features in `RUN`, and recognise the cases where `SHELL` fails.

---

## 1. What `SHELL` does

`SHELL` changes the **default shell** used by the **shell form** of `RUN`, `CMD` and `ENTRYPOINT`.

```dockerfile
SHELL ["executable", "parameters"]
```

The default, on Linux, is:

```dockerfile
SHELL ["/bin/sh", "-c"]
```

So `RUN echo hi` really means `/bin/sh -c "echo hi"`. When you change `SHELL`, the same `RUN echo hi` runs through your chosen shell instead.

---

## 2. A first example: switch to bash

On Debian, `/bin/sh` is a small, strict shell (`dash`). `bash` offers more features. `SHELL` switches between them mid-file.

**Input file** (`Dockerfile`):
```dockerfile
FROM debian:bookworm-slim
RUN echo "default shell: $0"
SHELL ["/bin/bash", "-c"]
RUN echo "now using: $0"
RUN echo "bash feature: ${BASH_VERSION%%.*}"
```

`$0` is the name of the running shell. `$BASH_VERSION` exists only in bash.

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output** (the three lines that print):
```text
#5 0.193 default shell: /bin/sh
#6 0.288 now using: /bin/bash
#7 0.238 bash feature: 5
```

Before `SHELL`, steps used `/bin/sh`. After it, they use `/bin/bash`, and bash-only features work (`${BASH_VERSION}`, arrays, `[[ ... ]]`, `<(...)`, `{1..5}` and so on).

**Read the diagram:** what a plain `RUN` line becomes, before and after the instruction.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["RUN echo hi"] -- "default SHELL" --> B["/bin/sh -c echo hi"]
    C["SHELL bash -o pipefail -c"] --> D["RUN echo hi"]
    D --> E["/bin/bash -o pipefail -c echo hi"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef c fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,D a
    class B,E b
    class C c
```

---

## 3. The best reason to use it: `pipefail`

Page 17 showed that a failing command in the **front** of a pipe does **not** fail the build:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN false | cat
RUN echo "this still ran"
```

The build **succeeds**, even though `false` failed. With `-o pipefail`, any failing part makes the **whole pipe fail**:

**Input file** (`Dockerfile`):
```dockerfile
FROM debian:bookworm-slim
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN false | cat
RUN echo "not reached"
```

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output** (the end of the log):
```text
ERROR: failed to solve: process "/bin/bash -o pipefail -c false | cat" did not complete successfully: exit code: 1
```

The build stops at the failing pipe, and `not reached` never runs. The error message even shows the **exact shell command line**: `/bin/bash -o pipefail -c ...`.

This matters for the very common download-and-run pattern:

```dockerfile
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN curl -fsSL https://example.com/install.sh | bash
```

If the `curl` fails (network error, 404), the build **stops**. Without `pipefail`, the empty output would be piped to `bash`, which would succeed with nothing, and the broken image would be published.

> **Recommendation:** whenever a Dockerfile uses pipes in `RUN`, put `SHELL ["/bin/bash", "-o", "pipefail", "-c"]` near the top (and install `bash` on Alpine). Linters such as `hadolint` flag pipes without it (rule DL4006).

---

## 4. `SHELL` affects later instructions only, and `CMD` too

`SHELL` applies to every shell-form `RUN`, `CMD` and `ENTRYPOINT` **after** it. It is stored in the image, and you can read it back:

**Input file** (`Dockerfile`):
```dockerfile
FROM debian:bookworm-slim
SHELL ["/bin/bash", "-c"]
CMD echo "shell form CMD runs in: $0"
```

**Command:**
```bash
docker build -q -t docs-sh6 . > /dev/null
docker image inspect docs-sh6 -f '{{json .Config.Cmd}} shell={{json .Config.Shell}}'
docker run --rm docs-sh6
```
**Sample Output:**
```text
["/bin/bash","-c","echo \"shell form CMD runs in: $0\""] shell=["/bin/bash","-c"]
shell form CMD runs in: /bin/bash
```

You can use `SHELL` more than once. Each one applies to the lines that follow it, until the next `SHELL`.

It has **no effect** on the **exec form** (`RUN ["echo","hi"]`), which never uses a shell.

---

## 5. The shell must exist in the image

`SHELL` does not install anything. If the program is missing, the next shell-form step fails.

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
SHELL ["/bin/bash", "-c"]
RUN echo hi
```

**Sample Output:**
```text
#5 ERROR: process "/bin/bash -c echo hi" did not complete successfully: exit code: 1
```

Alpine has no bash (page 16). Fix it by **installing bash first, using the exec form** (so the missing shell is not needed to install itself):

```dockerfile
FROM alpine:3.20
RUN ["apk", "add", "--no-cache", "bash"]
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN echo "bash is here"
```

If you only need `pipefail` on Alpine, you do not need bash at all. Alpine's own shell (BusyBox `ash`) supports it:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
SHELL ["/bin/sh", "-o", "pipefail", "-c"]
RUN false | cat
RUN echo "not reached"
```

**Sample Output** (the error):
```text
#5 ERROR: process "/bin/sh -o pipefail -c false | cat" did not complete successfully: exit code: 1
```

This was tested on Alpine 3.20 (BusyBox 1.36). The build stops at the failing pipe, so a lighter `SHELL` line is enough there.

---

## 6. Beyond shells: any program that takes `-c`

`SHELL` can name any program that accepts the command as its argument. A playful, real example is Python:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN apk add --no-cache python3
SHELL ["/usr/bin/python3", "-c"]
RUN print("this line ran inside python")
```

**Command:**
```bash
docker build --progress=plain --no-cache .
```
**Sample Output** (the printed line):
```text
#6 0.250 this line ran inside python
```

The `RUN` line was **Python code**, not a shell command. This is rarely a good idea in practice, but it shows exactly what `SHELL` does: it just changes **what receives the text** of shell-form instructions.

---

## 7. Windows containers

On Windows images, the default shell is `cmd`, and `SHELL` is how you switch to PowerShell. This was the original reason `SHELL` was added:

```dockerfile
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop';"]
RUN Get-Process
```

The rest of this series covers Linux containers.

---

## 8. When you do **not** need `SHELL`

| Situation | Better choice |
|-----------|---------------|
| You need a **single** bash command | `RUN ["bash", "-c", "..."]` for that one line |
| No pipes, no bash features | Leave the default |
| Complex scripts | Write a **script file**, `COPY` it, and `RUN ./script.sh` (with `set -euo pipefail` in the script) |
| You want the **final** container's shell to differ | Remember: `SHELL` also changes shell-form `CMD`/`ENTRYPOINT`. Use the exec form for those |

---

## 9. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `SHELL /bin/bash -c` (no brackets) | A parse error: it must be a **JSON list** | `SHELL ["/bin/bash", "-c"]` |
| Single quotes in the list | Not valid JSON | Double quotes |
| Forgetting `-c` | The shell treats the text as a file name | Include `-c` as the last item |
| `SHELL ["/bin/bash"]` on Alpine, with no bash installed | `exit code: 1` | Install bash first |
| Expecting `SHELL` to change the exec form | It does not | The exec form has no shell |
| Expecting `SHELL` to **install** the shell | It does not | `RUN apk add bash` / `apt-get install bash` |
| Pipes with no `pipefail` | A failing download passes silently | `SHELL ["/bin/bash","-o","pipefail","-c"]` |
| A `SHELL` far down the file | Earlier steps still use `/bin/sh` | Put it near the top |
| Changing the shell and forgetting that `CMD` shell form uses it | Different behaviour at run time | Use the exec form for `CMD` |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Shell** | A program that reads commands as text and runs them (`sh`, `bash`, `ash`) |
| **Shell form** | An instruction written as plain text, run through the shell |
| **`-c`** | "Read the command from the next argument" |
| **`pipefail`** | A shell option: a pipe fails if **any** command in it fails |
| **`dash`** | The small shell that is `/bin/sh` on Debian and Ubuntu |
| **Bashism** | A feature that only `bash` has |

---

## 11. Try it yourself

1. Write a Dockerfile with `RUN echo $0` before and after `SHELL ["/bin/bash","-c"]`. Compare the output.
2. Use `RUN echo {1..3}` before and after the switch on a Debian base. What is the difference?
3. Reproduce `RUN false | cat` with and without `SHELL ["/bin/bash","-o","pipefail","-c"]`. Which one stops the build?
4. Try `SHELL ["/bin/bash","-c"]` on Alpine, then fix it by installing bash.
5. Read `{{json .Config.Shell}}` from `docker image inspect` of your image.
6. Why does `SHELL` have no effect on `RUN ["echo","hi"]`? Answer in one sentence.
7. **Clean up:** remove your test images.

---

## 12. Quick recap

- `SHELL ["shell", "-c"]` changes what the **shell form** of `RUN`, `CMD` and `ENTRYPOINT` uses. The default is `["/bin/sh", "-c"]`.
- The most common use: **`SHELL ["/bin/bash", "-o", "pipefail", "-c"]`**, so a failing command in a pipe fails the build.
- It affects the **shell form only**, and only **later** instructions.
- The shell must **already exist** in the image. `SHELL` installs nothing.
- It is stored in the image (`.Config.Shell`). On Windows it switches `cmd` to PowerShell.

**Next page:** [31 `STOPSIGNAL`](31-STOPSIGNAL.md)
