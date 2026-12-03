# The dev tree: one parent for everything

Everything this tooling reads or writes lives under **one directory you choose**: the dev
tree, `ZFIN_DEV_ROOT`. A `zfin-dev.env` file at its root marks it, and `z` finds that file by
walking up from wherever you are, the way git finds `.git`. One host can carry several trees.

There is deliberately **no default**. An absolute default like `/opt/zfin/dev` is a guess
about someone else's machine, and when it is wrong the symptom is a directory appearing
somewhere unexpected rather than an error.

Create it with:

```bash
z scaffold --root /opt/zfin/source_roots/features  # or just `z scaffold` from inside an existing tree
```

It creates what is missing and never clobbers, so it is safe to re-run on a partially
set-up tree. It offers to clone the ZFIN repo into `worktrees/main` (`--clone URL` to skip the
question, `--no-clone` to leave it), and says when that checkout still needs its `docker/.env`.
Make that with `z env init` from inside the checkout: it copies `docker/environment_mac` (or
`_linux`; `--from` picks), points any `DOCKER_*_PATH` that does not exist on this host at the
tree's `mounts/`, and lists what is still worth a look. `--op` fills in the secrets from
1Password (`op inject` of the `.op_tmpl`). `z env set KEY=value` changes one line later.
It writes the tree's `zfin-dev.env`; if you ran it from somewhere that is not
inside the new tree, it says so: `z` finds the tree from inside it, or anywhere with
`ZFIN_DEV_ROOT` exported.
Run `z` with no tree to be found and, on a terminal, it offers to create one.

---

## Recommended structure

```
$ZFIN_DEV_ROOT/                  e.g. /opt/zfin/source_roots/features
├── zfin-dev.env                 marks the tree; its settings (z config)
├── orchestrator/                this tooling, cloned by you; one install serves the host
├── worktrees/                   every ZFIN checkout, side by side
│   ├── main/                    the main checkout: owns .git, holds docker/.env, supplies
│   │                            every stack's base compose file. Cloned by you; keep it on main
│   ├── zfin-10358/              a feature: a linked worktree, named for its ticket
│   └── zfin-10475/
├── seeds/                       captured stacks, restored into new ones (z seed)
│   └── <tag>/
├── archive/                     parked state
│   ├── <ticket>/                a frozen stack's volumes (z feature freeze)
│   ├── sessions/                sidecar session history (z feature session)
│   ├── reports/<ticket>/        a ticket's deliverables, kept after teardown (fleet down)
│   └── handoffs/                supervisor handoffs between sessions (YYYY-MM-DD.md)
├── cache/                       z seed new's staging; safe to delete
├── config/                      tooling configuration beyond zfin-dev.env
│   └── certs/<domain>/          the development TLS certificate (z cert)
└── mounts/                      optional: host paths bind-mounted into containers
    ├── unloads/{db,solr}        DOCKER_DB_UNLOADS_PATH / DOCKER_SOLR_UNLOADS_PATH
    ├── research/                DOCKER_RESEARCH_PATH
    ├── blast/                   DOCKER_BLASTSERVER_BLAST_DATABASE_PATH, DOCKER_ABBLAST_PATH
    ├── downloads/               DOCKER_DOWNLOADS_PATH
    ├── loadUp/                  DOCKER_LOADUP_PATH
    ├── gff3/                    DOCKER_GFF3_PATH
    └── hh_atlas/                DOCKER_HHATLAS_PATH
```

One thing to back up, relocate, or delete.

---

## Worktrees: every checkout side by side

`worktrees/` holds every ZFIN checkout at one depth: the **main checkout**, `worktrees/main`,
and each feature beside it, `worktrees/<ticket>`. These are git's own terms -- the main worktree
owns `.git`, and each feature is a *linked* worktree whose `.git` is a file pointing into it.

That distinction is how the tooling tells them apart: **a feature is a linked worktree with a
provisioned `docker/.env`**. The main checkout has a `docker/.env` too, for its own stack, but
its `.git` is a directory, so `z feature ls` never lists it and `z feature rm main` or
`z feature new main` refuse.

The main checkout's role is to supply every stack's base `docker-compose.yml` and the
`docker/.env` each new feature's starts from. Keep it on `main`: the tooling does not require
it, but whatever branch is checked out there is the compose file every stack uses -- a branch
older than `x-zfin-compose-version` makes `z` refuse until you switch back. `docker/.env` is
untracked, so switching branches leaves it alone. Git allows a branch to be checked out in one
place at a time, so a feature cannot use the branch `main/` currently has.

`z` finds the main checkout by asking git, so this layout is a recommendation: a checkout kept
elsewhere works too, with `ZFIN_DEV_ROOT` exported to name the tree (see Configuration).
Outside any ZFIN checkout but inside the tree -- the tree root, `worktrees/`, `orchestrator/` --
`z` uses `worktrees/main`, so `z feature ls` and the like work from anywhere in the tree.

---

## Configuration

These are **host settings**: how this machine runs the tooling, never kept in a ZFIN checkout's
`docker/.env`. They come from, in order:

1. the process environment, so a one-off `ZFIN_SEED=<tag> z feature new …` changes nothing;
2. the dev tree's `zfin-dev.env` -- this tree's settings;
3. the default.

Nothing is kept outside the tree. To run `z` from outside it, such as from a checkout kept
elsewhere, export `ZFIN_DEV_ROOT` (in your shell's rc file, say).

Manage them with `z config`:

```bash
z config                                   # every setting, its value and where it comes from
z config set ZFIN_ARCHIVE_DIR=/Volumes/backup/zfin-archive     # into this tree's zfin-dev.env
z config unset ZFIN_ARCHIVE_DIR            # back to the default
```

`ZFIN_DEV_ROOT` has no default: it is the tree you are in, or the one exported in your shell.
Everything else derives from it. Override individually only when something must live
elsewhere:

| variable | defaults to | override when |
|---|---|---|
| `ZFIN_WORKTREES_DIR` | `$ZFIN_DEV_ROOT/worktrees` | rarely |
| `ZFIN_CACHE_DIR` | `$ZFIN_DEV_ROOT/cache` | rarely (`z seed new` stages its inputs and worktree here) |
| `ZFIN_SEEDS_DIR` | `$ZFIN_DEV_ROOT/seeds` | **seeds on NFS, or shared between trees** |
| `ZFIN_ARCHIVE_DIR` | `$ZFIN_DEV_ROOT/archive` | **archives on NFS or an external disk** |

The `DOCKER_*_PATH` mounts stay individually configured, because they are often *shared*
with other tooling — Jenkins jobs, Ant tasks, other instances — rather than owned by this
tree. On a laptop, point them under `$ZFIN_DEV_ROOT/mounts`. On a server, leave them at
whatever the organisation already uses.

---

## Published ports

Every published port is an **offset on one address** (`ZFIN_FEATURE_BIND`, default
`127.0.0.1`), the scheme ZFIN's own Linux hosts use (cell publishes 8084/8447/8988/9503 on one
address):

| service | port | |
|---|---|---|
| httpd | `8443 + N` (https), `8080 + N` (http) | the stack's direct URL |
| db | `5432 + N` | Postgres cannot be routed by hostname; GUI clients need a port |
| tomcatdebug | `5000 + N` | JDWP carries no routing information at all |
| jenkins | `9499 + N` | convenience; also reachable at `<stack-url>/jobs` |
| solr | `8984 + N` | admin UI; stacks made before 2026-11-23 hold a compose-picked port in 8983-8992 instead |

`N` is allocated per stack (`ZFIN_PORT_OFFSET` in its `.env`, `--port-offset` to pin it), and
skips any port in those ranges already published on the host. Solr is reached at
`<stack-url>/solr`. Offsets need no loopback aliases, so no `sudo`, and behave the same on macOS
and Linux.

---

## Offloading to NFS or an external disk

`seeds/`, `archive/` and `cache/` can live on other storage, in either of two equivalent ways:

**Override the setting:**

```bash
z config set ZFIN_ARCHIVE_DIR=/Volumes/backup/zfin-archive
z config set ZFIN_SEEDS_DIR=/Volumes/backup/zfin-seeds
```

**Or make the directory a symlink** to it: `ln -s /Volumes/backup/zfin-seeds seeds`. `z` and
the containers it starts follow the link. If the link dangles -- the disk unplugged, the share
not mounted on this host -- `z` stops and says so instead of failing somewhere less obvious, and
`z scaffold` refuses to build around it. `z scaffold` shows each link with its target.

Either way, on macOS the target must be somewhere Docker Desktop shares (Settings → Resources →
File sharing). It shares `/Users`, `/Volumes`, `/private`, `/tmp` and `/var/folders` by default;
anywhere else, such as `/opt`, has to be added there.

**`worktrees/` must be a real directory**, not a symlink: git records each worktree's real
path, while the containers mount it at the path `z` records, and through a symlink the two
differ. To keep worktrees elsewhere, set `ZFIN_WORKTREES_DIR` to the real path.

An archive **at rest** on NFS or USB is fine; never run a database off one. I/O latency and
fsync semantics will corrupt PGDATA.

---

## What is deliberately NOT here

**Credentials.** The Claude sidecar token lives at `~/.zfin/claude-token`
(`ZFIN_CLAUDE_TOKEN_FILE`), under `$HOME` rather than in this tree. (The development TLS
certificate, `z cert`, is the exception: it is in `config/certs/`, its key readable only by
the developer who created it.) On a shared host the dev
tree is group-writable so developers can collaborate on worktrees — a credential there would
hand one person's subscription to everyone with an account.

**Docker volumes.** Per-stack volumes live wherever the Docker daemon keeps them, and cannot
be relocated to NFS -- overlayfs needs a local upper directory, and a database must never run
off NFS regardless. What *can* live there is `seeds/` and `archive/`: ordinary tarballs, and
moving them is the whole point of the feature.

---

## Multiple checkouts on one host

`cache/` and the seeds under `archive/` are **per machine**, not per checkout: a seed is captured
once and restored everywhere. If a host carries several checkouts (`coral`, `cell`), they should
share one `ZFIN_DEV_ROOT` so they share that state -- and so their feature stacks draw port
offsets from one pool.
