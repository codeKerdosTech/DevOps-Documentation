# Image security and size

> **Before this page:** you have read pages [24](24-USER.md) and [34](34-multi-stage-builds.md).
>
> **By the end of this page** you can choose a small base, keep secrets out of images, run containers with fewer privileges, and scan images for known problems.

---

## 1. The problem

An image is something you **give away**: to a registry, a server, a colleague. Whatever is inside goes with it. And if the program in it is broken into, what the attacker can do depends on **what you left available**.

**Read the diagram.** Each layer of defence covers a different moment.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Base image<br/>small and current"] --> B["Build<br/>no secrets in layers"]
    B --> C["Scan<br/>known problems"]
    C --> D["Run<br/>least privilege"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    class A,B,C,D a
```

---

## 2. Start small

**Command:**
```bash
docker pull python:3.12
docker pull python:3.12-slim
docker pull python:3.12-alpine
docker images python
```
**Sample Output** (sizes change over time):
```text
REPOSITORY   TAG           IMAGE ID       CREATED        SIZE
python       3.12          19cb58cb8489   35 hours ago   1.11GB
python       3.12-slim     723f5e668f12   37 hours ago   120MB
python       3.12-alpine   89566be19601   4 days ago     49MB
```

Less software means fewer downloads and fewer things that can have a flaw. `slim` is a safe default. `alpine` is smaller, but uses the `musl` C library, so some packages must be compiled and may behave differently.

---

## 3. Secrets stay in layers

**Input file** (`token.txt`):
```text
s3cr3t-token-value
```

**Input file** (`Dockerfile.bad`):
```dockerfile
FROM alpine:3.20
COPY token.txt /tmp/token.txt
RUN cat /tmp/token.txt > /dev/null && rm /tmp/token.txt
ARG API_TOKEN
RUN echo "using token"
```

**Command:**
```bash
docker build -f Dockerfile.bad --build-arg API_TOKEN=abc123 -t docs-leak .
docker run --rm docs-leak ls /tmp
```

The listing is **empty**: the file looks deleted. Now look at the history:

**Command:**
```bash
docker history --no-trunc --format '{{.CreatedBy}}' docs-leak | head -5
```
**Sample Output:**
```text
RUN |1 API_TOKEN=abc123 /bin/sh -c echo "using token" # buildkit
ARG API_TOKEN=abc123
RUN /bin/sh -c cat /tmp/token.txt > /dev/null && rm /tmp/token.txt # buildkit
COPY token.txt /tmp/token.txt # buildkit
CMD ["/bin/sh"]
```

The **build argument is in plain text**. The file is recoverable too, because the `COPY` layer still holds it:

**Command:**
```bash
docker save docs-leak -o leak.tar && mkdir x && tar -xf leak.tar -C x
for l in x/blobs/sha256/*; do
  tar -tf $l 2>/dev/null | grep -qx tmp/token.txt && tar -xOf $l tmp/token.txt
done
```
**Sample Output:**
```text
s3cr3t-token-value
```

A later `rm` only **hides** a file. If a secret has ever been in a pushed image, **replace the secret**.

---

## 4. Use build secrets

**Input file** (`Dockerfile`):
```dockerfile
FROM alpine:3.20
RUN --mount=type=secret,id=token sh -c 'echo "token length: $(wc -c < /run/secrets/token)"'
RUN ls /run/secrets 2>/dev/null || echo "no secret left in the image"
RUN addgroup -S app && adduser -S -G app -u 10001 app
USER app
CMD ["id"]
```

**Command:**
```bash
docker build --progress=plain --no-cache --secret id=token,src=token.txt -t docs-safe .
```
**Sample Output** (selected lines):
```text
#5 0.357 token length: 19
#6 0.373 no secret left in the image
```

The secret exists **only while that one `RUN` executes**. It is not written to a layer or the history. Do not `echo` it or copy it to a file yourself.

For private Git repositories, use `RUN --mount=type=ssh` with `docker build --ssh default`.

---

## 5. Do not run as root

**Command:**
```bash
docker run --rm alpine:3.20 id
docker run --rm docs-safe
```
**Sample Output:**
```text
uid=0(root) gid=0(root) groups=0(root),1(bin),2(daemon),3(sys),4(adm),6(disk),10(wheel),11(floppy),20(dialout),26(tape),27(video)
uid=10001(app) gid=101(app) groups=101(app)
```

The default is **root**. Page [24](24-USER.md) covers file ownership.

---

## 6. Take away more at run time

### A read-only file system

**Command:**
```bash
docker run --rm --read-only alpine:3.20 touch /x
docker run --rm --read-only --tmpfs /tmp alpine:3.20 sh -c 'touch /tmp/ok && echo wrote /tmp/ok'
```
**Sample Output:**
```text
touch: /x: Read-only file system
wrote /tmp/ok
```

An attacker cannot change the program. Give it writable places only where needed, with `--tmpfs` or a volume.

### Drop capabilities

Linux splits root's powers into **capabilities**. Containers get some of them by default.

**Command:**
```bash
docker run --rm alpine:3.20 grep CapEff /proc/self/status
docker run --rm --cap-drop ALL alpine:3.20 grep CapEff /proc/self/status
docker run --rm --cap-drop ALL alpine:3.20 chown nobody /etc/hostname
```
**Sample Output:**
```text
CapEff:	00000000a80425fb
CapEff:	0000000000000000
chown: /etc/hostname: Operation not permitted
```

Drop all and add back only what is needed, such as `--cap-add NET_BIND_SERVICE`.

### No new privileges

**Command:**
```bash
docker run --rm --security-opt no-new-privileges alpine:3.20 grep NoNewPrivs /proc/self/status
```
**Sample Output:**
```text
NoNewPrivs:	1
```

This stops programs inside from gaining more rights through `setuid` files.

### Never do these

| Option | Why it is dangerous |
|--------|---------------------|
| `--privileged` | Gives almost full control of the host |
| `-v /var/run/docker.sock:...` | Whoever uses the socket controls the host |
| `-v /:/host` | The whole host disk is open |

---

## 7. Scan for known problems

A scanner compares the packages in your image with lists of published vulnerabilities (**CVEs**). These are **reference commands**; their output is not shown because no scanner was installed for this page.

```bash
trivy image docs-safe
trivy image --severity HIGH,CRITICAL --exit-code 1 docs-safe   # fail a pipeline
docker scout cves docs-safe
hadolint Dockerfile                                            # checks the Dockerfile itself
```

A clean scan is **not proof of safety**: it finds only what is already known. Rebuild and rescan regularly, because new problems appear in old images. `docker build --pull` picks up a patched base.

---

## 8. A checklist

| Do | How |
|----|-----|
| Trusted, small base image | Official images, `slim` or distroless |
| Pin what you use | A version tag or digest (page [36](36-registries-and-tags.md)) |
| Ship only what runs | Multi-stage build |
| Keep the context clean | `.dockerignore` |
| No secrets in images | `--mount=type=secret`; give run-time secrets at run time |
| Non-root user | `USER` |
| Less power | `--read-only`, `--cap-drop ALL`, `no-new-privileges` |
| Limit resources | `--memory`, `--cpus`, `--pids-limit` |
| Scan and rebuild | In CI, on a schedule |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Attack surface** | Everything an attacker could try to use |
| **Least privilege** | Give only the rights that are needed |
| **Capability** | One of root's separate powers |
| **CVE** | A public identifier for a known vulnerability |

---

## 10. Try it yourself

1. Build `docs-leak` and recover the secret yourself.
2. Fix it with `--mount=type=secret` and check `docker history`.
3. Run `nginx:alpine` with `--read-only`. Which folders does it need to write to?
4. Scan two tags of one image and compare.
5. **Clean up:** `docker rmi docs-leak docs-safe` and delete `leak.tar` and the `x` folder.

---

## 11. Quick recap

- Small images have less that can go wrong.
- Deleting a file in a later layer **does not remove it**.
- `ARG` and `ENV` are **not** for secrets.
- Run as non-root, with few capabilities.
- Scan often and rebuild often.

---

**Next page:** [36 Registries and tags](36-registries-and-tags.md)
