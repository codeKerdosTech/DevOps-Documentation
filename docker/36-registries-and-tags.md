# Registries and tags

> **Before this page:** you have read pages [10](10-images.md) and [34](34-multi-stage-builds.md).
>
> **By the end of this page** you can name an image for a registry, push and pull it, log in safely, and choose tags that tell you exactly what is running.

---

## 1. What a registry is

A **registry** is a server that stores images. Docker Hub is the default; others include GitHub (`ghcr.io`), Amazon ECR, Google Artifact Registry and Azure Container Registry.

**Read the diagram.** One machine pushes, any number pull.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Build machine"] -- push --> R[("Registry")]
    R -- pull --> B["Server 1"]
    R -- pull --> C["Server 2"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class A,B,C a
    class R b
```

The **name of an image says where it lives**:

```text
ghcr.io / my-team / hello : 1.0.0
registry  namespace  repository  tag
```

| You write | Docker reads |
|-----------|--------------|
| `nginx` | `docker.io/library/nginx:latest` |
| `myuser/app:2.0` | `docker.io/myuser/app:2.0` |
| `ghcr.io/team/app:2.0` | That registry |
| `localhost:5000/app` | A registry on your machine |

---

## 2. A practice registry

**Command:**
```bash
docker run -d --name docs-registry -p 127.0.0.1:5000:5000 registry:2
```

It has no password and no TLS, so it listens on your machine only. Docker allows plain HTTP for `localhost`.

This page uses the `docs-hello:multi` image from page [34](34-multi-stage-builds.md). Any small image works.

---

## 3. Tag and push

`docker tag` adds another **name** to an image. It copies nothing.

**Command:**
```bash
docker tag docs-hello:multi localhost:5000/docs/hello:1.0.0
docker tag docs-hello:multi localhost:5000/docs/hello:1.0
docker images localhost:5000/docs/hello
```
**Sample Output:**
```text
REPOSITORY                  TAG       IMAGE ID       CREATED          SIZE
localhost:5000/docs/hello   1.0       17b64b0ca378   16 minutes ago   1.39MB
localhost:5000/docs/hello   1.0.0     17b64b0ca378   16 minutes ago   1.39MB
```

Same **IMAGE ID**: one image, two names.

**Command:**
```bash
docker push localhost:5000/docs/hello:1.0.0
docker push localhost:5000/docs/hello:1.0
```
**Sample Output:**
```text
The push refers to repository [localhost:5000/docs/hello]
706cf6f48aa0: Preparing
706cf6f48aa0: Pushed
1.0.0: digest: sha256:432e8cc0de0558af3ad2d3a298f2184b3539c7eff537440699f7d94e3893882c size: 526
The push refers to repository [localhost:5000/docs/hello]
706cf6f48aa0: Preparing
706cf6f48aa0: Layer already exists
1.0: digest: sha256:432e8cc0de0558af3ad2d3a298f2184b3539c7eff537440699f7d94e3893882c size: 526
```

The second push uploads **nothing new**: registries store each layer once.

### Ask the registry what it has

**Command:**
```bash
curl -s http://localhost:5000/v2/_catalog
curl -s http://localhost:5000/v2/docs/hello/tags/list
```
**Sample Output:**
```text
{"repositories":["docs/hello"]}
{"name":"docs/hello","tags":["1.0.0","1.0"]}
```

This is the standard registry API (page [05](05-oci-and-portable-images.md)). Hosted registries require a token for it.

---

## 4. Pull it back

**Command:**
```bash
docker rmi localhost:5000/docs/hello:1.0.0 localhost:5000/docs/hello:1.0
docker pull localhost:5000/docs/hello:1.0.0
```
**Sample Output** (the pull):
```text
1.0.0: Pulling from docs/hello
Digest: sha256:432e8cc0de0558af3ad2d3a298f2184b3539c7eff537440699f7d94e3893882c
Status: Downloaded newer image for localhost:5000/docs/hello:1.0.0
localhost:5000/docs/hello:1.0.0
```

---

## 5. Tags move, digests do not

A **tag** is a label that can be moved to a different image at any time. A **digest** is a fingerprint of the content, so it always means **exactly** the same image.

**Command:**
```bash
docker image inspect localhost:5000/docs/hello:1.0.0 -f '{{index .RepoDigests 0}}'
```
**Sample Output:**
```text
localhost:5000/docs/hello@sha256:432e8cc0de0558af3ad2d3a298f2184b3539c7eff537440699f7d94e3893882c
```

**Command:**
```bash
docker run --rm localhost:5000/docs/hello@sha256:432e8cc0de0558af3ad2d3a298f2184b3539c7eff537440699f7d94e3893882c
```
**Sample Output:**
```text
hello from a small image
```

| Reference | Can it change? | Use it for |
|-----------|:--------------:|------------|
| `app:latest` | Yes, often | Quick experiments |
| `app:1.0` | Yes, on patch releases | Getting fixes automatically |
| `app:1.0.0` or `app:<git commit>` | It should not | Releases |
| `app@sha256:...` | **Never** | Production, repeatable builds |

`latest` is **only a default name**. It does not mean "newest".

---

## 6. A tagging strategy

| Event | Tags to push |
|-------|--------------|
| Every commit on the main branch | The short commit ID, such as `a1b2c3d` |
| A release `2.4.1` | `2.4.1`, `2.4`, `2` |
| Newest stable release | also `latest`, if your users expect it |

Turn on **immutable tags** in your registry if it offers them, so a release tag cannot be overwritten.

---

## 7. Logging in

Start a second practice registry that **requires a password**. Remove the first one, then:

```bash
docker rm -f -v docs-registry
mkdir auth
docker run --rm --entrypoint htpasswd httpd:2.4-alpine -Bbn docsuser docspass > auth/htpasswd
docker run -d --name docs-registry -p 127.0.0.1:5000:5000 -v "$PWD/auth:/auth" \
  -e REGISTRY_AUTH=htpasswd -e REGISTRY_AUTH_HTPASSWD_REALM=docs \
  -e REGISTRY_AUTH_HTPASSWD_PATH=/auth/htpasswd registry:2
```

**Command:**
```bash
docker push localhost:5000/docs/hello:1.0.0
```
**Sample Output:**
```text
The push refers to repository [localhost:5000/docs/hello]
706cf6f48aa0: Preparing
no basic auth credentials
```

**Command:**
```bash
echo docspass | docker login localhost:5000 -u docsuser --password-stdin
```
**Sample Output** (shortened):
```text
WARNING! Your credentials are stored unencrypted in '.../config.json'.
Configure a credential helper to remove this warning.
Login Succeeded
```

`--password-stdin` keeps the password out of your shell history and process list. The push now works. See where the login is kept:

**Command:**
```bash
cat ~/.docker/config.json
```
**Sample Output** (a machine with no credential helper):
```text
{
	"auths": {
		"localhost:5000": {
			"auth": "ZG9jc3VzZXI6ZG9jc3Bhc3M="
		}
	}
}
```

That value is **not encrypted**: it is `docsuser:docspass` in base64. Protect this file, use a **credential helper**, use access **tokens** instead of your password, and log out on shared machines:

```bash
docker logout localhost:5000
```

For Docker Hub, `docker login` needs no server name, and your images are named `yourname/app:tag`.

---

## 8. Clean up

```bash
docker rm -f -v docs-registry
docker rmi localhost:5000/docs/hello:1.0.0
rm -r auth
```

---

## 9. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Pushing without your namespace | `denied: requested access to the resource is denied` | Tag as `yourname/app` |
| Deploying `latest` | Different servers run different code | Use versions or digests |
| Overwriting a release tag | Nobody knows what `1.0.0` is | Make tags immutable |
| Password on the command line | It is stored in history | `--password-stdin` |
| Plain HTTP to a remote registry | `server gave HTTP response to HTTPS client` | Use TLS |
| Never deleting old images | Storage costs grow | Set a retention rule |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Registry** | A server that stores images |
| **Repository** | All versions of one image |
| **Tag** | A movable name for a version |
| **Digest** | A fixed fingerprint of the content |
| **Credential helper** | A program that stores logins securely |

---

## 11. Try it yourself

1. Push an image with three tags. How many layers are uploaded?
2. Build a changed image, push it with the **same** tag, then pull by the old digest.
3. Query the registry's tag list with `curl`.
4. **Clean up** as in section 8.

---

## 12. Quick recap

- The image **name** says which registry it goes to.
- `tag` adds a name; `push` uploads; `pull` downloads.
- Tags **move**; digests **do not**.
- Log in with `--password-stdin` and protect your credentials.

---

**Next page:** [37 Compose basics](37-compose-basics.md)
