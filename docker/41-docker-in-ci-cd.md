# Docker in CI/CD

> **Before this page:** you have read pages [34](34-multi-stage-builds.md) and [36](36-registries-and-tags.md).
>
> **By the end of this page** you can use `buildx` to build an image for several CPU types, share the build cache between pipeline runs, and write a simple pipeline that builds and pushes.

---

## 1. The problem

"It was built on a colleague's laptop" is not a release process. A **pipeline** builds every image the same way, from the code in Git, and pushes it to a registry. Two new problems appear:

- Your servers may have **different CPUs** (Intel/AMD `amd64` and ARM `arm64`).
- A CI runner usually starts **empty**, so every build is slow.

**Read the diagram.** Build once, then every environment pulls the **same** image.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["git push"] --> B["CI: build,<br/>test, scan"]
    B --> D["Push to<br/>registry"]
    D --> E["Staging<br/>pulls"]
    E --> F["Production<br/>pulls the<br/>same digest"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B a
    class D,E,F b
```

---

## 2. `buildx`

`docker buildx` is the extended build command. A **builder** is the program that does the work. The default one builds for your own machine; a `docker-container` builder runs BuildKit in a container and can do more.

The files used on this page:

**Input file** (`go.mod`):
```text
module docs/hello

go 1.23
```

**Input file** (`main.go`):
```go
package main

import (
	"fmt"
	"runtime"
)

func main() {
	fmt.Printf("hello from %s/%s\n", runtime.GOOS, runtime.GOARCH)
}
```

**Input file** (`Dockerfile`):
```dockerfile
FROM --platform=$BUILDPLATFORM golang:1.23-alpine AS build
ARG TARGETOS TARGETARCH
WORKDIR /src
COPY . .
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -o /out/hello .

FROM scratch
COPY --from=build /out/hello /hello
ENTRYPOINT ["/hello"]
```

| Name | Meaning |
|------|---------|
| `BUILDPLATFORM` | The CPU of the machine **doing** the build |
| `TARGETOS`, `TARGETARCH` | The system the image is **for** |

The compiler runs on your CPU and **cross-compiles** for the target, so no emulation is needed.

### A registry to push to

For practice, run one locally (page [36](36-registries-and-tags.md)):

```bash
docker run -d --name docs-registry41 -p 127.0.0.1:5001:5000 registry:2
```

**Input file** (`buildkitd.toml`, allows plain HTTP for this practice registry only):
```toml
[registry."localhost:5001"]
  http = true
```

**Command:**
```bash
docker buildx create --name docs-builder --driver docker-container \
  --driver-opt network=host --config buildkitd.toml
```
**Sample Output:**
```text
docs-builder
```

---

## 3. One tag, two CPU types

**Command:**
```bash
docker buildx build --builder docs-builder --platform linux/amd64,linux/arm64 \
  -t localhost:5001/docs/hello:1.0.0 --push .
```
**Sample Output** (selected lines):
```text
#9 [linux/amd64 build 4/4] RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -o /out/hello .
#10 [linux/amd64->arm64 build 4/4] RUN CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -o /out/hello .
#13 exporting manifest list sha256:9eb2d01a81bc856654f67753dc15b754c12fb10d90b5e47346fb4a7534790513
#13 pushing manifest for localhost:5001/docs/hello:1.0.0@sha256:9eb2d01a81bc856654f67753dc15b754c12fb10d90b5e47346fb4a7534790513
```

**Command:**
```bash
docker buildx imagetools inspect localhost:5001/docs/hello:1.0.0
```
**Sample Output** (shortened):
```text
Name:      localhost:5001/docs/hello:1.0.0
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:9eb2d01a81bc856654f67753dc15b754c12fb10d90b5e47346fb4a7534790513

Manifests:
  Name:        localhost:5001/docs/hello:1.0.0@sha256:42762be1...
  Platform:    linux/amd64

  Name:        localhost:5001/docs/hello:1.0.0@sha256:22ef7ba7...
  Platform:    linux/arm64

  Name:        localhost:5001/docs/hello:1.0.0@sha256:854be17a...
  Platform:    unknown/unknown
  ...
```

The tag points to an **image index**: a list with one image per platform (page [05](05-oci-and-portable-images.md)). The `unknown/unknown` entries are **attestations**, records about how the image was built.

**Command:**
```bash
docker run --rm localhost:5001/docs/hello:1.0.0
```
**Sample Output** (last line; on an ARM machine it ends in `arm64`):
```text
hello from linux/amd64
```

If your Dockerfile must **run** target programs during the build (for example `apk add` for ARM on an Intel machine), you need emulation (QEMU) or a native ARM runner. Emulation works but is **slow**.

---

## 4. Sharing the cache between runs

**Command:**
```bash
docker buildx build --builder docs-builder \
  --cache-to type=local,dest=./cache,mode=max --load -t docs-ci .
```

`--load` puts the result into your local images. `mode=max` saves the layers of **all stages**, not only the final one.

To imitate a fresh runner, empty the builder's cache, then build using the saved one:

**Command:**
```bash
docker buildx prune --builder docs-builder -af
docker buildx build --builder docs-builder \
  --cache-from type=local,src=./cache --load -t docs-ci .
```
**Sample Output** (selected lines):
```text
#4 importing cache manifest from local:10078033756905023258
#7 CACHED
#10 CACHED
```

The `prune` removed everything, yet the steps were still **CACHED**.

| Cache type | Where it is kept | Good for |
|------------|------------------|----------|
| `type=gha` | GitHub Actions cache | GitHub pipelines |
| `type=registry,ref=...` | A registry | Any CI system |
| `type=local` | A folder | Runners with a persistent disk, and learning |
| `type=inline` | Inside the image | Simple setups; final stage only |

---

## 5. A GitHub Actions pipeline

This is a **reference example**; it was not run for this page. Check the current major versions of the actions before using it.

```yaml
name: image
on:
  push:
    branches: [main]
    tags: ["v*"]
  pull_request:

jobs:
  build:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: write
    steps:
      - uses: actions/checkout@v4
      - uses: docker/setup-buildx-action@v3
      - uses: docker/login-action@v3
        if: github.event_name != 'pull_request'
        with:
          registry: ghcr.io
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}
      - id: meta
        uses: docker/metadata-action@v5
        with:
          images: ghcr.io/${{ github.repository }}
          tags: |
            type=sha
            type=semver,pattern={{version}}
            type=ref,event=branch
      - uses: docker/build-push-action@v6
        with:
          context: .
          platforms: linux/amd64,linux/arm64
          push: ${{ github.event_name != 'pull_request' }}
          tags: ${{ steps.meta.outputs.tags }}
          cache-from: type=gha
          cache-to: type=gha,mode=max
```

Pull requests **build** but do not **push**, so untrusted changes cannot publish images.

## 6. A GitLab CI job

Also a **reference example**.

```yaml
build:
  image: docker:28
  services:
    - docker:28-dind
  script:
    - echo "$CI_REGISTRY_PASSWORD" | docker login "$CI_REGISTRY" -u "$CI_REGISTRY_USER" --password-stdin
    - docker build -t "$CI_REGISTRY_IMAGE:$CI_COMMIT_SHORT_SHA" .
    - docker push "$CI_REGISTRY_IMAGE:$CI_COMMIT_SHORT_SHA"
```

`dind` means "Docker in Docker", and needs a **privileged** runner. Privileged containers have almost full control of the host, so use dedicated runners. Daemonless builders such as BuildKit rootless or Buildah avoid this (page [04](04-the-container-tool-landscape.md)).

---

## 7. Pipeline rules that prevent trouble

| Rule | Why |
|------|-----|
| Tag with the **Git commit** | You can always find the source of a running image |
| Deploy by **digest** | What was tested is exactly what runs |
| **Never rebuild** for production | A rebuild can pull different dependencies |
| Log in with `--password-stdin` | Passwords stay out of the process list and history |
| Pass build secrets with `--secret` | `ARG` values are stored in the image (page [35](35-image-security-and-size.md)) |
| **Scan** before pushing | Stop known problems early |
| Run tests as a build **stage** | A failing test stops the build (page [34](34-multi-stage-builds.md)) |

---

## 8. Clean up

```bash
docker buildx rm docs-builder
docker rm -f -v docs-registry41
docker rmi docs-ci localhost:5001/docs/hello:1.0.0
```

---

## 9. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Multi-platform with `--load` on the classic image store | An error: it cannot hold an index | Use `--push` |
| Forgetting `--push` or `--load` with a container builder | The result stays in the build cache | Add one of them |
| Pushing only `latest` | Nobody knows what is running | Add version or commit tags |
| Printing secrets in the job log | Leaked credentials | Use masked CI secrets |
| No cache on fresh runners | Slow builds | `--cache-from` and `--cache-to` |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Builder** | The program that executes builds |
| **Platform** | Operating system and CPU type, such as `linux/arm64` |
| **Image index** | A list of images, one per platform |
| **Attestation** | A signed or recorded statement about a build |
| **Promotion** | Moving the **same** image from staging to production |

---

## 11. Try it yourself

1. Build the two-platform image and inspect it.
2. Run it with `--platform linux/arm64`. What happens on your machine?
3. Change `main.go` and build again with `--cache-from`. Which steps are still cached?
4. Add a test stage that runs `go vet ./...`, and break the code on purpose.
5. **Clean up** as in section 8.

---

## 12. Quick recap

- `buildx` builds for **several platforms** and shares **cache**.
- One tag can point to images for different CPUs.
- Cross-compilation is much faster than emulation.
- **Build once, promote the same digest.**

---

**Next page:** [42 Troubleshooting](42-troubleshooting.md)
