# How Git Works Inside

> **Before this page:** you can commit, branch and tag. This page is **optional**.
>
> **By the end of this page** you know what a commit and a branch really are, and why many Git commands behave the way they do.

---

## 1. Start with a question: why is a branch so cheap?

Creating a branch in a huge project takes almost no time. Git cannot be copying all the files. So what **is** it doing? Open the box and look.

> You will **read** inside `.git`. Do not edit or delete files there by hand.

---

## 2. The big idea: four kinds of objects

Git stores your history as **objects**. Each has an ID calculated from its content.

| Object | Holds | Picture |
|--------|-------|---------|
| **Blob** | The contents of a file, **without its name** | A page |
| **Tree** | A folder: names, modes and the IDs of blobs and other trees | A table of contents |
| **Commit** | One tree, parent commits, author, committer and message | A signed cover sheet |
| **Tag** | A name, a message and a pointer to another object. Used by annotated tags | A certificate |

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    B["Branch main<br/>holds an ID"] --> C["Commit<br/>message and author"]
    C -- "tree" --> T["Tree<br/>file names"]
    T -- "app.conf" --> F["Blob<br/>file contents"]
    classDef ask fill:#FCF3CF,stroke:#B7950B,color:#000
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    class B ask
    class C,T,F info
```

---

## 3. Do this with me: follow one commit down

Work in an empty practice folder.

**Command:**
```bash
git init -q inside-demo
cd inside-demo
```

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
PORT=8080
```

**Command:**
```bash
git add app.conf
git commit -qm "Add app config"
git rev-parse HEAD
```
**Sample Output:**
```text
1813ef6e794eb6a50c8f0a225483182648a0aa91
```

`git cat-file -t` shows an object's **type**, and `-p` prints its content. First, the commit:

**Command:**
```bash
git cat-file -t HEAD
git cat-file -p HEAD
```
**Sample Output:**
```text
commit
tree ec0cba8d246088020a044ffe64c5826d77f74dff
author Dev Student <dev@example.com> 1796001200 +0000
committer Dev Student <dev@example.com> 1796001200 +0000

Add app config
```

It names a **tree**. `HEAD^{tree}` means "the tree of this commit":

**Command:**
```bash
git cat-file -p 'HEAD^{tree}'
```
**Sample Output:**
```text
100644 blob 25241b73a372f72529115704bdd0a03940374f54	app.conf
```

The tree has the file name, its mode and a **blob** ID. `HEAD:app.conf` means "that file in this commit":

**Command:**
```bash
git rev-parse HEAD:app.conf
git cat-file -t HEAD:app.conf
git cat-file -p HEAD:app.conf
```
**Sample Output:**
```text
25241b73a372f72529115704bdd0a03940374f54
blob
PORT=8080
```

You walked from commit, to tree, to blob.

---

## 4. The ID comes from the content

`git hash-object` calculates the ID that content would get.

**Command:**
```bash
git hash-object app.conf
echo "PORT=8080" | git hash-object --stdin
echo "PORT=9090" | git hash-object --stdin
```
**Sample Output:**
```text
25241b73a372f72529115704bdd0a03940374f54
25241b73a372f72529115704bdd0a03940374f54
cf601707984107a6d01d73f6facdc9c8b63fce79
```

The same content gives the **same ID**, whatever the file name. Different content gives a different one.

So two identical files share **one** blob:

**Command:**
```bash
cp app.conf copy.conf
git add copy.conf
git commit -qm "Add a copy"
git cat-file -p 'HEAD^{tree}'
```
**Sample Output:**
```text
100644 blob 25241b73a372f72529115704bdd0a03940374f54	app.conf
100644 blob 25241b73a372f72529115704bdd0a03940374f54	copy.conf
```

Both names point to the same blob.

---

## 5. A commit is a snapshot, not a list of changes

Change one file.

Let's say we have this file `app.conf`:

**Input file** (`app.conf`):
```text
PORT=9090
```

**Command:**
```bash
git commit -qam "Change port"
git ls-tree HEAD~1
git ls-tree HEAD
```
**Sample Output:**
```text
100644 blob 25241b73a372f72529115704bdd0a03940374f54	app.conf
100644 blob 25241b73a372f72529115704bdd0a03940374f54	copy.conf
100644 blob cf601707984107a6d01d73f6facdc9c8b63fce79	app.conf
100644 blob 25241b73a372f72529115704bdd0a03940374f54	copy.conf
```

Each commit's tree describes **all** the files. The unchanged `copy.conf` keeps the same blob ID, so nothing new is stored for it. The changed `app.conf` has a new blob.

When you run `git diff` or `git show`, Git **calculates** the differences by comparing trees.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    O["Older commit"] -- "app.conf" --> A["Blob<br/>PORT=8080"]
    O -- "copy.conf" --> A
    N["Newer commit"] -- "app.conf" --> B["Blob<br/>PORT=9090"]
    N -- "copy.conf" --> A
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    class O,N,A info
    class B ok
```

(The picture skips the trees between commits and blobs.) To save disk space, Git can later **pack** objects and store some as differences. That changes how they are stored, not what they mean.

Each new commit also records its **parent**:

**Command:**
```bash
git cat-file -p HEAD
```
**Sample Output:**
```text
tree 31f93ff7b0327389221b2dda20e36d24c4abaae4
parent 5bed33be68c978314b49689e0aeb4d93a7065ac1
author Dev Student <dev@example.com> 1796004800 +0000
committer Dev Student <dev@example.com> 1796004800 +0000

Change port
```

The parent's ID is part of this commit's content. So if an old commit changes, it gets a new ID, and **every commit after it** must change too. That is why [rebase](14-rebase.md) and [history clean-up](21-leaked-secrets.md) create new IDs.

---

## 6. Branches, `HEAD` and tags are references

**Command:**
```bash
cat .git/HEAD
cat .git/refs/heads/main
git rev-parse HEAD
```
**Sample Output:**
```text
ref: refs/heads/main
682f10508f48b52d18af0cc3a64538884b83a34b
682f10508f48b52d18af0cc3a64538884b83a34b
```

`HEAD` names a branch. The branch is a **file holding one commit ID**. Creating a branch writes another small reference. No files are copied.

**Command:**
```bash
git branch experiment
cat .git/refs/heads/experiment
```
**Sample Output:**
```text
682f10508f48b52d18af0cc3a64538884b83a34b
```

> Git may also store references together in a file called `.git/packed-refs`, so a branch does not always have its own file. Newer Git versions have other storage formats too. In scripts, use `git rev-parse` or `git for-each-ref`, not `cat`.

An annotated tag adds one more object:

**Command:**
```bash
git tag -a v1.0.0 -m "First release"
git cat-file -t v1.0.0
git cat-file -p v1.0.0
```
**Sample Output:**
```text
tag
object 682f10508f48b52d18af0cc3a64538884b83a34b
type commit
tag v1.0.0
tagger Dev Student <dev@example.com> 1796007200 +0000

First release
```

---

## 7. Where objects live

A new object is usually saved in a folder named with the **first two** characters of its ID. The rest is the file name.

**Command:**
```bash
id=$(git rev-parse HEAD:app.conf)
echo "$id"
ls ".git/objects/${id:0:2}"
git count-objects -v
```
**Sample Output:**
```text
cf601707984107a6d01d73f6facdc9c8b63fce79
601707984107a6d01d73f6facdc9c8b63fce79
count: 9
size: 36
in-pack: 0
packs: 0
size-pack: 0
prune-packable: 0
garbage: 0
size-garbage: 0
```

The files are compressed, so `cat` shows unreadable data. Use `git cat-file`.

---

## 8. What this explains

| You saw earlier | Because |
|-----------------|---------|
| Branching is fast | A branch is only a reference to a commit |
| Deleting a branch often does not lose work at once | The commits remain until nothing refers to them and Git cleans them up |
| `reflog` can rescue commits | It remembers IDs that references pointed to |
| Rebase gives new IDs | The parent is part of the commit |
| A deleted secret is still there | Older commits still point to its blob |
| A large deleted file still costs space | Its blob is still reachable from history |
| An empty folder is not committed | Trees are built from the files Git tracks |

---

## 9. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Object** | One stored item in Git |
| **Blob** | File contents |
| **Tree** | A folder listing |
| **Reference** | A name that points to an ID |
| **Reachable** | You can get to it by following references |

---

## 10. Try it yourself

1. Rename `copy.conf` with `git mv` and commit. Does the blob ID change? Check with `git ls-tree HEAD`.
2. Put a file inside a folder and commit. What type does `git ls-tree HEAD` show for the folder?
3. In your own words: why can Git not change a commit's message without changing its ID?

<details>
<summary>Answers</summary>

1. No. The content is the same. Only the name in the tree changed.
2. `tree`.
3. The message is part of the commit's content, and the ID is calculated from the content.
</details>

---

## 11. Quick recap

- **Blob, tree, commit, tag.** IDs come from content.
- Each commit is a **snapshot** with links to its parents.
- Branches and tags are **names** for IDs.
- Many Git behaviours follow from these two ideas.

**You have finished the series.** Keep the [cheat sheet](cheatsheet.md) close, and return to the [series index](README.md).
