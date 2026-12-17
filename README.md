# Public builder image

`deploy/release/Dockerfile.api` compiles `harness-serve` in a build stage that starts `FROM ${BUILDER}`. Production's
default is its private `workshop-gcc15-build:k1-edf8824d`, which exists only on the production control server and also
holds a compiled build tree, so it cannot be published (answer A8 in `docs/deployment/workshop-questions.md`).

Every other server uses this public image instead: the compiler, the pinned third-party sources and nothing of Workshop.
The first release on a new server compiles everything once (about 30 minutes on 2 cores); later releases reuse the
ccache cache mount and recompile only what changed.

| File | What it is |
| --- | --- |
| `Dockerfile.builder` | The image: Ubuntu 24.04, GCC 15 (PPA), cmake, ninja, ccache, mold, jwt-cpp in `/opt/deps`, pinned sources in `/vendor`, empty `/opt/harness`. |
| `fetch-pinned.sh` | Fetches one commit of a dependency and checks it. |
| `check-clean.sh` | Refuses an image that holds Workshop source, a build tree or object files. Run before every push. |
| `publish-builder.yml` | The GitHub Actions workflow for the public repository. |

## One-time setup (needs an owner of the Codecta GitHub organisation)

1. Create a **public** repository `Codecta/workshop-builder` (no template, no licence choice needed beyond what the
   organisation requires).
2. Copy these four files into it, at the top level, and the workflow into `.github/workflows/`:

   ```bash
   git clone git@github.com:Codecta/workshop-builder.git
   cd workshop-builder
   cp <workshop>/deploy/builder/{Dockerfile.builder,fetch-pinned.sh,check-clean.sh,README.md} .
   mkdir -p .github/workflows && cp <workshop>/deploy/builder/publish-builder.yml .github/workflows/
   cp <workshop>/deploy/builder/gitattributes.txt .gitattributes   # keeps the shell scripts on Linux line endings
   git add . && git commit -m "Workshop builder image" && git push
   ```

3. Publish the first version by pushing a tag:

   ```bash
   git tag gcc15-1 && git push origin gcc15-1
   ```

   The workflow builds the image, runs `check-builder-clean`, and pushes `ghcr.io/codecta/workshop-builder:gcc15-1`.
   Its summary page shows the digest (`ghcr.io/codecta/workshop-builder@sha256:...`).
4. Make the package public, once: GitHub → Codecta → Packages → `workshop-builder` → Package settings → Change
   visibility → Public. Without this, servers cannot pull it without a login.
5. Put the digest in each server's `install.json` as `builder_image` (pin by digest, not by tag). The installer writes
   it to `/opt/workshop/server.json`, and the release window's `build.py` passes it as `--build-arg BUILDER=...`.

Nothing here costs money: Actions minutes and GHCR storage are free for public repositories and packages.

## When to publish a new version

- A pin in `cmake/Dependencies.cmake` changes (nlohmann_json, BLAKE3, cpp-httplib, jsoncons, Boost.Regex): change the
  same pin in `Dockerfile.builder`.
- jwt-cpp, GCC or the Ubuntu base changes.

Push a new tag (`gcc15-2`, ...), then update `builder_image` in the servers' `server.json`. Old tags stay, so a server
that has not moved keeps building.

## Checking locally

```bash
docker build -f deploy/builder/Dockerfile.builder -t workshop-builder:check deploy/builder
docker run --rm workshop-builder:check /usr/local/bin/check-builder-clean
```
