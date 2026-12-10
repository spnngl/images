# Architecture

Three kinds of OCI image. The first two are built by CI and pushed,
signed, to `ghcr.io/spnngl/images/<name>:<BASE_VERSION>`, application
images also, unsigned, to Docker Hub,
`docker.io/loladelannoy/<name>:<BASE_VERSION>`:

- **bootc images** (`bootc/`): bootable operating systems. A host boots
  from one and updates by pulling a newer one (`bootc upgrade`). Built
  with `docker buildx bake`; `bootc/build.sh` also turns one into a qcow2
  disk image for the first install, with image-builder.
  `bootc/fedora-coreos/` is the exception: Fedora CoreOS images for
  kubeadm or k3s nodes (two flavors, tags `<major>-v<minor>` and
  `<major>-v<minor>k3s`), tested in VMs before their push, and released as
  disk images (`bootc/fedora-coreos/AGENTS.md`).
- **Application images** (`containers/`): upstream apps the hosts run,
  shell-less (busybox excepted: a shell is its purpose; git, built on
  it: its hooks and aliases need one; buildkit, built on git: it runs
  `git submodule`; and gentoo, a build environment for CI jobs), from a
  Containerfile on `scratch`, a Dalec spec, or a DHI definition. Built with `docker buildx bake`.
- **Kairos images** (`kairos/`): Kubernetes node OS images for Cluster
  API's kubeadm, on Kairos' Hadron, amd64 and arm64. A node boots a disk
  image made from one and is replaced, never upgraded. Built with
  `docker buildx bake`, built and tested by CI (`build-kairos.yml`), not
  yet pushed, and tested in VMs on the developer's host
  (`kairos/AGENTS.md`).

The kinds share no build input: different Bake files, workflows and
rules; bootc and application images share the actions
`.github/actions/bake-*`.

## Lifecycle

1. **Pin:** Renovate tracks every version (base image, upstream
   release, checksum; application images: in `docker-bake.hcl`) and
   proposes bumps (the Debian snapshot and digests on Saturdays).
   Gentoo's stage3 excepted: each build takes the latest.
2. **Build:** on a change, CI builds each platform natively, runs the
   image's tests and structure tests (`structure-test.yaml`), and
   pushes one manifest list per image.
3. **Rebuild:** every Sunday, so images pick up base and package fixes
   under the same tag.
4. **Verify:** CI signs each pushed image with one cosign key; bootc
   hosts refuse an unsigned one (`policy.json`). Scanners check images
   on pull requests and daily.
5. **Upgrade:** a host follows its tag (`bootc upgrade`); a new tag (a
   base major release, a Kubernetes minor release) needs `bootc switch`.

## Layout

Each folder's `AGENTS.md` describes what is inside it.

```
.
├── .agents/skills/             # add-*-image: recipes for a new application image
├── .github/                    # CI workflows
├── .gitattributes              # line endings (LF everywhere) and diff drivers
├── .hadolint.yaml              # hadolint config for every Containerfile
├── .shellcheckrc               # shellcheck config for every script
├── .grype.yaml                 # vulnerability false positives, Grype
├── .trivyignore.yaml           # vulnerability false positives, Trivy
├── cosign.pub                  # signing public key, a symlink into bootc/fedora/
├── renovate.json5              # what Renovate tracks, and how
├── bootc/                      # bootc images, and the build context they share
├── containers/                 # application images, each with its build context
├── kairos/                     # Kairos images, each with its build context
├── policy/                     # conftest policies on every kind's sources
└── output/                     # build results (git-ignored)
```
