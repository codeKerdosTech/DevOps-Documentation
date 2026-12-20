# Docker: From "Why Containers?" to Docker Compose

A beginner-friendly series that starts with the problem containers solve, explains how Docker appeared and how it fits with other tools, then teaches Docker commands, builds images with a Dockerfile (**one page per instruction**) and ends with Docker Compose.

You only need to be comfortable with a terminal, `cd` and `ls`. You do **not** need to know anything about containers.

Read the pages **in number order**. Each one builds on the last.

> **Status:** All five parts are written: pages 01 to 42 and the [cheat sheet](cheatsheet.md).

---

## How every page works

1. **A problem** you will actually meet.
2. **A diagram** that makes the idea clear on its own. Diagrams are there to teach, not to decorate.
3. **Hands-on steps** with the command and its output.
4. **Common mistakes** and how to fix them.
5. **Words to remember, exercises and a quick recap.**

---

## The path

The series has five parts. Each box says what you can do after finishing it.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Part 1<br/>Why containers"] --> B["Part 2<br/>Run containers"]
    B --> C["Part 3<br/>Build images"]
    C --> D["Part 4<br/>Compose"]
    D --> E["Part 5<br/>Real projects"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class A,B,C,D,E info
```

The order is deliberate:

- **Concepts before commands.** You learn what a container is before you type `docker run`.
- **Running before building.** You use images made by others, then make your own.
- **Dockerfile before Compose.** Compose starts several containers, so you need to know how one container is built and run first.

---

### Part 1: Why containers (no commands yet)

| # | Page | You learn |
|---|------|-----------|
| 01 | [The problem before containers](01-the-problem-before-containers.md) | "Works on my machine", drift, dependency conflicts, why VMs were not enough |
| 02 | [From virtual machines to containers](02-virtual-machines-to-containers.md) | What a container is, containers vs VMs, how isolation works |
| 03 | [How Docker came into the picture](03-how-docker-came-into-the-picture.md) | chroot, LXC, dotCloud, Docker in 2013, why it spread |
| 04 | [The container tool landscape](04-the-container-tool-landscape.md) | Docker, containerd, CRI-O, Podman, Buildah, Kaniko: engine vs runtime vs builder |
| 05 | [OCI and portable images](05-oci-and-portable-images.md) | Image, runtime and distribution specs. Why one image runs on many tools |

### Part 2: Run containers with Docker

| # | Page | You learn |
|---|------|-----------|
| 06 | [Install and verify](06-install-and-verify.md) | Docker Engine, Docker Desktop, WSL2, `docker version` |
| 07 | [`docker run` and the lifecycle](07-docker-run-and-lifecycle.md) | `run`, `ps`, `stop`, `rm`, container states |
| 08 | [`run`, `create`, `start`](08-run-create-start.md) | The difference between them, `-d`, `-it`, `--rm`, `--name` |
| 09 | [Look inside a container](09-look-inside-a-container.md) | `exec`, `logs`, `inspect`, `cp`, `top`, `stats` |
| 10 | [Images](10-images.md) | `pull`, `images`, tags, `rmi`, `save`, `load`. The same image with Podman and containerd |
| 11 | [Ports and environment variables](11-ports-and-environment.md) | `-p`, `-e`, `--env-file` |
| 12 | [Volumes and bind mounts](12-volumes-and-bind-mounts.md) | Keeping data after a container is removed |
| 13 | [Networking basics](13-networking-basics.md) | Bridge network, container names as hostnames |
| 14 | [Cleaning up](14-cleaning-up.md) | `prune`, `system df`, finding what uses the disk |

### Part 3: Build images

One page for **each** Dockerfile instruction. The file names use the instruction in capital letters, as you write it in a Dockerfile.

| # | Page | You learn |
|---|------|-----------|
| 15 | [How an image is built](15-how-an-image-is-built.md) | Dockerfile, layers, build context, cache, `docker build`, `docker history` |
| 16 | [`FROM`](16-FROM.md) | Choosing a base image, `scratch`, stages, `ARG` before `FROM` |
| 17 | [`RUN`](17-RUN.md) | Shell and exec form, layer size, chaining, heredocs, cache mounts, failed builds |
| 18 | [`COPY`](18-COPY.md) | Where files land, `--chown`, `--chmod`, `--from`, cache order |
| 19 | [`ADD`](19-ADD.md) | Archives, URLs, `--checksum`, Git, and why `COPY` is usually better |
| 20 | [`WORKDIR`](20-WORKDIR.md) | The working directory, why `RUN cd` fails, ownership with `USER` |
| 21 | [`ENV`](21-ENV.md) | Default environment variables, `PATH`, expansion, no secrets |
| 22 | [`ARG`](22-ARG.md) | Build-time variables, scope, predefined args, cache, secrets warning |
| 23 | [`EXPOSE`](23-EXPOSE.md) | Documentation only, `-P`, bind address |
| 24 | [`USER`](24-USER.md) | Running as non-root, file ownership, bind-mount IDs |
| 25 | [`CMD`](25-CMD.md) | Exec vs shell form, overriding, PID 1 and signals |
| 26 | [`ENTRYPOINT`](26-ENTRYPOINT.md) | Tool images, `CMD` together, wrapper scripts with `exec` |
| 27 | [`HEALTHCHECK`](27-HEALTHCHECK.md) | Health states, options, reading the log, what Docker does not do |
| 28 | [`VOLUME`](28-VOLUME.md) | Anonymous volumes, initialization, the build-time trap |
| 29 | [`LABEL`](29-LABEL.md) | Metadata, OCI keys, filtering, inheritance |
| 30 | [`SHELL`](30-SHELL.md) | Changing the shell, `pipefail` |
| 31 | [`STOPSIGNAL`](31-STOPSIGNAL.md) | Which signal `docker stop` sends, grace period |
| 32 | [`ONBUILD`](32-ONBUILD.md) | Triggers for child builds, and why they fell out of fashion |
| 33 | [Layer caching and `.dockerignore`](33-layer-caching-and-dockerignore.md) | Faster builds, smaller context |
| 34 | [Multi-stage builds](34-multi-stage-builds.md) | Small production images |
| 35 | [Image security and size](35-image-security-and-size.md) | Non-root, slim bases, secrets, scanning |
| 36 | [Registries and tags](36-registries-and-tags.md) | `tag`, `push`, `login`, tagging strategy |

### Part 4: Docker Compose

| # | Page | You learn |
|---|------|-----------|
| 37 | [Compose basics](37-compose-basics.md) | `compose.yaml`, `up`, `down`, `ps`, `logs` |
| 38 | [Services, networks and volumes](38-compose-services-networks-volumes.md) | Describing a whole application |
| 39 | [Environment, healthchecks and startup order](39-compose-env-health-order.md) | `.env`, `depends_on`, profiles |
| 40 | [A multi-container project](40-compose-project.md) | Web, API, database and cache together |

### Part 5: Docker in real projects

| # | Page | You learn |
|---|------|-----------|
| 41 | [Docker in CI/CD](41-docker-in-ci-cd.md) | Building and pushing in a pipeline, `buildx`, multi-platform images |
| 42 | [Troubleshooting](42-troubleshooting.md) | Exit codes, `OOMKilled`, port conflicts, full disks |
|  | [Cheat sheet](cheatsheet.md) | One page of the commands you use most |

---

## Before you start

| Topic | Where |
|-------|-------|
| Terminal, shell and bash | [Linux fundamentals 03](../linux/fundamentals/03-terminal-shell-bash.md) |
| Paths | [Linux fundamentals 05](../linux/fundamentals/05-paths.md) |
| Editing a file | [nano](../linux/editors/nano.md) or [vim](../linux/editors/vim.md) |

Parts 2 to 5 need a working Docker installation. Page 06 shows how to set it up. **Part 1 needs no installation.**

Practise in a **new empty folder** for each page. Never practise on a machine where you cannot afford to lose containers or images.

---

## Conventions

| You see | It means |
|---------|----------|
| **Input file** (`name`) | The contents a file must have at that point |
| **Command** | What you type |
| **Sample Output** | What you should see |
| An unlabelled code block | Setup, clean-up, or a reference example |
| A diagram with a "Read the diagram" line | The line tells you where to start and what to notice |

**Container IDs, image IDs, dates and sizes will differ on your machine.** Where a command needs an ID, use **your** ID.
