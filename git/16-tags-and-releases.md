# Tags and Releases

> **Before this page:** you have finished page [15](15-stash-and-cherry-pick.md). You are on `main`, and the latest commit is "Timeout 90".
>
> **By the end of this page** you can mark releases, share the marks, and use them in builds.

---

## 1. Start with a problem: "which version is in production?"

"The commit starting with `3dde`" is not an answer anyone remembers. You want a name such as **`v1.0.0`** that always points to exactly that commit.

---

## 2. The big idea: a label that stays put

A **tag** is a name for one commit. A **branch moves** when you commit. A **tag does not**.

**Compare the labels:** after a new commit, `main` has moved forward, but the tag `v1.0.0` has stayed where it was.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 25, "padding": 6}}}%%
flowchart LR
    A["Add retry<br/>tag v0.9.0"] -- "later commits" --> B["Timeout 90<br/>tag v1.0.0 stays"]
    B -- "new commit" --> C["Add metrics<br/>main moved here"]
    classDef info fill:#D6EAF8,stroke:#2874A6,color:#000
    classDef ok fill:#D5F5E3,stroke:#1E8449,color:#000
    classDef ask fill:#FCF3CF,stroke:#B7950B,color:#000
    class A info
    class B ok
    class C ask
```

| Type | Stores | Use for |
|------|--------|---------|
| **Lightweight** | Only a name for a commit | Private, temporary marks |
| **Annotated** | Name, tagger, date and message. It can be signed | **Releases** |

---

## 3. Create and list tags

Running `git tag` with no tags prints nothing. Create a lightweight tag on an older commit, and an annotated tag on the current one.

**Command:**
```bash
git tag v0.9.0 HEAD~3
git tag -a v1.0.0 -m "First stable release"
git tag
git tag -n
```
**Sample Output:**
```text
v0.9.0
v1.0.0
v0.9.0          Add retry
v1.0.0          First stable release
```

`-n` shows the tag message, or for a lightweight tag the **commit** message.

**Command:**
```bash
git show v1.0.0 --stat
```
**Sample Output:**
```text
tag v1.0.0
Tagger: Dev Student <dev@example.com>
Date:   Thu Dec 3 00:03:20 2026 +0000

First stable release

commit 3dde70241e49a4b3ad54759eab1274fbbf13353d (HEAD -> main, tag: v1.0.0)
Author: Dev Student <dev@example.com>
Date:   Wed Dec 2 22:53:20 2026 +0000

    Timeout 90

 app.conf | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)
```

See the difference between the types:

**Command:**
```bash
git cat-file -t v1.0.0
git cat-file -t v0.9.0
git tag -l "v1.*"
```
**Sample Output:**
```text
tag
commit
v1.0.0
```

An annotated tag is its own object. A lightweight tag points straight at a commit. `-l` filters by pattern.

---

## 4. Version numbers: semantic versioning

Many projects use **`MAJOR.MINOR.PATCH`**, often written with a leading `v`.

| Part | Raise it when | Example |
|------|---------------|---------|
| **MAJOR** | A change breaks existing users | `1.4.2` to `2.0.0` |
| **MINOR** | A new feature that stays compatible | `1.4.2` to `1.5.0` |
| **PATCH** | A compatible bug fix | `1.4.2` to `1.4.3` |

A pre-release looks like `2.0.0-rc.1`. See [semver.org](https://semver.org/). Git itself does not enforce these rules.

---

## 5. `git describe`: a readable version name

**Command** (on the tagged commit):
```bash
git describe
```
**Sample Output:**
```text
v1.0.0
```

Add another commit.

**Input file** (`metrics2.conf`):
```text
x=1
```

**Command:**
```bash
git add metrics2.conf
git commit -qm "Add metrics2"
git describe
git describe --tags --abbrev=0
git log --oneline v1.0.0..HEAD
```
**Sample Output:**
```text
v1.0.0-1-g5b7f274
v1.0.0
5b7f274 (HEAD -> main) Add metrics2
```

Read `v1.0.0-1-g5b7f274` as: **1** commit after `v1.0.0`, at commit `5b7f274`. The `g` stands for Git. `--abbrev=0` gives only the nearest tag. The last command lists **what is new since the release**.

`git describe` uses **annotated** tags only, unless you add `--tags`.

---

## 6. Tags are not pushed automatically

**Command:**
```bash
git push origin main
git ls-remote --tags origin
```
**Sample Output:**
```text
To ../server.git
   e9c670f..5b7f274  main -> main
```

The branch was pushed, but the list of remote tags is **empty**. Push the tag by name:

**Command:**
```bash
git push origin v1.0.0
git ls-remote --tags origin
```
**Sample Output:**
```text
To ../server.git
 * [new tag]         v1.0.0 -> v1.0.0
d0aff94b8509dc559afee2833220dd3a6a7fe2f4	refs/tags/v1.0.0
3dde70241e49a4b3ad54759eab1274fbbf13353d	refs/tags/v1.0.0^{}
```

The first ID is the tag object. The `^{}` line is the commit it points to.

| Command | Pushes |
|---------|--------|
| `git push origin v1.0.0` | That one tag. **Safest** |
| `git push --follow-tags` | The branch, plus annotated tags on the pushed commits that the server lacks |
| `git push origin --tags` | **All** local tags, including temporary ones |

Add a second release and push all tags:

**Command:**
```bash
git tag -a v1.1.0 -m "Metrics"
git push origin --tags
```
**Sample Output:**
```text
To ../server.git
 * [new tag]         v0.9.0 -> v0.9.0
 * [new tag]         v1.1.0 -> v1.1.0
```

Notice that the lightweight `v0.9.0` went too.

---

## 7. Work from a tag

**Command:**
```bash
git switch --detach v1.0.0
git switch -c hotfix/1.0.1 v1.0.0
```
**Sample Output:**
```text
HEAD is now at 3dde702 Timeout 90
Switched to a new branch 'hotfix/1.0.1'
```

The first command is for **looking** (detached HEAD, page [08](08-branches.md)). The second starts a **branch** for fixing that release. Afterwards: `git switch -q main` and `git branch -qd hotfix/1.0.1`.

---

## 8. Sorting and deleting

Text sorting gets version numbers wrong. Add two more tags to see it.

**Command:**
```bash
git tag v1.10.0
git tag v1.2.0
git tag
git tag --sort=v:refname
```
**Sample Output** (first the default order, then version order):
```text
v0.9.0
v1.0.0
v1.1.0
v1.10.0
v1.2.0
v0.9.0
v1.0.0
v1.1.0
v1.2.0
v1.10.0
```

`--sort=-v:refname` puts the newest version first.

Delete the two practice tags and `v0.9.0`, locally and then on the server:

**Command:**
```bash
git tag -d v1.10.0 v1.2.0
git tag -d v0.9.0
git push origin --delete v0.9.0
```
**Sample Output:**
```text
Deleted tag 'v1.10.0' (was 5b7f274)
Deleted tag 'v1.2.0' (was 5b7f274)
Deleted tag 'v0.9.0' (was aed1290)
To ../server.git
 - [deleted]         v0.9.0
```

> **Do not move or reuse a published release tag.** Others, and your build system, may already have the old one. Release a new version instead.

---

## 9. GitHub Releases

A **GitHub Release** is a web page built on a tag, with notes and downloadable files. (Not run for this page.) On GitHub open **Releases**, choose **Draft a new release**, pick the tag, write notes and publish. With the GitHub CLI: `gh release create v1.0.0 --generate-notes`.

---

## 10. DevOps use cases

**Version a build:**
```bash
VERSION=$(git describe --tags --always)
docker build -t shop:"$VERSION" .
```
`--always` falls back to a short commit ID when no tag is found.

**Run a pipeline only for release tags** (GitHub Actions).

**Input file** (`.github/workflows/release.yml`, part of a workflow, not run for this page):
```yaml
on:
  push:
    tags:
      - 'v*.*.*'
```

**Release notes** between two releases:
```bash
git log --pretty=format:"- %s" v1.0.0..v1.1.0
```

> **CI trap:** many CI checkouts are shallow and have **no tags**, so `git describe` fails or gives the wrong name. With `actions/checkout`, set `fetch-depth: 0` to get full history and tags.

---

## 11. Common mistakes at a glance

Reusing a tag name:

**Command:**
```bash
git tag -a v1.0.0 -m again
```
**Sample Output:**
```text
fatal: tag 'v1.0.0' already exists
```

| What you did | What goes wrong | Fix |
|--------------|-----------------|-----|
| Tagged but did not push | Others cannot see the tag | `git push origin <tag>` |
| Used `--tags` casually | Temporary tags are published | Push by name |
| Tagged the wrong commit | The release points to the wrong code | If not pushed, delete and recreate. If pushed, release a new version |
| Used a lightweight tag for a release | No author, date or message | Use `-a` |

---

## 12. Words to remember

| Word | Simple meaning |
|------|----------------|
| **Tag** | A fixed name for a commit |
| **Annotated tag** | A tag with its own details and message |
| **Semantic versioning** | `MAJOR.MINOR.PATCH` rules |
| **Release** | A published version |

---

## 13. Try it yourself

1. Create an annotated tag and inspect it with `git show`.
2. What would the next version be after `v2.3.4` for a bug fix? For a breaking change?
3. Push a tag to your practice server and confirm it with `ls-remote`.

<details>
<summary>Answer for exercise 2</summary>

`v2.3.5` for a compatible bug fix, `v3.0.0` for a breaking change.
</details>

---

## 14. Quick recap

- Use **annotated** tags for releases.
- Tags need to be **pushed**.
- `git describe` builds version names.
- Never move a published release tag.

**Next page:** [17 Recovery and debugging](17-recovery-and-debugging.md)
