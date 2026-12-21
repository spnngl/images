# flux-toolbox

A shell toolbox for Flux: `flux` (with its `schema` plugin),
`flux-operator`, `dyff`, `flate`, `poutine`, `kustomize`, `kubectl`, `helm`,
`sops`, `kyverno`, `cog` (cocogitto) and `nu` (nushell, with its plugins) on
this repository's git image (git, `ssh`, busybox). For CI jobs and
Kubernetes jobs that render, validate, diff or apply what Flux deploys,
check its policies and commit messages, scan its pipelines, and scripts that bootstrap it.
Runtime contract: the Containerfile's header.
Upstream sources and the reason for each choice:
[REFERENCES.md](REFERENCES.md).

## Rules

- **Upstream's release binaries, not builds:** each archive is checked
  against its release's checksum file, which Bake pins. sops is built
  from its tag (Bake pins the commit) with `containers/kustomize`'s Go,
  its modules as tagged: its release binary keeps the Go it was released
  with, and so its fixed vulnerabilities. cocogitto is built
  from its tag (Bake pins the commit) with `containers/garage`'s Rust,
  on musl, static: its release has no checksum file, and its aarch64
  Linux build is glibc's, dynamic. kubectl and helm, which have no
  GitHub release binary, come from `containers/kubectl` and
  `containers/kustomize`; dyff, flate and poutine, already built from
  their tags there, from `containers/dyff`, `containers/flate` and
  `containers/poutine` (poutine's release does have a checksum file: one
  build of each tool in the repository wins); git, `ssh` and
  busybox from `containers/git`, the base.
- **Every program static:** the git image has no C library. The build
  stage runs on it, so a dynamic binary fails the smoke test. A new tool
  ships a static Linux build, or stays out.
- **Nushell's plugins: all but upstream's examples and test fixtures**
  (`example`, `custom_values`, `stress_internals`). Shipped, not
  registered: a plugin registry is user state, under `HOME`.
- **poutine's version check stays off:** `POUTINE_DISABLE_VERSION_CHECK=1`
  is set here too, not only in its image (this image copies the
  binary, not the image's environment): `HOME` is `/tmp`, and without it
  every poutine command calls upstream's server.
- **flux's plugins outside `HOME`:** in `/usr/libexec/flux/plugins`,
  which `FLUXCD_PLUGINS` names; `HOME` is `/tmp`, empty at runtime.
- **Done when** the build and its structure test pass: the build stage checks every archive,
  runs each program at its pinned version (helm: its major), generates
  manifests offline (flux, flux-operator, kubectl), validates manifests
  against a schema extracted from a CRD (flux-schema, through `flux`),
  applies a ValidatingAdmissionPolicy to that CRD's kind, offline, and
  gets one pass and one failure (kyverno), accepts a conventional commit
  message and refuses another (cog), renders a chart (helm), encrypts
  and decrypts a file (sops), builds a kustomization and compares it
  byte for byte, diffs two YAML files and checks the exit-code contract
  (dyff), flags a `pull_request_target` workflow that checks out the
  pull request's head and runs `npm install` (exit 10) and passes a
  clean one (poutine), renders a Flux repository from its commit (flate:
  substitution, a local chart), and loads and uses each nushell plugin;
  the structure test runs each program at its image path.

## Updates

flux, flux-schema, flux-operator, kustomize, sops, kyverno,
cocogitto and nushell automerge minor and patch releases when the build
passes, majors by hand; Renovate rewrites the pinned checksum file's
sha256 (sops, cocogitto: the tag's commit) with the version. dyff,
flate and poutine follow `containers/dyff`'s, `containers/flate`'s and
`containers/poutine`'s releases (their `FROM` lines), automerged minor
and patch too, by `renovate.json5`'s rule — the smoke test diffs,
renders and scans with them.
Go follows `containers/kustomize`'s `golang` `FROM`
line, the same tag and digest, which Renovate updates in both; Rust
follows the other images' `rust` `FROM` line (`containers/garage`'s),
and the Debian snapshot the repository's. A cocogitto release whose
crates need a newer Rust fails the build until that `rust` has it. A flux
update changes the tag; another tool's rebuilds the same tag. git,
kubectl and helm follow `containers/git`'s, `containers/kubectl`'s and
`containers/kustomize`'s releases (their `FROM` lines, not automerged);
a Helm major there fails the smoke test here until it checks the new
major. Release notes:
<https://github.com/fluxcd/flux2/releases>,
<https://github.com/fluxcd/flux-schema/releases>,
<https://github.com/controlplaneio-fluxcd/flux-operator/releases>,
<https://github.com/homeport/dyff/releases>,
<https://github.com/home-operations/flate/releases>,
<https://github.com/boostsecurityio/poutine/releases>,
<https://github.com/kubernetes-sigs/kustomize/releases>,
<https://github.com/getsops/sops/releases>,
<https://github.com/kyverno/kyverno/releases>,
<https://github.com/cocogitto/cocogitto/releases>,
<https://github.com/nushell/nushell/releases>.
