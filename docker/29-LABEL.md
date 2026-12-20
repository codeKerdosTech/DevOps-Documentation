# `LABEL`

> **Before this page:** you have read page [28](28-VOLUME.md). Page [14](14-cleaning-up.md) used `--label` to mark test objects.
>
> **By the end of this page** you can attach metadata to an image, follow the standard label names, read and filter by labels, explain how labels are inherited, and say why `MAINTAINER` is obsolete.

---

## 1. What `LABEL` does

`LABEL` attaches **key-value metadata** to an image. It changes nothing about how the container runs. It tells people and tools **about** the image: which version, who owns it, where the source code is, what it is for.

```dockerfile
LABEL key="value"
LABEL key1="value1" key2="value2"
```

A label is a **fact written on the image**, like the label on a food package: ingredients, date, producer.

---

## 2. A first example

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
LABEL version="1.4.2" \
      description="Billing service" \
      org.opencontainers.image.source="https://github.com/example/billing" \
      org.opencontainers.image.licenses="MIT"
LABEL team=payments
```

**Command:**
```bash
docker build -q -t docs-lab1 . > /dev/null
docker image inspect docs-lab1 -f '{{json .Config.Labels}}'
```
**Sample Output** (one label per line here, for reading):
```text
{"description":"Billing service",
"org.opencontainers.image.licenses":"MIT",
"org.opencontainers.image.source":"https://github.com/example/billing",
"team":"payments",
"version":"1.4.2"}
```

Read a single label:

**Command:**
```bash
docker image inspect docs-lab1 -f '{{index .Config.Labels "team"}}'
```
**Sample Output:**
```text
payments
```

Like `ENV`, `LABEL` adds **no layer** and **no size**:

**Command:**
```bash
docker history docs-lab1 --format '{{.Size}} {{.CreatedBy}}' | head -2 | cut -c1-60
```
**Sample Output:**
```text
0B LABEL team=payments
0B LABEL version=1.4.2 description=Billing serv…
```

---

## 3. Syntax and quoting

| Rule | Example |
|------|---------|
| `key=value`, **no spaces around `=`** | `LABEL team=payments` |
| Quote values that contain spaces | `LABEL description="Billing service"` |
| Several labels in **one** instruction | `LABEL a="1" b="2"` |
| Continue a line with `\` | As in the example above |
| Variables are expanded | `LABEL version=$APP_VERSION` (with `ARG` or `ENV`) |
| Keys are **case-sensitive** | `Team` and `team` differ |

Prefer **one `LABEL` instruction with several labels** over many separate ones. Each `LABEL` instruction adds an entry to the image history, and more lines clutter it. (Unlike `RUN`, it does not add layers, so this is about tidiness, not size.)

---

## 4. Standard keys: the OCI annotations

Making up your own key names (`owner`, `ver`, `desc`) works, but **no tool understands them**. The OCI (page 05) defined a set of **standard keys**, which registries, scanners and dashboards recognise.

| Key | Meaning | Example |
|-----|---------|---------|
| `org.opencontainers.image.title` | Human-readable name | `Billing Service` |
| `org.opencontainers.image.description` | Short description | `Handles invoices` |
| `org.opencontainers.image.version` | Version of the software | `1.4.2` |
| `org.opencontainers.image.created` | Build date, RFC 3339 | `2026-12-16T10:00:00Z` |
| `org.opencontainers.image.revision` | Source control commit | `9f2c1ab` |
| `org.opencontainers.image.source` | URL of the source code | `https://github.com/org/repo` |
| `org.opencontainers.image.url` | URL of more information | `https://example.com/billing` |
| `org.opencontainers.image.documentation` | URL of the documentation | |
| `org.opencontainers.image.authors` | Contact for the image | `platform-team@example.com` |
| `org.opencontainers.image.vendor` | Who distributes it | `Example Corp` |
| `org.opencontainers.image.licenses` | SPDX licence expression | `MIT` |
| `org.opencontainers.image.base.name` | The base image used | `docker.io/library/alpine:3.20` |

Several are best filled **by the build**, not typed into the Dockerfile, using `ARG`:

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
ARG VERSION=dev
ARG GIT_COMMIT=unknown
ARG BUILD_DATE=unknown
LABEL org.opencontainers.image.version=$VERSION \
      org.opencontainers.image.revision=$GIT_COMMIT \
      org.opencontainers.image.created=$BUILD_DATE
```

**Command** (typical in a CI job):
```bash
docker build \
  --build-arg VERSION=1.4.2 \
  --build-arg GIT_COMMIT=$(git rev-parse --short HEAD) \
  --build-arg BUILD_DATE=$(date -u +%Y-%m-%dT%H:%M:%SZ) \
  -t billing:1.4.2 .
```

Now anyone holding the image can answer **"which commit is this?"**, a vital question during an incident. (Registries such as GitHub's `ghcr.io` also use `org.opencontainers.image.source` to link the image to its repository.)

> Reverse-DNS names (`com.example.team`) are the convention for **your own** keys, so they never clash with others.

---

## 5. Labels from the command line

You can add labels at **build** time, and to **containers** at run time.

**Build time:**

**Command:**
```bash
docker build -q --label build.id=ci-4711 -t docs-lab3 . > /dev/null
docker image inspect docs-lab3 -f '{{index .Config.Labels "build.id"}}'
```
**Sample Output:**
```text
ci-4711
```

**Run time:** labels on a **container** are separate from the image's labels:

**Command:**
```bash
docker run -d --name l1 --label env=test --label app=billing alpine:3.20 sleep 30
docker ps --filter label=env=test --format '{{.Names}} {{.Labels}}'
```
**Sample Output:**
```text
l1 app=billing,env=test
```

Container labels are widely used to **tell tools what to do**. For example, reverse proxies such as Traefik read labels like `traefik.http.routers.app.rule=Host("example.com")` to configure routing automatically. Docker Compose adds labels such as `com.docker.compose.project` so it can find "its" containers.

---

## 6. Filtering by labels

Because labels are searchable, they are a clean way to **select** objects. Page 14 used this for safe cleaning.

**Command:**
```bash
docker images --filter label=team=payments --format '{{.Repository}}:{{.Tag}}'
docker images --filter label=team=nobody --format '{{.Repository}}:{{.Tag}}' | wc -l
```
**Sample Output:**
```text
docs-lab1:latest
0
```

The filter forms:

| Filter | Meaning |
|--------|---------|
| `--filter label=team` | Has a `team` label, whatever its value |
| `--filter label=team=payments` | `team` equals `payments` |

These work with `docker images`, `docker ps`, `docker volume ls`, `docker network ls` and the `prune` commands.

---

## 7. Inheritance: labels from the base image

An image **inherits all labels of its base image**. A label with the **same key** in your Dockerfile **overrides** it. New keys are **added**.

**Input file** (`Dockerfile`):
```dockerfile
FROM docs-lab1
LABEL version="2.0.0" extra="added in child"
```

**Command:**
```bash
docker build -q -t docs-lab2 . > /dev/null
docker image inspect docs-lab2 -f 'version={{index .Config.Labels "version"}} team={{index .Config.Labels "team"}} extra={{index .Config.Labels "extra"}}'
```
**Sample Output:**
```text
version=2.0.0 team=payments extra=added in child
```

| Key | Where it came from |
|-----|--------------------|
| `version` | **Overridden** by the child (`2.0.0`) |
| `team` | **Inherited** from the base (`payments`) |
| `extra` | **New** in the child |

**Read the diagram:** the child image starts with the base's labels, then applies its own on top.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    B["Base image<br/>version 1.4.2<br/>team payments"] --> M["Merge"]
    C["Child LABEL<br/>version 2.0.0<br/>extra added"] --> M
    M --> R["Child image<br/>version 2.0.0<br/>team payments<br/>extra added"]
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef r fill:#D5F5E3,stroke:#1E8449,color:#000
    class B b
    class C c
    class M,R r
```

This explains why an image built `FROM` an official base often carries the base's `org.opencontainers.image.*` labels. If they are wrong for **your** image (a wrong `source` URL, an old `version`), **override** them.

---

## 8. `MAINTAINER` is obsolete

Older Dockerfiles have:

```dockerfile
MAINTAINER Asha Ops <asha@example.com>
```

`MAINTAINER` is **deprecated**. Use a label instead:

```dockerfile
LABEL org.opencontainers.image.authors="Asha Ops <asha@example.com>"
```

---

## 9. What labels are good for

| Use | Example |
|-----|---------|
| **Traceability** | `revision`, `version`, `created`: which build is this? |
| **Ownership** | `team`, `authors`: who do I call at 3 a.m.? |
| **Automation** | Scripts select images by label (`--filter label=...`), for cleanup or promotion |
| **Tool configuration** | Traefik, Prometheus service discovery, log collectors read container labels |
| **Compliance** | Licence and source labels for audits |
| **Scanner links** | Vulnerability scanners and registries use `source` and `base.name` |

---

## 10. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Spaces around `=` (`LABEL team = payments`) | A parse error or wrong key | `LABEL team=payments` |
| An unquoted value with spaces | The words after the first space are misread | Quote the value |
| Many separate `LABEL` lines | A long history list | One `LABEL` with `\` line breaks |
| Invented key names | No tool understands them | Use `org.opencontainers.image.*` and reverse-DNS names |
| A hard-coded `created` or `revision` | They go stale | Fill them in with `--build-arg` |
| Putting **secrets** in labels | They are visible to anyone with the image | Never |
| Labels that are **too large** | Slow to read, and some tools reject them | Keep values short |
| Relying on an **inherited** label being correct | It describes the base, not your image | Override |
| Using `MAINTAINER` | Deprecated | Use the `authors` label |

---

## 11. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Label** | A key-value note attached to an image, container, volume or network |
| **Metadata** | Data about data. Here, information about the image |
| **OCI annotation keys** | The standard `org.opencontainers.image.*` label names |
| **Reverse-DNS naming** | Keys such as `com.example.team`, to avoid clashes |
| **Traceability** | Being able to tell exactly which source and build made an image |

---

## 12. Try it yourself

1. Write a Dockerfile with three labels, including `org.opencontainers.image.source`. Read them with `docker image inspect`.
2. Build the same Dockerfile with `--label build.id=1`. Read it back.
3. Use `--build-arg` and `ARG` to fill `org.opencontainers.image.version` from the command line.
4. Filter your images with `docker images --filter label=KEY=VALUE`.
5. Build a child image `FROM` your first one, override one label and add another. Compare the three labels.
6. Start a container with `--label env=test`, and list it with `docker ps --filter label=env=test`.
7. Replace a `MAINTAINER` line with the correct label.
8. **Clean up:** remove your test containers and images.

---

## 13. Quick recap

- `LABEL key=value` attaches **metadata** to an image. It adds no layer and no size.
- Use the standard **`org.opencontainers.image.*`** keys, plus **reverse-DNS** names for your own.
- Fill `version`, `revision` and `created` from the **build**, with `--build-arg`.
- Read with `docker image inspect`, and **select** with `--filter label=`.
- Labels are **inherited** from the base image. The same key in your Dockerfile **overrides** it.
- `MAINTAINER` is obsolete: use the `authors` label.

**Next page:** [30 `SHELL`](30-SHELL.md)
