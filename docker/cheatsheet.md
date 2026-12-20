# Docker cheat sheet

The commands you use most, on one page. Words in `CAPITALS` are yours to fill in.

---

## Containers

| Task | Command | Page |
|------|---------|------|
| Run in the background | `docker run -d --name NAME IMAGE` | [08](08-run-create-start.md) |
| Run a shell, remove on exit | `docker run --rm -it IMAGE sh` | [08](08-run-create-start.md) |
| Publish a port | `docker run -p HOST:CONTAINER IMAGE` | [11](11-ports-and-environment.md) |
| Set a variable | `docker run -e KEY=VALUE --env-file FILE IMAGE` | [11](11-ports-and-environment.md) |
| List running / all | `docker ps` / `docker ps -a` | [07](07-docker-run-and-lifecycle.md) |
| Stop, start, restart | `docker stop NAME` / `start` / `restart` | [07](07-docker-run-and-lifecycle.md) |
| Remove | `docker rm NAME` (`-f` if running) | [07](07-docker-run-and-lifecycle.md) |
| Limit resources | `docker run --memory 256m --cpus 1 IMAGE` | [42](42-troubleshooting.md) |

## Look inside

| Task | Command | Page |
|------|---------|------|
| Logs, follow | `docker logs -f --tail 100 NAME` | [09](09-look-inside-a-container.md) |
| Open a shell | `docker exec -it NAME sh` | [09](09-look-inside-a-container.md) |
| All details | `docker inspect NAME` | [09](09-look-inside-a-container.md) |
| Copy a file out | `docker cp NAME:/path ./path` | [09](09-look-inside-a-container.md) |
| Processes and usage | `docker top NAME` / `docker stats` | [09](09-look-inside-a-container.md) |
| Why did it stop? | `docker inspect -f '{{.State.ExitCode}} {{.State.OOMKilled}}' NAME` | [42](42-troubleshooting.md) |

## Images

| Task | Command | Page |
|------|---------|------|
| Download | `docker pull IMAGE:TAG` | [10](10-images.md) |
| List / remove | `docker images` / `docker rmi IMAGE` | [10](10-images.md) |
| To and from a file | `docker save -o FILE IMAGE` / `docker load -i FILE` | [10](10-images.md) |
| Name for a registry | `docker tag IMAGE REGISTRY/NAME:TAG` | [36](36-registries-and-tags.md) |
| Log in | `docker login REGISTRY -u USER --password-stdin` | [36](36-registries-and-tags.md) |
| Upload | `docker push REGISTRY/NAME:TAG` | [36](36-registries-and-tags.md) |

## Build

| Task | Command | Page |
|------|---------|------|
| Build | `docker build -t NAME:TAG .` | [15](15-how-an-image-is-built.md) |
| Another Dockerfile | `docker build -f FILE .` | [34](34-multi-stage-builds.md) |
| Full step output | `docker build --progress=plain .` | [33](33-layer-caching-and-dockerignore.md) |
| Fresh build | `docker build --no-cache --pull .` | [33](33-layer-caching-and-dockerignore.md) |
| Stop at a stage | `docker build --target STAGE .` | [34](34-multi-stage-builds.md) |
| Pass a secret | `docker build --secret id=ID,src=FILE .` | [35](35-image-security-and-size.md) |
| Several platforms | `docker buildx build --platform linux/amd64,linux/arm64 -t NAME --push .` | [41](41-docker-in-ci-cd.md) |
| See the layers | `docker history IMAGE` | [15](15-how-an-image-is-built.md) |

## Dockerfile instructions

| Instruction | Does |
|-------------|------|
| [`FROM`](16-FROM.md) | Chooses the base image |
| [`RUN`](17-RUN.md) | Runs a command while building |
| [`COPY`](18-COPY.md) / [`ADD`](19-ADD.md) | Puts files into the image |
| [`WORKDIR`](20-WORKDIR.md) | Sets the working folder |
| [`ENV`](21-ENV.md) / [`ARG`](22-ARG.md) | Run-time / build-time variables |
| [`EXPOSE`](23-EXPOSE.md) | Documents a port |
| [`USER`](24-USER.md) | Sets the user |
| [`CMD`](25-CMD.md) / [`ENTRYPOINT`](26-ENTRYPOINT.md) | What runs at start |
| [`HEALTHCHECK`](27-HEALTHCHECK.md) | Tests that the service works |
| [`VOLUME`](28-VOLUME.md) | Marks a data folder |
| [`LABEL`](29-LABEL.md) | Adds metadata |
| [`SHELL`](30-SHELL.md) | Changes the build shell |
| [`STOPSIGNAL`](31-STOPSIGNAL.md) | Sets the stop signal |
| [`ONBUILD`](32-ONBUILD.md) | Adds triggers for child builds |

## Volumes and networks

| Task | Command | Page |
|------|---------|------|
| Named volume | `docker run -v VOLUME:/path IMAGE` | [12](12-volumes-and-bind-mounts.md) |
| Bind mount, read-only | `docker run -v "$PWD:/path:ro" IMAGE` | [12](12-volumes-and-bind-mounts.md) |
| List volumes | `docker volume ls` | [12](12-volumes-and-bind-mounts.md) |
| Create a network | `docker network create NET` | [13](13-networking-basics.md) |
| Join it | `docker run --network NET --name NAME IMAGE` | [13](13-networking-basics.md) |

## Compose

| Task | Command | Page |
|------|---------|------|
| Check the file | `docker compose config` | [37](37-compose-basics.md) |
| Start / update | `docker compose up -d` (`--build`) | [37](37-compose-basics.md) |
| Status and logs | `docker compose ps` / `logs -f SERVICE` | [37](37-compose-basics.md) |
| Shell in a service | `docker compose exec SERVICE sh` | [37](37-compose-basics.md) |
| Remove, keep data | `docker compose down` | [37](37-compose-basics.md) |
| Remove, **delete data** | `docker compose down -v` | [38](38-compose-services-networks-volumes.md) |
| Optional services | `docker compose --profile NAME up -d` | [39](39-compose-env-health-order.md) |

## Disk space

| Task | Command | Page |
|------|---------|------|
| What uses space | `docker system df` | [14](14-cleaning-up.md) |
| Build cache | `docker builder prune` | [14](14-cleaning-up.md) |
| Unused images | `docker image prune` (`-a` for all unused) | [14](14-cleaning-up.md) |
| Stopped containers | `docker container prune` | [14](14-cleaning-up.md) |
| Unused volumes (**data loss**) | `docker volume prune` | [14](14-cleaning-up.md) |

## Exit codes

| Code | Meaning |
|------|---------|
| `125` | Docker could not run the container |
| `126` | Command cannot be executed |
| `127` | Command not found |
| `137` | Killed: check `OOMKilled` |
| `143` | Stopped by `SIGTERM` |

---

**Back to** [the series index](README.md)
