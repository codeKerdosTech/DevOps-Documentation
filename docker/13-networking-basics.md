# Networking Basics

> **Before this page:** you have finished page [12](12-volumes-and-bind-mounts.md). You know how to publish a port to reach a container from the host.
>
> **By the end of this page** you can explain how containers get IP addresses, why containers on the **default** network cannot find each other **by name**, create your own network where they can, and choose between `bridge`, `host` and `none`.

---

## 1. The app that cannot find its database

A web application needs a database. You start two containers. The app is configured to connect to a host called `db`. It fails:

```text
ping: bad address 'db'
```

The database is running. Its container is named `db`. Why can the app not find it?

The answer is in **how Docker networks work**. By the end of this page, you will know why it fails and how to fix it with one command.

---

## 2. The big idea: every container gets its own network

Page 02 said each container has its own `net` namespace: its own network interface, IP address and routing. Docker connects that private network to the outside through a **virtual switch** called a **bridge**.

**Read the diagram from top to bottom.** Each container has its own virtual network card connected to the bridge on the host. The host forwards traffic from the bridge to the outside world.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart TD
    C1["Container 1<br/>172.17.0.2"] --> BR["docker0 bridge<br/>172.17.0.1<br/>a virtual switch"]
    C2["Container 2<br/>172.17.0.3"] --> BR
    BR --> HOST["Host<br/>forwards and translates<br/>the traffic NAT"]
    HOST --> NET["Outside world<br/>internet and LAN"]
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef br fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef h fill:#E5E7E9,stroke:#566573,color:#000
    classDef n fill:#D5F5E3,stroke:#1E8449,color:#000
    class C1,C2 c
    class BR br
    class HOST h
    class NET n
```

Docker has several **network drivers**. You will use three often.

| Driver | What it does | Use for |
|--------|--------------|---------|
| **bridge** | Containers get private IPs on a virtual switch on the host | **The default.** Most applications |
| **host** | The container shares the **host's** network. No separate IP | Maximum performance, or ports that change |
| **none** | No network at all, only loopback | Fully isolated jobs |

List the networks that exist:

**Command:**
```bash
docker network ls
```
**Sample Output:**
```text
NETWORK ID     NAME      DRIVER    SCOPE
16ff83c159c6   bridge    bridge    local
141a93238402   host      host      local
d9382d98853c   none      null      local
```

Three networks exist from the start. A container joins **`bridge`** unless you say otherwise.

---

## 3. The default bridge network

Start two containers with no network options:

**Command:**
```bash
docker run -d --name n1 alpine sleep 120
docker run -d --name n2 alpine sleep 120
docker inspect -f '{{.Name}} {{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' n1 n2
```
**Sample Output:**
```text
/n1 172.17.0.2
/n2 172.17.0.3
```

Each container has its own IP address on the `172.17.0.0/16` network. The host side of the bridge is `172.17.0.1`:

**Command** (on the Linux host):
```bash
ip addr show docker0 | grep -E 'docker0|inet '
```
**Sample Output:**
```text
4: docker0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP group default 
    inet 172.17.0.1/16 brd 172.17.255.255 scope global docker0
```

Look from **inside** `n1`:

**Command:**
```bash
docker exec n1 ip addr show eth0 | grep inet
docker exec n1 ip route
```
**Sample Output:**
```text
    inet 172.17.0.2/16 brd 172.17.255.255 scope global eth0
default via 172.17.0.1 dev eth0 
172.17.0.0/16 dev eth0 scope link  src 172.17.0.2 
```

`n1` has its own `eth0` and sends everything for outside the subnet to its **default gateway**, `172.17.0.1`, the bridge on the host. That is how it reaches the internet:

**Command:**
```bash
docker exec n1 ping -c 1 -W 2 example.com
```
**Sample Output:**
```text
PING example.com (172.66.147.243): 56 data bytes
64 bytes from 172.66.147.243: seq=0 ttl=58 time=6.023 ms
```

(Outgoing traffic leaves through the host with **NAT**, so the outside world sees the host's address.)

### 3.1 Containers can reach each other by IP...

**Command:**
```bash
docker exec n1 ping -c 2 172.17.0.3
```
**Sample Output:**
```text
PING 172.17.0.3 (172.17.0.3): 56 data bytes
64 bytes from 172.17.0.3: seq=0 ttl=64 time=0.603 ms
64 bytes from 172.17.0.3: seq=1 ttl=64 time=0.174 ms

--- 172.17.0.3 ping statistics ---
2 packets transmitted, 2 packets received, 0% packet loss
```

### 3.2 ...but not by name

**Command:**
```bash
docker exec n1 ping -c 2 n2
```
**Sample Output:**
```text
ping: bad address 'n2'
```

**This is the problem from section 1.** On the **default** bridge, Docker does **not** provide name resolution between containers. You would need to know the IP address of `n2`, and **IP addresses change** every time a container is recreated. Hard-coding them is fragile.

Clean up:

```bash
docker rm -f n1 n2
```

---

## 4. The fix: a user-defined bridge network

Create your own network. On it, Docker runs a small **DNS server** that knows every container by its **name**.

**Command:**
```bash
docker network create app-net
docker network ls --filter name=app-net
```
**Sample Output:**
```text
41d500df8a2c7e8edca9595a8c576a58bcbccc9ee8043dfc83f027a8a6d058fb
NETWORK ID     NAME      DRIVER    SCOPE
41d500df8a2c   app-net   bridge    local
```

Start two containers on it with `--network`:

**Command:**
```bash
docker run -d --name db  --network app-net alpine sleep 120
docker run -d --name app --network app-net nginx
docker exec db ping -c 2 app
```
**Sample Output:**
```text
PING app (172.19.0.3): 56 data bytes
64 bytes from 172.19.0.3: seq=0 ttl=64 time=0.874 ms
64 bytes from 172.19.0.3: seq=1 ttl=64 time=0.125 ms

--- app ping statistics ---
2 packets transmitted, 2 packets received, 0% packet loss
```

`db` found `app` **by its name**. It can also use the service itself, with the **container's own port** and **no `-p`**:

**Command:**
```bash
docker exec db wget -qO- http://app | head -4
```
**Sample Output:**
```text
<!DOCTYPE html>
<html>
<head>
<title>Welcome to nginx!</title>
```

**Read the diagram:** the two containers are on the same private network. The built-in DNS at `127.0.0.11` turns a name into an IP.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    DB["Container db<br/>asks for app"] -- "1. who is app?" --> DNS["Docker DNS<br/>127.0.0.11"]
    DNS -- "2. 172.19.0.3" --> DB
    DB -- "3. connects to<br/>172.19.0.3 port 80" --> APP["Container app<br/>nginx"]
    classDef c fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef dns fill:#FDEBD0,stroke:#B9770E,color:#000
    classDef app fill:#D5F5E3,stroke:#1E8449,color:#000
    class DB c
    class DNS dns
    class APP app
```

The DNS server's address is inside every container on a user-defined network:

**Command:**
```bash
docker exec db grep nameserver /etc/resolv.conf
```
**Sample Output:**
```text
nameserver 127.0.0.11
```

### 4.1 What a user-defined network gives you

| Feature | Default `bridge` | User-defined bridge |
|---------|------------------|---------------------|
| Containers find each other **by name** | No | **Yes** |
| Isolation from containers on other networks | No (all share it) | **Yes** |
| Connect and disconnect a running container | Limited | **Yes** |
| Recommended for real applications | No | **Yes** |

**Isolation.** A container on another network cannot reach `app`, even though it is on the same host:

**Command:**
```bash
docker run -d --name other alpine sleep 60
docker exec other ping -c 1 -W 2 app
```
**Sample Output:**
```text
ping: bad address 'app'
```

A typical design uses this for **security**: the database sits on a private network, and only the application is on both.

---

## 5. Inspect a network

**Command:**
```bash
docker network inspect app-net --format 'subnet={{(index .IPAM.Config 0).Subnet}} driver={{.Driver}}'
docker network inspect app-net --format '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{"\n"}}{{end}}'
```
**Sample Output:**
```text
subnet=172.19.0.0/16 driver=bridge
app 172.19.0.3/16
db 172.19.0.2/16
```

| Command | Meaning |
|---------|---------|
| `docker network create NAME` | Create a bridge network |
| `docker network ls` | List networks |
| `docker network inspect NAME` | Subnet, containers and settings |
| `docker network connect NET CONTAINER` | Attach a **running** container to a network |
| `docker network disconnect NET CONTAINER` | Detach it |
| `docker network rm NAME` | Delete a network (no containers may use it) |

### 5.1 Connect a running container to another network

**Command:**
```bash
docker run -d --name visitor alpine sleep 120
docker exec visitor ping -c 1 -W 2 app
docker network connect app-net visitor
docker exec visitor ping -c 1 app
```
**Sample Output:**
```text
ping: bad address 'app'
PING app (172.19.0.3): 56 data bytes
64 bytes from 172.19.0.3: seq=0 ttl=64 time=0.607 ms
```

A container can be on **more than one** network. This is how a "web" container sits between a public network and a private one.

### 5.2 Network aliases

A container can have **extra names** on a network. This is useful when an application expects a fixed hostname such as `database`.

**Command:**
```bash
docker run -d --name db2 --network app-net --network-alias database alpine sleep 60
docker exec app getent hosts database
```
**Sample Output:**
```text
172.19.0.4      database
```

---

## 6. The `host` and `none` networks

### 6.1 `--network none`: no network

**Command:**
```bash
docker run --rm --network none alpine ip addr
```
**Sample Output:**
```text
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN qlen 1000
    inet 127.0.0.1/8 scope host lo
```

Only the loopback interface. Nothing can connect in or out. Use it for jobs that process local data and must **never** touch the network.

### 6.2 `--network host`: share the host's network

**Command:**
```bash
docker run --rm --network host alpine hostname
```
**Sample Output:**
```text
devbox
```

The container printed the **host's name** (`devbox` here). It is **not in its own network namespace**. It uses the host's interfaces, and **`-p` does nothing**, because there is nothing to translate.

| | `bridge` | `host` |
|--|---------|--------|
| Own IP address | Yes | No (host's) |
| Port clashes with the host | No | **Yes** |
| Needs `-p` | Yes | No |
| Isolation | Better | Weaker |
| Speed | A little overhead | None |

On **Docker Desktop** (Windows and macOS) the "host" is the hidden Linux VM, not your laptop. `--network host` therefore behaves differently there, and published ports are the reliable way.

---

## 7. Putting it together: a typical layout

A common production layout uses two networks and publishes only the web port.

**Read the diagram:** the database has **no published port** and **no route from outside**. Only the application can reach it.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    U["User<br/>browser"] -- "port 8080<br/>published" --> W["web<br/>nginx"]
    W --> A["api<br/>application"]
    A --> D["db<br/>database"]
    classDef user fill:#E5E7E9,stroke:#566573,color:#000
    classDef pub fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef priv fill:#D5F5E3,stroke:#1E8449,color:#000
    class U user
    class W pub
    class A,D priv
```

| Container | Networks | Published ports |
|-----------|----------|-----------------|
| `web` | `frontend` | `8080:80` |
| `api` | `frontend` and `backend` | none |
| `db` | `backend` | none |

You will build exactly this with Docker Compose in Part 4, where a few lines of YAML replace all these commands.

---

## 8. Clean up

```bash
docker rm -f db app other visitor db2
docker network rm app-net
```

---

## 9. Common mistakes

| Mistake | What happens | Fix |
|---------|--------------|-----|
| Connecting to another container by name on the default bridge | `bad address` | Create a **user-defined network** |
| Using `localhost` to reach another container | `localhost` is **the container itself** | Use the other container's **name** |
| Using the **host port** between containers | Connection refused | Use the **container port** (the right side of `-p`) |
| Hard-coding container IPs | Breaks when containers are recreated | Use names |
| Publishing the database port to the world | The database is open to the internet | Do not publish it. Use a private network |
| Removing a network that has containers | `network ... has active endpoints` | Remove or disconnect the containers first |
| `--network host` on Docker Desktop | It is not your laptop's network | Use `-p` |
| Overlapping subnets with your VPN or LAN | Strange connection failures | Choose a different subnet: `docker network create --subnet 10.20.0.0/24 NAME` |

---

## 10. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Bridge** | A virtual switch on the host that connects containers |
| **Network driver** | The type of a network (`bridge`, `host`, `none`) |
| **Default bridge** | The network every container joins if you do not choose. No name lookup |
| **User-defined network** | A network you create. It has built-in DNS by container name |
| **Gateway** | The address a container sends outside traffic to (the bridge) |
| **NAT** | The host rewrites addresses so containers can reach the outside |
| **Network alias** | An extra DNS name for a container on one network |

---

## 11. Try it yourself

1. Start two containers on the default bridge. Find their IPs with `docker inspect`. Ping one from the other by IP, then by name.
2. Create a network `lab-net`. Start two containers on it. Ping by name.
3. Start a third container **without** `--network`. Can it reach the first two by name? By IP?
4. Run `docker network connect lab-net THIRD`, then try again.
5. Inside a container on `lab-net`, run `cat /etc/resolv.conf`. What is the DNS server?
6. Start nginx on `lab-net` **without** `-p`. From a second container on `lab-net`, run `wget -qO- http://NAME`. Then try from the host with `curl`. What do you see in each case?
7. Run a container with `--network none` and try `ping 8.8.8.8`. Read the result.
8. **Clean up:** remove your containers and `lab-net`.

---

## 12. Quick recap

- Each container has its **own network namespace**, with its own IP, connected to a **bridge** on the host.
- On the **default bridge** containers reach each other **by IP only**, not by name.
- On a **user-defined bridge** Docker provides **DNS by container name**, plus isolation between networks. Use it for real applications.
- Containers talk to each other on the **container port**. No `-p` is needed. `-p` is for traffic **from outside**.
- `host` shares the host's network. `none` has no network.
- Keep databases on a **private** network, and publish only what users must reach.

**Next page:** [14 Cleaning up](14-cleaning-up.md)
