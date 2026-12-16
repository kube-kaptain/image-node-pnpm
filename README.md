# Image Node Pnpm

Node.js with pnpm already in it, for building JavaScript projects.


## Purpose

A build that fetches its package manager each time is slower, needs the
network for one more thing, and runs whatever that fetch gives it. This image
holds both tools, pinned:

- **Node.js**, from the official image, pinned by digest
- **pnpm**, as its one native program, fetched from the npm registry and
  checked against a checksum in the Dockerfile

Nothing is installed from a package repository, and nothing is run to
install pnpm.

It is for running natively, before an image build, on the machine doing the
build. See
[layer-node-pnpm-build](https://github.com/kube-kaptain/layer-node-pnpm-build),
which does that.


## Versioning

The version is Node's, from the Dockerfile's `FROM` line, plus a build
counter: `24.22.3` produces `24.22.3.1`, `24.22.3.2`, etc.

When raising Node or pnpm, pick a version at least two weeks old. For Node
that means the day the image with that digest was built. For pnpm it is the
day the release was published, and both architectures' checksums change with
it.


## Use

```bash
docker run --rm -v "$(pwd):/work" ghcr.io/kube-kaptain/image/image-node-pnpm:24.22.3.1 pnpm install --frozen-lockfile
```

The working folder is `/work`. pnpm keeps what it fetches in `/pnpm/store`,
inside the container, unless a folder is mounted there.
