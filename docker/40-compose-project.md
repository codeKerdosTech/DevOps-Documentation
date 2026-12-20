# A multi-container project

> **Before this page:** you have read pages [37](37-compose-basics.md) to [39](39-compose-env-health-order.md).
>
> **By the end of this page** you will have built and run a web server, an API, a database and a cache together, and seen how the whole thing behaves when you restart it, break it and change it.

---

## 1. What you build

A small **visit counter**. Each request writes a row in Postgres and increases a number in Redis.

**Read the diagram.** A request travels left to right. Only `web` is reachable from your computer.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    U["You<br/>port 8088"] --> W["web<br/>nginx"]
    W --> A["api<br/>Python"]
    A --> D["db<br/>Postgres"]
    A --> C["cache<br/>Redis"]
    D --> V[("db-data")]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#FDEBD0,stroke:#B9770E,color:#000
    class W,A,D,C a
    class U,V b
```

The folder:

```text
docs-app/
  compose.yaml
  .env
  api/
    Dockerfile
    .dockerignore
    requirements.txt
    app.py
  web/
    nginx.conf
```

---

## 2. The files

**Input file** (`api/app.py`):
```python
import json, os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import psycopg
import redis

cache = redis.Redis(host="cache", decode_responses=True)
DSN = f"host=db user=postgres dbname=postgres password={os.environ['DB_PASSWORD']}"


def setup():
    with psycopg.connect(DSN) as db:
        db.execute("CREATE TABLE IF NOT EXISTS visits (at timestamptz DEFAULT now())")


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            return self.reply({"status": "ok"})
        with psycopg.connect(DSN) as db:
            db.execute("INSERT INTO visits DEFAULT VALUES")
            saved = db.execute("SELECT count(*) FROM visits").fetchone()[0]
        self.reply({"saved_in_db": saved, "counted_in_cache": cache.incr("hits")})

    def reply(self, data):
        body = (json.dumps(data) + "\n").encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


setup()
ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
```

The program finds the others by **service name**: `host=db` and `host="cache"`. It listens on `0.0.0.0` so that other containers can reach it.

**Input file** (`api/requirements.txt`):
```text
psycopg[binary]==3.2.3
redis==5.2.1
```

**Input file** (`api/Dockerfile`):
```dockerfile
FROM python:3.12-slim
WORKDIR /app
ENV PYTHONUNBUFFERED=1
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
USER 10001
EXPOSE 8000
CMD ["python", "app.py"]
```

Dependencies are installed **before** the code is copied (page [33](33-layer-caching-and-dockerignore.md)), and the program runs as a **non-root** user (page [35](35-image-security-and-size.md)).

**Input file** (`api/.dockerignore`):
```text
__pycache__
.env
```

**Input file** (`web/nginx.conf`):
```text
server {
    listen 80;
    location / {
        proxy_pass http://api:8000;
    }
}
```

**Input file** (`.env`):
```text
DB_PASSWORD=localdev
```

**Input file** (`compose.yaml`):
```yaml
services:
  web:
    image: nginx:alpine
    ports:
      - "127.0.0.1:8088:80"
    volumes:
      - ./web/nginx.conf:/etc/nginx/conf.d/default.conf:ro
    depends_on:
      api:
        condition: service_healthy
    networks: [front]
    restart: unless-stopped

  api:
    build: ./api
    environment:
      DB_PASSWORD: ${DB_PASSWORD}
    healthcheck:
      test: ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health')"]
      interval: 3s
      timeout: 3s
      retries: 10
    depends_on:
      db:
        condition: service_healthy
      cache:
        condition: service_started
    networks: [front, back]
    restart: unless-stopped

  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_PASSWORD: ${DB_PASSWORD}
    volumes:
      - db-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres -h 127.0.0.1"]
      interval: 3s
      timeout: 3s
      retries: 15
    networks: [back]
    restart: unless-stopped

  cache:
    image: redis:7-alpine
    networks: [back]
    restart: unless-stopped

networks:
  front:
  back:

volumes:
  db-data:
```

New here: `build: ./api` makes Compose **build** an image from that folder. `127.0.0.1:8088:80` publishes the port **only to your own computer**.

---

## 3. Start it

**Command** (in `docs-app`):
```bash
docker compose up -d --build
```
**Sample Output** (the build steps are left out):
```text
 api  Built
 Network docs-app_front  Created
 Network docs-app_back  Created
 Volume "docs-app_db-data"  Created
 ...
 Container docs-app-db-1  Waiting
 Container docs-app-db-1  Healthy
 Container docs-app-api-1  Starting
 Container docs-app-api-1  Started
 Container docs-app-api-1  Waiting
 Container docs-app-api-1  Healthy
 Container docs-app-web-1  Starting
 Container docs-app-web-1  Started
```

The chain is visible: `db` healthy, then `api`; `api` healthy, then `web`.

**Command:**
```bash
docker compose ps --format 'table {{.Service}}\t{{.Status}}\t{{.Ports}}'
```
**Sample Output:**
```text
SERVICE   STATUS                    PORTS
api       Up 10 seconds (healthy)   8000/tcp
cache     Up 14 seconds             6379/tcp
db        Up 14 seconds (healthy)   5432/tcp
web       Up 6 seconds              127.0.0.1:8088->80/tcp
```

---

## 4. Use it

**Command:**
```bash
curl -s http://localhost:8088/
curl -s http://localhost:8088/
curl -s http://localhost:8088/health
```
**Sample Output:**
```text
{"saved_in_db": 1, "counted_in_cache": 1}
{"saved_in_db": 2, "counted_in_cache": 2}
{"status": "ok"}
```

**Command:**
```bash
docker compose logs api | tail -3
```
**Sample Output:**
```text
api-1  | 172.19.0.3 - - [20/Dec/2026 16:09:23] "GET / HTTP/1.1" 200 -
api-1  | 172.19.0.3 - - [20/Dec/2026 16:09:23] "GET / HTTP/1.1" 200 -
api-1  | 172.19.0.3 - - [20/Dec/2026 16:09:23] "GET /health HTTP/1.1" 200 -
```

**Command** (ask the database directly):
```bash
docker compose exec db psql -U postgres -c 'select count(*) from visits'
```
**Sample Output:**
```text
 count 
-------
     2
(1 row)
```

---

## 5. Restart everything

**Command:**
```bash
docker compose down
docker compose up -d
curl -s http://localhost:8088/
```
**Sample Output** (last line, after a few seconds):
```text
{"saved_in_db": 3, "counted_in_cache": 1}
```

The database count **continued** (it has a volume). The cache count **started again** (it has none). Decide this on purpose for every service that holds data.

---

## 6. Break it

**Command:**
```bash
docker compose stop cache
curl -s -i http://localhost:8088/ | head -3
```
**Sample Output:**
```text
HTTP/1.1 502 Bad Gateway
Server: nginx/1.31.11
Date: Sun, 20 Dec 2026 16:09:54 GMT
```

Find the cause from the **inside out**: nginx says the API failed, so read the API's log.

**Command:**
```bash
docker compose logs api | tail -4
```
**Sample Output:**
```text
api-1  |   File "/usr/local/lib/python3.12/site-packages/redis/connection.py", line 363, in connect
api-1  |     raise ConnectionError(self._error_message(e))
api-1  | redis.exceptions.ConnectionError: Error -2 connecting to cache:6379. Name or service not known.
api-1  | ----------------------------------------
```

**Command:**
```bash
docker compose start cache
curl -s http://localhost:8088/
```
**Sample Output** (last line):
```text
{"saved_in_db": 5, "counted_in_cache": 2}
```

Look closely: the database says **5**, not 4. The failed request had **already written its row** before the cache call failed. A real application must decide what happens when only half of a request succeeds.

Note also that `depends_on` did nothing here: it only matters at **startup**.

---

## 7. Change the code

In `api/app.py`, change `"status": "ok"` to `"status": "healthy"`.

**Command:**
```bash
docker compose up -d --build api
curl -s http://localhost:8088/health
```
**Sample Output** (last part):
```text
 Container docs-app-api-1  Recreate
 Container docs-app-api-1  Recreated
 ...
{"status": "healthy"}
```

Only `api` was rebuilt and replaced. The database and cache **kept running**.

---

## 8. Clean up

**Command:**
```bash
docker compose down -v --rmi local
```

This removes the containers, networks, the `db-data` volume and the image Compose built. Images you pulled stay.

---

## 9. Before using something like this for real

| Here | In production |
|------|---------------|
| Password in `.env` | A secret store, or Compose `secrets:` |
| One database container, one volume | Backups that you have **restored** at least once |
| Images named by tag | Exact versions or digests (page [36](36-registries-and-tags.md)) |
| `build:` on the server | Build in CI and pull from a registry (page [41](41-docker-in-ci-cd.md)) |
| Plain HTTP | TLS in front |
| Python's `http.server` | A production web server such as gunicorn |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Reverse proxy** | A server that passes requests on to another |
| **Stateful service** | One that holds data you care about |
| **Restart policy** | What Docker does when a container stops |
| **Partial failure** | One step worked and the next did not |

---

## 11. Try it yourself

1. Build the project and make ten requests.
2. Add a volume to `cache` so its count survives `down`.
3. Stop `db` instead of `cache`. What does the user see?
4. Change the API so it still answers when the cache is down.
5. **Clean up:** `docker compose down -v --rmi local`.

---

## 12. Quick recap

- One command starts the whole application **in the right order**.
- Services find each other by **name**; only the proxy publishes a port.
- **Volumes** decide what survives a restart.
- Debug by following the request and reading each service's **logs**.
- `up -d --build api` updates one service and leaves the others running.

---

**Next page:** [41 Docker in CI/CD](41-docker-in-ci-cd.md)
