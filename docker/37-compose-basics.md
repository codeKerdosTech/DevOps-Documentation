# Compose basics

> **Before this page:** you have read page [36](36-registries-and-tags.md). You can run one container and build one image.
>
> **By the end of this page** you can describe a container in a `compose.yaml` file and manage it with `up`, `ps`, `logs`, `exec` and `down`.

---

## 1. The problem

Here is a container you might run for a small website:

```bash
docker run -d --name web -p 8085:80 -v "$PWD/site:/usr/share/nginx/html:ro" nginx:alpine
```

It works, but:

- You must **remember** this line, or keep it in a note that goes out of date.
- A real application needs **three or four** such lines, run in the right order.
- Nobody can **review** a command that only lives in your shell history.

**Docker Compose** puts the same settings in a **file** that you keep in Git. One command then creates everything.

**Read the diagram.** You edit the file; Compose compares it with what is running and makes Docker match it.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["compose.yaml<br/>what you want"] --> B["docker compose up"]
    B --> C["Network"]
    B --> D["Volumes"]
    B --> E["Containers"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B a
    class C,D,E b
```

---

## 2. Check that you have it

**Command:**
```bash
docker compose version
```
**Sample Output:**
```text
Docker Compose version v2.35.1
```

It is `docker compose`, with a **space**. The old `docker-compose` (with a hyphen) was a separate program and is no longer maintained.

---

## 3. Your first Compose file

Make a new folder called `docs-web`, with a `site` folder inside it.

**Input file** (`site/index.html`):
```html
<h1>Hello from Compose</h1>
```

**Input file** (`compose.yaml`):
```yaml
services:
  web:
    image: nginx:alpine
    ports:
      - "8085:80"
    volumes:
      - ./site:/usr/share/nginx/html:ro
```

| Line | Same as in `docker run` | Meaning |
|------|-------------------------|---------|
| `services:` | — | The list of containers your application needs |
| `web:` | `--name` (roughly) | The **service** name |
| `image:` | the image argument | What to run |
| `ports:` | `-p` | `host:container` |
| `volumes:` | `-v` | `./site` is relative to **the folder of the file** |

YAML uses **spaces** for indentation. Tabs cause an error.

### Check the file before using it

**Command:**
```bash
docker compose config
```
**Sample Output:**
```text
name: docs-web
services:
  web:
    image: nginx:alpine
    networks:
      default: null
    ports:
      - mode: ingress
        target: 80
        published: "8085"
        protocol: tcp
    volumes:
      - type: bind
        source: /tmp/docs-b/docs-web/site
        target: /usr/share/nginx/html
        read_only: true
        bind:
          create_host_path: true
networks:
  default:
    name: docs-web_default
```

`config` shows the file **as Compose understands it**. Notice three things you did not write:

- A **project name**, `docs-web`, taken from the folder name.
- A **network**, `docs-web_default`.
- The **full path** of `./site` (yours will be different).

---

## 4. Start it

**Command:**
```bash
docker compose up -d
```
**Sample Output:**
```text
 Network docs-web_default  Creating
 Network docs-web_default  Created
 Container docs-web-web-1  Creating
 Container docs-web-web-1  Created
 Container docs-web-web-1  Starting
 Container docs-web-web-1  Started
```

`-d` runs it in the background. The container is named `PROJECT-SERVICE-NUMBER`: `docs-web-web-1`.

**Command:**
```bash
docker compose ps
```
**Sample Output:**
```text
NAME             IMAGE          COMMAND                  SERVICE   CREATED         STATUS         PORTS
docs-web-web-1   nginx:alpine   "/docker-entrypoint.…"   web       3 seconds ago   Up 2 seconds   0.0.0.0:8085->80/tcp, [::]:8085->80/tcp
```

**Command:**
```bash
curl -s http://localhost:8085
```
**Sample Output:**
```text
<h1>Hello from Compose</h1>
```

---

## 5. Look inside

These work like the commands from page [09](09-look-inside-a-container.md), but you use the **service name**.

**Command:**
```bash
docker compose logs web | tail -4
```
**Sample Output:**
```text
web-1  | 2026/12/20 16:08:23 [notice] 1#1: start worker process 43
web-1  | 2026/12/20 16:08:23 [notice] 1#1: start worker process 44
web-1  | 2026/12/20 16:08:23 [notice] 1#1: start worker process 45
web-1  | 172.19.0.1 - - [20/Dec/2026:16:08:25 +0000] "GET / HTTP/1.1" 200 28 "-" "curl/7.81.0" "-"
```

Add `-f` to follow the log live. Press `Ctrl+C` to stop watching; the containers keep running.

**Command:**
```bash
docker compose exec web nginx -v
```
**Sample Output:**
```text
nginx version: nginx/1.31.11
```

**Command** (all Compose projects on this machine):
```bash
docker compose ls
```
**Sample Output:**
```text
NAME                STATUS              CONFIG FILES
docs-web            running(1)          /tmp/docs-b/docs-web/compose.yaml
```

---

## 6. Stop, start and change

**Command:**
```bash
docker compose stop
docker compose ps -a
```
**Sample Output:**
```text
 Container docs-web-web-1  Stopping
 Container docs-web-web-1  Stopped
NAME             IMAGE          COMMAND                  SERVICE   CREATED         STATUS                              PORTS
docs-web-web-1   nginx:alpine   "/docker-entrypoint.…"   web       4 seconds ago   Exited (0) Less than a second ago   
```

`docker compose start` starts the same container again.

### `up` is safe to run again

**Command** (nothing has changed):
```bash
docker compose up -d
```
**Sample Output:**
```text
 Container docs-web-web-1  Running
```

Now change the port in `compose.yaml` from `8085:80` to `8086:80`, and run the same command:

**Sample Output:**
```text
 Container docs-web-web-1  Recreate
 Container docs-web-web-1  Recreated
 Container docs-web-web-1  Starting
 Container docs-web-web-1  Started
```

Compose **replaced** only what differed. This is the idea to remember: you describe the **state you want**, and `up` gets you there. Do not edit running containers by hand; edit the file.

---

## 7. Remove it all

**Command:**
```bash
docker compose down
```
**Sample Output:**
```text
 Container docs-web-web-1  Stopping
 Container docs-web-web-1  Stopped
 Container docs-web-web-1  Removing
 Container docs-web-web-1  Removed
 Network docs-web_default  Removing
 Network docs-web_default  Removed
```

| Command | Containers | Networks | Named volumes | Images |
|---------|------------|----------|---------------|--------|
| `stop` | Stopped, kept | Kept | Kept | Kept |
| `down` | Removed | Removed | **Kept** | Kept |
| `down -v` | Removed | Removed | **Removed (data is lost)** | Kept |
| `down --rmi local` | Removed | Removed | Kept | Images Compose built are removed |

---

## 8. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Running from the wrong folder | `no configuration file provided: not found` | `cd` to the folder, or use `-f path/compose.yaml` |
| Tabs in the YAML | Parse error | Use spaces |
| `ports: - 80:80` without quotes | YAML can read some values as numbers | Always quote port mappings |
| Expecting `restart` to apply file changes | Old settings stay | Use `docker compose up -d` |
| Using `down -v` out of habit | Database data is deleted | Use plain `down` unless you want a fresh start |
| Writing `version: "3"` at the top | A warning; the key is obsolete | Remove it |
| Two projects in folders with the **same name** | They share one project name and interfere | Set `name:` in the file, or use `-p NAME` |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Compose file** | `compose.yaml`: the description of your application |
| **Service** | One kind of container in the application |
| **Project** | Everything created from one Compose file |
| **Recreate** | Replace a container because its settings changed |
| **Desired state** | What the file says should exist |

---

## 10. Try it yourself

1. Create the `docs-web` project and open the page in a browser.
2. Edit `index.html` and reload. Why did the change appear without `up`?
3. Change the port and run `up -d`. Read which words appear.
4. Run `docker network ls` while it is up, and again after `down`.
5. Rename `compose.yaml` to `web.yaml` and start it with `docker compose -f web.yaml up -d`. Use the same `-f` for `down`.
6. **Clean up:** `docker compose down`.

---

## 11. Quick recap

- Compose keeps container settings in a **file**, so they can be shared and reviewed.
- `docker compose config` checks the file; `up -d` creates; `down` removes.
- `ps`, `logs` and `exec` take **service names**.
- `up` is safe to repeat: only changed things are recreated.
- `down` keeps named volumes; `down -v` deletes them.

---

**Next page:** [38 Services, networks and volumes](38-compose-services-networks-volumes.md)
