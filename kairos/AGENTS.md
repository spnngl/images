# kairos images

Bootable OS images made Kairos images by `kairos-init`, one per
`kairos/<name>/`, described by the `docker-bake.hcl` beside each
Containerfile. Kubernetes comes from Kubernetes' own packages, never a
Kairos provider: the clusters are Cluster API's, with kubeadm. Before a
change, read the image's own `AGENTS.md`.

## Rules

- **Own build context**: the image's folder, with a `.dockerignore`
  listing what it reads.
- **Layers**: one stage per layer, each `FROM` the one before;
  `sysroot/<layer>/` holds the layer's files at their path in the image,
  copied with `COPY --link`.
- **Versions** are `ARG <NAME>_VERSION` without a default, set by the
  Bake target from a variable behind a `# renovate:` comment. A `FROM`
  follows its tag, without a digest.
- **Kairos' bundled configs** (`/system/oem/*.yaml`) the image replaces
  are removed by name, each with its reason; `rm` fails on a missing one,
  so an upstream rename shows.
- **Nodes are replaced, never upgraded**: a disk boots its one active
  system, with no passive slot and no recovery. A new image is a new
  Machine.
- **A release disk is the image alone**: no user, key or config added at
  its build. A test disk gets its key from the test's own config.
- **Bake**: `target "kairos"` (`kairos/docker-bake.hcl`) is every
  target's parent, for its source label. An image's target has
  `tags()` (ghcr.io alone), which `build-kairos.yml` builds, and a
  `<id>-reports` target, the reports it checks; `structure-test.yaml`
  holds what every image's config has. `docker buildx bake -f
  docker-bake.hcl -f kairos/docker-bake.hcl -f kairos/<name>/docker-bake.hcl
  --print` lists an image's targets.
