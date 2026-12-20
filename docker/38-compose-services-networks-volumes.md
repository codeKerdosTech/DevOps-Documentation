# Services, networks and volumes

> **Before this page:** you have read page [37](37-compose-basics.md).
>
> **By the end of this page** you can describe an application with several services, control which of them can talk to each other, keep data in named volumes, and scale a service.

---

## 1. The application

Three services, two networks and one volume:

- `web` receives requests from outside.
- `api` sits in the middle. Here it is a plain `alpine` container, so you can run network tests from it.
- `db` stores data, and must **not** be reachable from `web`.

**Read the diagram.** Only services on the same network can reach each other. `api` is on both.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    U["Your browser<br/>port 8087"] --> W
    subgraph front["network front"]
        W["web"]
        A["api"]
    end
    subgraph back["network back"]
        D["db"]
    end
    W --- A
    A --- D
    D --> V[("volume<br/>data")]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class W,A,D a
    class U,V b
```

---

## 2. The file

Make a folder called `docs-shop`.

**Input file** (`compose.yaml`):
```yaml
services:
  web:
    image: nginx:alpine
    ports:
      - "8087:80"
    networks: [front]
  api:
    image: alpine:3.20
    command: sleep infinity
    init: true
    networks: [front, back]
  db:
    image: redis:7-alpine
    command: redis-server --appendonly yes
    volumes:
      - data:/data
    networks: [back]

networks:
  front:
  back:

volumes:
  data:
```

| Key | Meaning |
|-----|---------|
| `command:` | Replaces the image's `CMD` |
| `init: true` | Adds a tiny init process, so `sleep` stops quickly (page [25](25-CMD.md)) |
| `networks:` under a service | Which networks it joins |
| `volumes: - data:/data` | Mounts the **named volume** `data` |
| Top-level `networks:` and `volumes:` | **Declare** them |

**Command:**
```bash
docker compose up -d
docker compose ps --format 'table {{.Name}}\t{{.Service}}\t{{.Status}}'
```
**Sample Output** (last part):
```text
NAME              SERVICE   STATUS
docs-shop-api-1   api       Up Less than a second
docs-shop-db-1    db        Up Less than a second
docs-shop-web-1   web       Up Less than a second
```

**Command:**
```bash
docker network ls --filter name=docs-shop
docker volume ls --filter name=docs-shop
```
**Sample Output:**
```text
NETWORK ID     NAME              DRIVER    SCOPE
ccdad7247fd6   docs-shop_back    bridge    local
8f4341c50ab6   docs-shop_front   bridge    local
DRIVER    VOLUME NAME
local     docs-shop_data
```

Every name starts with the **project name**, so two projects do not collide.

---

## 3. Service names are host names

**Command:**
```bash
docker compose exec api ping -c1 db
```
**Sample Output:**
```text
PING db (172.19.0.2): 56 data bytes
64 bytes from 172.19.0.2: seq=0 ttl=64 time=0.467 ms

--- db ping statistics ---
1 packets transmitted, 1 packets received, 0% packet loss
round-trip min/avg/max = 0.467/0.467/0.467 ms
```

`api` can also reach `web`. But `web` shares **no network** with `db`:

**Command:**
```bash
docker compose exec web ping -c1 db
```
**Sample Output:**
```text
ping: bad address 'db'
```

The name does not even resolve. This is how you keep a database away from the public side.

Two rules:

- Use the **service name** (`db`), never an IP address. Addresses change when containers are recreated.
- Between containers, use the **container** port (Redis `6379`). `ports:` is only for traffic from **your computer**, so `db` needs no `ports:` at all.

---

## 4. Data survives `down`

**Command:**
```bash
docker compose exec db redis-cli set greeting hello
```
**Sample Output:**
```text
OK
```

Now remove everything and start again.

**Command:**
```bash
docker compose down
docker volume ls --filter name=docs-shop
```
**Sample Output** (the volume is still there):
```text
DRIVER    VOLUME NAME
local     docs-shop_data
```

**Command:**
```bash
docker compose up -d
docker compose exec db redis-cli get greeting
```
**Sample Output** (last line):
```text
hello
```

New container, same data.

| Volume type | In the file | Use it for |
|-------------|-------------|------------|
| **Named volume** | `data:/data` | Data the application owns, such as databases |
| **Bind mount** | `./site:/usr/share/nginx/html` | Files **you** edit, such as code and config |

---

## 5. Running several copies

**Command:**
```bash
docker compose up -d --scale api=3
docker compose ps --format 'table {{.Name}}\t{{.Service}}'
```
**Sample Output** (last part):
```text
NAME              SERVICE
docs-shop-api-1   api
docs-shop-api-2   api
docs-shop-api-3   api
docs-shop-db-1    db
docs-shop-web-1   web
```

Now try to scale `web`, which publishes a host port:

**Command:**
```bash
docker compose up -d --scale web=2
```
**Sample Output** (shortened):
```text
 Container docs-shop-web-2  Creating
 Container docs-shop-api-3  Stopping
 Container docs-shop-api-2  Stopping
 ...
Error response from daemon: failed to set up container networking: driver failed programming external connectivity on endpoint docs-shop-web-2 (...): Bind for 0.0.0.0:8087 failed: port is already allocated
```

This shows **two** things:

1. Only **one** container can use host port 8087. To scale a service, do not give it a fixed host port; put a proxy in front of it.
2. `api` went back to **one** copy. `--scale` is not remembered: each `up` uses the file plus the flags of **that** command. To keep a number, write it in the file:

```yaml
  api:
    deploy:
      replicas: 3
```

---

## 6. Clean up

```bash
docker compose down -v
```

`-v` removes the `data` volume too, which is what you want after practice.

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Using `localhost` to reach another service | Connection refused: `localhost` is the container itself | Use the service name |
| Using the published host port between containers | Connection refused | Use the container port |
| Using a volume without declaring it at the top level | `refers to undefined volume` | Add it under `volumes:` |
| Publishing the database port for no reason | The database is exposed | Remove `ports:` |
| Scaling a service with a fixed host port | `port is already allocated` | Remove the fixed port |
| Setting `container_name:` | That service cannot be scaled | Let Compose name containers |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Service discovery** | Finding another container by its service name |
| **Network isolation** | No shared network, no connection |
| **Named volume** | Storage managed by Docker that outlives containers |
| **Replica** | One of several copies of a service |

---

## 9. Try it yourself

1. Start the project and check which pings work from each service.
2. Put `db` on `front` as well. What changes?
3. Store a value, run `down -v`, start again and read it. Explain the result.
4. Scale `api` to 3 and run `ping -c1 api` from `web` several times. Which address answers?
5. **Clean up:** `docker compose down -v`.

---

## 10. Quick recap

- One file describes **services**, **networks** and **volumes**.
- A service name is a **host name** on shared networks.
- Separate networks keep parts apart.
- Named volumes survive `down`, not `down -v`.
- Scaling needs services **without** a fixed host port.

---

**Next page:** [39 Environment, healthchecks and startup order](39-compose-env-health-order.md)
