# Environment, healthchecks and startup order

> **Before this page:** you have read page [38](38-compose-services-networks-volumes.md) and page [27](27-HEALTHCHECK.md).
>
> **By the end of this page** you can feed values into a Compose file, make one service wait until another is **ready**, switch optional services on with profiles, and use override files.

---

## 1. The problem

An application starts, tries to connect to its database, and crashes: the database **container** is running, but the database **inside** it is not ready yet. Also, the password and settings differ between your laptop and the server.

---

## 2. The files

Make a folder called `docs-env`.

**Input file** (`.env`):
```text
TAG=7-alpine
DB_PASSWORD=localdev
```

**Input file** (`compose.yaml`):
```yaml
services:
  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_PASSWORD: ${DB_PASSWORD:?set DB_PASSWORD in .env}
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres -h 127.0.0.1"]
      interval: 2s
      timeout: 3s
      retries: 15
  app:
    image: postgres:16-alpine
    environment:
      PGPASSWORD: ${DB_PASSWORD}
      APP_MODE: ${APP_MODE:-development}
    command: sh -c 'echo "mode=$$APP_MODE"; psql -h db -U postgres -tAc "select 1"'
    depends_on:
      db:
        condition: service_healthy
  cache:
    image: redis:${TAG}
    profiles: [cache]
```

`app` stands in for your application: it prints its mode and runs one query. It uses the `postgres` image only because that image contains the `psql` client.

---

## 3. Variables

There are **two** different things, and mixing them up is the most common Compose confusion.

| | `.env` file and `${...}` | `environment:` / `env_file:` |
|--|--------------------------|------------------------------|
| Who reads it | **Compose**, while reading the YAML | The **program in the container** |
| What it does | Fills in the file | Sets variables in the container |

A value from `.env` reaches a container **only if** you pass it, as `PGPASSWORD: ${DB_PASSWORD}` does.

| Syntax | Meaning |
|--------|---------|
| `${VAR}` | The value, or empty with a warning |
| `${VAR:-default}` | `default` if unset or empty |
| `${VAR:?message}` | **Stop** with `message` if unset or empty |
| `$$VAR` | A literal `$VAR`, so the **container's** shell expands it |

**Command:**
```bash
docker compose config
```
**Sample Output** (part):
```text
services:
  app:
    ...
    environment:
      APP_MODE: development
      PGPASSWORD: localdev
    image: postgres:16-alpine
  db:
    environment:
      POSTGRES_PASSWORD: localdev
```

Note that `config` prints **secret values in clear text**. Do not paste its output into a ticket or a CI log.

The `cache` service is missing from this output. Section 5 explains why.

See what happens without the required value:

**Command:**
```bash
docker compose --env-file /dev/null config -q
```
**Sample Output:**
```text
error while interpolating services.db.environment.POSTGRES_PASSWORD: required variable DB_PASSWORD is missing a value: set DB_PASSWORD in .env
```

A shell variable **wins over** `.env`, which section 4 uses.

**Never commit `.env` to Git** if it holds real passwords. Commit a `.env.example` with fake values instead.

---

## 4. Waiting until the database is ready

**Read the diagram.** `app` starts only after the check on `db` succeeds.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["db starts"] --> B["healthcheck<br/>runs every 2s"]
    B --> C{"pg_isready<br/>ok?"}
    C -- no --> B
    C -- yes --> D["db is healthy"]
    D --> E["app starts"]
    classDef a fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef b fill:#D5F5E3,stroke:#1E8449,color:#000
    class A,B,C a
    class D,E b
```

**Command:**
```bash
docker compose up -d
```
**Sample Output:**
```text
 Network docs-env_default  Creating
 Network docs-env_default  Created
 Container docs-env-db-1  Creating
 Container docs-env-db-1  Created
 Container docs-env-app-1  Creating
 Container docs-env-app-1  Created
 Container docs-env-db-1  Starting
 Container docs-env-db-1  Started
 Container docs-env-db-1  Waiting
 Container docs-env-db-1  Healthy
 Container docs-env-app-1  Starting
 Container docs-env-app-1  Started
```

See the order: `db` **Started**, **Waiting**, **Healthy**, and only then `app` starts.

**Command:**
```bash
docker compose logs app
```
**Sample Output:**
```text
app-1  | mode=development
app-1  | 1
```

**Command:**
```bash
docker compose ps -a
```
**Sample Output:**
```text
NAME             IMAGE                COMMAND                  SERVICE   CREATED         STATUS                     PORTS
docs-env-app-1   postgres:16-alpine   "docker-entrypoint.s…"   app       7 seconds ago   Exited (0) 2 seconds ago   
docs-env-db-1    postgres:16-alpine   "docker-entrypoint.s…"   db        7 seconds ago   Up 7 seconds (healthy)     5432/tcp
```

Override a value from your shell:

**Command:**
```bash
APP_MODE=production docker compose up -d
docker compose logs app
```
**Sample Output** (last lines):
```text
app-1  | mode=production
app-1  | 1
```

### Without the health condition

Run `docker compose down -v`, change `condition: service_healthy` to `condition: service_started`, then:

**Command:**
```bash
docker compose up -d
docker compose logs app
```
**Sample Output** (last lines):
```text
app-1  | mode=development
app-1  | psql: error: connection to server at "db" (172.19.0.2), port 5432 failed: Connection refused
app-1  | 	Is the server running on that host and accepting TCP/IP connections?
```

`service_started` only means "the container was started". This is the exact crash from section 1.

| `condition:` | Waits until the dependency |
|--------------|----------------------------|
| `service_started` | Has been started (the default) |
| `service_healthy` | Passes its healthcheck |
| `service_completed_successfully` | Has **exited with code 0**, such as a database migration |

`depends_on` only controls **startup**. If the database restarts later, your application must **reconnect by itself**.

Why `-h 127.0.0.1` in the check? On first start, the Postgres image runs a temporary server that listens only on a local socket. Checking over TCP avoids reporting "ready" too early.

---

## 5. Profiles: optional services

`cache` has `profiles: [cache]`, so a plain `up` skips it.

**Command:**
```bash
docker compose --profile cache up -d
docker compose --profile cache ps
```
**Sample Output** (last part):
```text
NAME               IMAGE                COMMAND                  SERVICE   CREATED          STATUS                    PORTS
docs-env-app-1     postgres:16-alpine   "docker-entrypoint.s…"   app       1 second ago     Up Less than a second     5432/tcp
docs-env-cache-1   redis:7-alpine       "docker-entrypoint.s…"   cache     1 second ago     Up Less than a second     6379/tcp
docs-env-db-1      postgres:16-alpine   "docker-entrypoint.s…"   db        12 seconds ago   Up 12 seconds (healthy)   5432/tcp
```

Use the same `--profile` when you stop: `docker compose --profile cache down -v`. Profiles suit debugging tools, seed jobs and other things you need only sometimes.

---

## 6. Override files

Compose reads `compose.yaml` and then, **if it exists**, `compose.override.yaml`. Later values win.

**Input file** (`compose.override.yaml`):
```yaml
services:
  app:
    environment:
      APP_MODE: debug
```

**Command:**
```bash
docker compose config | grep APP_MODE
```
**Sample Output:**
```text
      - echo "mode=$$APP_MODE"; psql -h db -U postgres -tAc "select 1"
      APP_MODE: debug
```

**Command** (name the base file only, so the override is ignored):
```bash
docker compose -f compose.yaml config | grep APP_MODE
```
**Sample Output:**
```text
      - echo "mode=$$APP_MODE"; psql -h db -U postgres -tAc "select 1"
      APP_MODE: development
```

A common layout:

| File | Contains |
|------|----------|
| `compose.yaml` | What is true everywhere |
| `compose.override.yaml` | Developer extras: bind mounts, debug ports |
| `compose.prod.yaml` | Server settings, used with `-f compose.yaml -f compose.prod.yaml` |

---

## 7. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Expecting `.env` values to appear in the container | They are missing | Pass them with `environment:` or `env_file:` |
| Writing `$VAR` in `command:` | Compose replaces it, often with nothing | Write `$$VAR` |
| `depends_on` without a healthcheck | The app starts too early | Use `condition: service_healthy` |
| A healthcheck that needs a tool the image lacks | Always `unhealthy` | Check with a tool that exists in that image |
| Committing `.env` | Passwords in Git history | Add it to `.gitignore` |
| Forgetting `--profile` on `down` | Profile containers are left behind | Repeat the flag |

---

## 8. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Interpolation** | Compose filling `${...}` into the file |
| **Healthcheck** | A command that reports whether a service works |
| **Profile** | A label that switches optional services on |
| **Override file** | A second file that changes the first |

---

## 9. Try it yourself

1. Run the project and read the order of events.
2. Remove `.env`. What does the error say?
3. Switch to `service_started` and reproduce the failure. Run it twice: is the result always the same?
4. Add a `migrate` service and make `app` wait with `service_completed_successfully`.
5. **Clean up:** `docker compose --profile cache down -v`.

---

## 10. Quick recap

- `.env` fills in the **file**; `environment:` sets variables in the **container**.
- `${VAR:?message}` fails early; `$$` escapes a dollar sign.
- Use a **healthcheck** with `condition: service_healthy` to start in order.
- **Profiles** hold optional services; **override files** hold per-environment changes.

---

**Next page:** [40 A multi-container project](40-compose-project.md)
