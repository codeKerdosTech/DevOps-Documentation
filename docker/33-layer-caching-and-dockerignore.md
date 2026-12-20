# Layer caching and `.dockerignore`

> **Before this page:** you have read pages [15](15-how-an-image-is-built.md), [17](17-RUN.md) and [18](18-COPY.md).
>
> **By the end of this page** you can order a Dockerfile so that rebuilds take seconds, predict which steps will run again, and keep unwanted files and secrets out of the build.

---

## 1. The problem

You change **one line** of code, rebuild, and wait while every dependency is downloaded again. The build also sends your whole folder to Docker, including `.git`, `node_modules` and the `.env` file with your passwords.

---

## 2. How the cache decides

For each step, the builder asks: **have I run this exact step on this exact input before?**

| Instruction | Reused when |
|-------------|-------------|
| `RUN` | The command text (and build arguments it uses) is unchanged |
| `COPY`, `ADD` | The **contents** of the copied files are unchanged |
| Any step | Every step **before** it was also reused |

The last row matters most: **once one step is rebuilt, all steps after it are rebuilt too.**

`RUN` does not look at the outside world. `RUN apt-get update` stays cached even if the package server has newer packages.

---

## 3. A slow Dockerfile

**Input file** (`requirements.txt`):
```text
requests==2.32.3
```

**Input file** (`app.py`):
```python
print("version 1")
```

**Input file** (`Dockerfile`):
```dockerfile
FROM python:3.12-alpine
WORKDIR /app
COPY . .
RUN pip install --no-cache-dir -r requirements.txt
CMD ["python", "app.py"]
```

**Command:**
```bash
docker build --progress=plain -t docs-cache .
```
**Sample Output** (the install step):
```text
#8 [4/4] RUN pip install --no-cache-dir -r requirements.txt
#8 6.312 Collecting requests==2.32.3 (from -r requirements.txt (line 1))
...
#8 DONE 9.6s
```

Build again without changing anything:

**Sample Output:**
```text
#6 [3/4] COPY . .
#6 CACHED
#7 [2/4] WORKDIR /app
#7 CACHED
#8 [4/4] RUN pip install --no-cache-dir -r requirements.txt
#8 CACHED
```

Now change `version 1` to `version 2` in `app.py` and build:

**Sample Output:**
```text
#6 [2/4] WORKDIR /app
#6 CACHED
#7 [3/4] COPY . .
#7 DONE 0.1s
#8 [4/4] RUN pip install --no-cache-dir -r requirements.txt
#8 5.586 Collecting requests==2.32.3 (from -r requirements.txt (line 1))
...
#8 DONE 8.7s
```

`COPY . .` saw a changed file, so it ran again, and so did **everything after it**: the dependencies were installed again for a one-character change.

---

## 4. Fix the order

Copy the **dependency list first**, install, and copy the code **last**.

**Read the diagram.** The dashed boxes are rebuilt after a code change.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["FROM"] --> B["COPY<br/>requirements.txt"]
    B --> C["RUN<br/>pip install"]
    C --> D["COPY<br/>the code"]
    D --> E["CMD"]
    classDef cached fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef rebuilt fill:#FDEBD0,stroke:#B9770E,color:#000,stroke-dasharray:4
    class A,B,C cached
    class D,E rebuilt
```

**Input file** (`Dockerfile`):
```dockerfile
FROM python:3.12-alpine
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
CMD ["python", "app.py"]
```

Build once, change `app.py` again, and build:

**Sample Output:**
```text
#6 [2/5] WORKDIR /app
#6 CACHED
#7 [3/5] COPY requirements.txt .
#7 CACHED
#8 [4/5] RUN pip install --no-cache-dir -r requirements.txt
#8 CACHED
#9 [5/5] COPY . .
#9 DONE 0.1s
```

About nine seconds of installing is gone. **Put things that change rarely at the top, and things that change often at the bottom.**

| Language | Copy first | Then run |
|----------|------------|----------|
| Python | `requirements.txt` | `pip install -r requirements.txt` |
| Node.js | `package.json`, `package-lock.json` | `npm ci` |
| Go | `go.mod`, `go.sum` | `go mod download` |
| Java (Maven) | `pom.xml` | `mvn dependency:go-offline` |

---

## 5. The build context

The `.` at the end of `docker build` is the **build context**: the folder whose files the builder may use. Add some things a real project has:

```bash
mkdir -p .git node_modules
head -c 30000000 /dev/urandom > node_modules/big.bin
echo x > .git/HEAD
echo "API_KEY=abc123" > .env
```

**Command:**
```bash
docker build --progress=plain --no-cache -t docs-cache .
```
**Sample Output** (the context step):
```text
#6 [internal] load build context
#6 transferring context: 30.01MB 0.3s done
```

**Command:**
```bash
docker run --rm docs-cache ls -A /app
```
**Sample Output:**
```text
.env
.git
Dockerfile
app.py
node_modules
requirements.txt
```

`COPY . .` put **everything** into the image, including the secret in `.env`. Anyone who has the image can read it.

---

## 6. `.dockerignore`

A `.dockerignore` file, next to the Dockerfile at the top of the context, lists what to **leave out**.

**Input file** (`.dockerignore`):
```text
.git
.env
node_modules
**/__pycache__
*.log
Dockerfile
.dockerignore
```

**Command:**
```bash
docker build --progress=plain --no-cache -t docs-cache .
docker run --rm docs-cache ls -A /app
```
**Sample Output** (the context step, then the listing):
```text
#6 transferring context: 62B done
app.py
requirements.txt
```

From 30 MB to 62 bytes, and no secret.

| Pattern | Matches |
|---------|---------|
| `.env` | That name at the top of the context |
| `*.log` | `.log` files at the top only |
| `**/*.log` | `.log` files in any folder |
| `node_modules` | That folder and everything in it |
| `!keep.log` | **Exception**: include this file again |
| `# text` | A comment |

The patterns do **not** work exactly like `.gitignore`: without `**/`, a pattern matches only at the top level.

### The safe style: allow only what you need

**Input file** (`.dockerignore`):
```text
*
!app.py
!requirements.txt
```

Everything is excluded, then two files are allowed back. A new secret file in the folder can never slip in. The price is that you must add each new source file or folder here.

---

## 7. Controlling the cache

| You want | Use |
|----------|-----|
| Ignore the cache completely | `docker build --no-cache .` |
| Also fetch a newer base image | `docker build --pull .` |
| Delete stored build cache | `docker builder prune` |
| Keep a package download cache between builds | `RUN --mount=type=cache,...` (page [17](17-RUN.md)) |
| Share cache between CI runs | `--cache-to` and `--cache-from` (page [41](41-docker-in-ci-cd.md)) |

Because `RUN apt-get update` can stay cached for months, always join it to the install, so both are rebuilt together:

```dockerfile
RUN apt-get update && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*
```

---

## 8. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| `COPY . .` before installing dependencies | Reinstall on every change | Copy the dependency list first |
| `ARG` or `ENV` with a changing value near the top | Every later step that uses it is rebuilt | Declare it just before it is needed |
| No `.dockerignore` | Slow builds, secrets in images | Add one to every project |
| `.dockerignore` in a subfolder | It is ignored | Put it at the context root |
| Deleting a secret in a later `RUN` | It is still in an earlier layer | Never copy it (page [35](35-image-security-and-size.md)) |
| Using `--no-cache` every time | All the benefit is lost | Use it only when you need fresh results |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Cache hit** | A step reused from before |
| **Cache invalidation** | A change that forces a step to run again |
| **Build context** | The files offered to the builder |
| **`.dockerignore`** | The list of files left out of the context |

---

## 10. Try it yourself

1. Build the slow Dockerfile, change the code, and time the rebuild with `time docker build .`.
2. Reorder it and time it again.
3. Add a second package to `requirements.txt`. Which steps run?
4. Add `.dockerignore` and compare the `transferring context` line.
5. **Clean up:** `docker rmi docs-cache`.

---

## 11. Quick recap

- A changed step rebuilds **itself and everything after it**.
- Order the Dockerfile from **rarely changed** to **often changed**.
- Copy the dependency list, install, then copy the code.
- `.dockerignore` makes builds faster and keeps secrets out.

---

**Next page:** [34 Multi-stage builds](34-multi-stage-builds.md)
