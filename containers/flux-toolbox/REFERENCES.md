# flux-toolbox: references

## Sources

- flux: `github.com/fluxcd/flux2`, release `v<BASE_VERSION>`:
  `flux_<version>_checksums.txt`, `flux_<version>_linux_<arch>.tar.gz`,
  `LICENSE` (at the tag); plugin discovery: `internal/plugin/discovery.go`
  (`PluginDir`, `FLUXCD_PLUGINS`, `Discover`), `cmd/flux/plugin.go`
  (`registerPlugins`)
- flux-schema: `github.com/fluxcd/flux-schema`, release
  `v<FLUX_SCHEMA_VERSION>`: `flux-schema_<version>_checksums.txt`,
  `flux-schema_<version>_linux_<arch>.tar.gz` (with `LICENSE`);
  `.goreleaser.yml` (`CGO_ENABLED=0`), `internal/validator/defaults.go`
  (`DefaultSchemaLocation`), `docs/custom-schema-catalog.md`
- flux-operator: `github.com/controlplaneio-fluxcd/flux-operator`,
  release `v<FLUX_OPERATOR_VERSION>`:
  `flux-operator_<version>_checksums.txt`,
  `flux-operator_<version>_linux_<arch>.tar.gz` (with `LICENSE`)
- dyff: `containers/dyff`'s image, `/usr/bin/dyff` and
  `/usr/share/doc/dyff/LICENSE` (`github.com/homeport/dyff` at its
  pinned tag, built there); `--set-exit-code`: 1 on a difference, 0 on
  none
- flate: `containers/flate`'s image, `/usr/bin/flate` and
  `/usr/share/doc/flate/LICENSE` (`github.com/home-operations/flate` at
  its pinned tag, built there); its `README.md` (local GitRepository
  source, `--cache-dir`/`FLATE_CACHE_DIR`, in memory without)
- poutine: `containers/poutine`'s image, `/usr/bin/poutine` and
  `/usr/share/doc/poutine/LICENSE` (`github.com/boostsecurityio/poutine`
  at its pinned tag, built there); `--fail-on-violation`: exit 10 on a
  finding; `POUTINE_DISABLE_VERSION_CHECK`; `GH_TOKEN`/`GL_TOKEN` for a
  remote scan
- kustomize: `github.com/kubernetes-sigs/kustomize`, release
  `kustomize/v<KUSTOMIZE_VERSION>`: `checksums.txt`,
  `kustomize_v<version>_linux_<arch>.tar.gz`, `LICENSE` (at the tag)
- kyverno: `github.com/kyverno/kyverno`, release `v<KYVERNO_VERSION>`:
  `checksums.txt`, `kyverno-cli_v<version>_linux_<x86_64|arm64>.tar.gz`
  (`kyverno`, `LICENSE`); `.goreleaser.yml` (`CGO_ENABLED=0`,
  `-X .../pkg/version.BuildVersion`), `cmd/cli/kubectl-kyverno/commands/apply`
  (`--crd-paths`, exit 1 on a failure)
- cocogitto: `github.com/cocogitto/cocogitto`, tag `<COCOGITTO_VERSION>`
  (commit `COCOGITTO_CHECKSUM`), with its `LICENSE`;
  `.github/workflows/Deploy.yaml` (release targets: x86_64 musl,
  aarch64 gnu; `cargo build --release --locked`; no checksum file),
  `Cargo.lock`, `crates/cocogitto/src/bin/cog/main.rs` (`Verify`:
  `get_committer().unwrap()` in a git repository); Rust:
  `containers/garage`'s `rust` image
- nushell: `github.com/nushell/nushell`, release `<NUSHELL_VERSION>`:
  `SHA256SUMS`, `nu-<version>-<x86_64|aarch64>-unknown-linux-musl.tar.gz`
  (`nu`, its plugins, `LICENSE`)
- sops: `github.com/getsops/sops`, tag `v<SOPS_VERSION>` (commit
  `SOPS_CHECKSUM`), with its `LICENSE`; `.goreleaser.yaml`
  (`binary-linux`: `CGO_ENABLED=0`, `-trimpath`, `-mod=readonly`,
  `-X .../version.Version`), `version/version.go` (`PrintVersion`),
  `go.mod` (`filippo.io/age`, whose `cmd/age-keygen` the smoke test
  builds); Go: `containers/kustomize`'s `golang` image
- helm: `containers/kustomize`'s image, `/usr/bin/helm` and
  `/usr/share/doc/helm/LICENSE` (`github.com/helm/helm` at
  `v<HELM_VERSION>`, built there)
- Renovate: `lib/modules/datasource/github-release-attachments/index.ts`
  (`getDigest`, `findDigestAsset`, `mapDigestAssetToRelease`)
- Docs: <https://fluxcd.io/flux/cmd/>,
  <https://fluxcd.control-plane.io/operator/cli/>,
  <https://www.nushell.sh/book/plugins.html>

## Decisions

- **A shell, against the rule of `containers/AGENTS.md`:** a toolbox is
  run interactively or by scripts; `/bin/sh` is the default command,
  the git image's entrypoint (`git`) reset.
- **`FROM` the git image:** Flux's sources are git repositories, and the
  git image is static git, `ssh`, a CA bundle and busybox (shell,
  coreutils, passwd with 65532). It is also the build stage: busybox has
  `sha256sum` and `tar`, and every binary is tested on the system it
  ships on, with no C library.
- **Release binaries, not built:** each is static (Go's; nushell's
  `*-unknown-linux-musl` build), checked against upstream's checksum
  file. Building five projects from source would be six toolchains for
  the same binaries.
- **sops built, not its release binary:** that binary ships the Go it
  was released with: a critical vulnerability of Go's standard library,
  fixed since, failed the image scan (GO-2026-6612, sops 3.13.3 built
  with Go 1.26.5) until sops' next release. Built from the tag as
  upstream's release is (`.goreleaser.yaml`), with its modules as
  tagged, as `containers/kustomize` builds kustomize and Helm, and on
  the same `golang` image (tag and digest), so that Renovate updates
  both at once. Renovate's `github-tags` datasource pins the tag's
  commit, `ADD --checksum` checks it.
- **dyff, flate and poutine from their images:** `containers/dyff`,
  `containers/flate` and `containers/poutine` already build them from
  their tags (dyff's and flate's releases have no checksum file Bake
  could pin for every platform: flate splits its checksums, one
  `.sha256` per archive — each image's `REFERENCES.md`; poutine's has
  `checksums.txt`, but one build of each tool in the repository wins),
  smoke-test them and automerge their releases; the `FROM` digests pin
  them here, as helm's does, and `renovate.json5`'s rule automerges
  their minor and patch bumps. Building them again here would be a
  second copy of the same decision. Their versions are the images'
  tags: the smoke test runs them bare (`dyff version`,
  `flate --version`, `poutine version`), as kubectl's.
- **kyverno from its release:** static (Go's, `CGO_ENABLED=0`), checked
  against `checksums.txt` like flux's. Its archives name amd64
  `x86_64`. `kyverno apply` with `--crd-paths` evaluates a
  ValidatingAdmissionPolicy offline, on a CRD's kind too, and exits 1
  on a failure; the smoke test applies one to the kind flux-schema's
  test defines. It writes nothing under `HOME`.
- **cocogitto built, not its release binary:** its release has no
  checksum file Bake could pin, and its aarch64 Linux build is glibc's,
  dynamic (`aarch64-unknown-linux-gnu`): it would not run on the git
  image. Built from the tag as upstream's release is (`cargo build
  --release --locked`), on musl for both platforms, which rustup's
  targets link statically, and with `cargo auditable` so that the scans
  see its crates. On the `rust` image (tag and digest) and Debian
  snapshot of `containers/garage`, which also gives `musl-gcc` for its
  vendored C (libgit2, zlib). Renovate's `github-tags` datasource pins
  the tag's commit; `extractVersion` keeps its bare `<x.y.z>` tags,
  not the crates' (`cocogitto-<x.y.z>`, ...).
- **`cog verify` in a git repository needs git's `user.name`:** it
  reads the committer (`get_committer().unwrap()`) and panics (exit
  134) without one; outside a repository it does not. The image sets
  none: `git config --global user.name ...` (`HOME` is `/tmp`) before
  it. The smoke test runs it outside a repository and checks that a
  refusal exits 1.
- **flate's smoke test, offline:** a GitRepository whose URL is the
  checkout's remote, with a branch ref, is read from the committed
  files (`README.md`, "What flate renders"); its Kustomization
  substitutes a variable and its HelmRelease renders a chart from that
  source. Nothing is fetched: `example.com` serves no repository.
- **poutine's smoke test, offline:** two workflows scanned by path
  (`analyze_local`; the folder has no `.poutine.yml`): a
  `pull_request_target` one checking out the pull request's head
  (`allow-unsafe-pr-checkout`, else poutine assumes the action's own
  guard) then running `npm install` exits 10 with `--fail-on-violation`
  and reports `untrusted_checkout_exec`; a clean one exits 0. The JSON
  report names every rule under `"rules"`: the finding's `"rule_id"` is
  what is checked.
- **`POUTINE_DISABLE_VERSION_CHECK=1`:** without it poutine calls its
  server at every command and writes an instance id under `HOME`
  (`/tmp`), state a runtime may not keep. As in `containers/poutine`.
- **dyff's smoke test:** one change between two YAML files:
  `--set-exit-code` exits 1 on the difference, 0 on none (what CI
  relies on), and the report names the value change.
- **kubectl from `containers/kubectl`:** Kubernetes publishes it on
  `dl.k8s.io`, not as a GitHub release; the image is already a static
  build, with its vendored code's licenses.
- **helm from `containers/kustomize`:** Helm publishes its binaries on
  `get.helm.sh`; its GitHub releases hold only signatures, so Renovate's
  `github-release-attachments` has no checksum file to pin. The
  kustomize image already builds Helm's current major from its tag,
  static, for its `helmCharts` generator; its `FROM` digest pins it.
  The smoke test checks the major (Helm 4), the version being that
  image's.
- **flux-schema in `/usr/libexec/flux/plugins`, named by
  `FLUXCD_PLUGINS`:** flux runs `flux-<name>` from that folder as `flux
  <name>`, else from `~/.fluxcd/plugins`, under `HOME`, which is `/tmp`,
  empty or a tmpfs at runtime. A folder of its own, not `/usr/bin`:
  flux would take `flux-operator` for a plugin (`flux operator`). flux
  needs the binary alone, not the receipt `flux plugin install` writes
  beside it. Root's: `flux plugin install` needs `FLUXCD_PLUGINS` set
  to a writable folder. `flux schema validate` reads schemas from
  flux-schema's catalog on GitHub by default (`DefaultSchemaLocation`),
  caching them in memory only: it writes nothing under `HOME`.
- **sops' smoke test key:** sops makes no age key, so the sops stage
  also builds `age-keygen`, from the age sops requires (no other
  version, no other download); the build stage makes a fresh pair with
  it. Neither ships: no key in the repository (its secret scan flags
  one, even a public test key), nor `age-keygen` in the image.
- **kustomize from its release, not `containers/kustomize`:** its
  release binary is static and checked like the others; only Helm, with
  no release binary to pin, comes from that image. `kubectl kustomize`
  embeds the kustomize its Kubernetes release vendors, often an older
  one, hence the standalone one.
- **Renovate: `github-release-attachments`, the checksum file's
  sha256:** the datasource looks a release up by its tag
  (`releases/tags/<tag>`), so Bake holds the full tag (`v<BASE_VERSION>`,
  `kustomize/v<KUSTOMIZE_VERSION>`) and the build strips the prefix. It finds the
  pinned digest among the release's assets (small files are read for
  checksum lines, others hashed) and, on update, hashes the asset whose
  name has the new version. Pinning the checksum file, not each archive,
  keeps one digest per tool for every platform; `ADD --checksum` checks
  it, `sha256sum -c` checks each archive against it. kustomize's
  `regex:` versioning skips its libraries' tags (`api/`, `kyaml/`,
  `cmd/config/`). `renovate.json5`'s three-day wait covers the
  datasource.
- **Licenses not pinned:** flux's and kustomize's archives have none;
  each comes from `raw.githubusercontent.com` at the tag, text only.
- **Nushell's plugins:** `formats`, `gstat`, `inc`, `polars`, `query`,
  upstream's own. `example`, `custom_values` and `stress_internals` are
  examples and test fixtures. Not registered: `plugin add` writes the
  registry under `HOME` (`/tmp`), state a runtime may not keep.
- **Tag: flux's version:** the image is Flux's toolbox; another tool's
  update rebuilds it.
- **UID 65532, `HOME` `/tmp`:** the git image's user; kubectl, helm and
  nushell write their caches and configuration under `HOME`. flate
  keeps its cache in memory unless given one (`--cache-dir`,
  `FLATE_CACHE_DIR`).
- **Automerge:** the smoke test runs each program at its version and
  does real, offline work with each.
- **Licenses:** flux `Apache-2.0`, flux-schema `Apache-2.0`,
  flux-operator `AGPL-3.0-only`, dyff `MIT`, poutine `Apache-2.0`, flate `AGPL-3.0-only` (its
  `LICENSE`,
  version 3, with no "or later" notice), kustomize `Apache-2.0`, helm
  `Apache-2.0`, sops `MPL-2.0`, kyverno `Apache-2.0`, cocogitto `MIT`,
  nushell `MIT`, kubectl `Apache-2.0` (its
  vendored code's in `/usr/share/doc/kubectl/`), all in
  `/usr/share/doc/<name>/`; git `GPL-2.0-only`, OpenSSH `SSH-OpenSSH`
  and busybox `GPL-2.0-only` from the base.
