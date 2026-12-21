# flate: references

## Sources

- Upstream: `github.com/home-operations/flate` at tag `v<BASE_VERSION>`
  (commit `BASE_CHECKSUM`): `.goreleaser.yaml` (release build:
  `CGO_ENABLED=0`, `-trimpath`, `-s -w -X main.version`, main
  `./cmd/flate`; `checksum.split`: one `.sha256` per archive),
  `cmd/flate/main.go` (`version`, `commit`, `versionString`: an
  unstamped commit keeps `flate --version` at the bare version),
  `Dockerfile` (upstream's own image), `go.mod` (the `go` directive;
  go-git/v6, helm.sh/helm, oras-go, minio-go: remote sources fetched
  in-process), `internal/cli` (`--cache-dir`, `FLATE_CACHE_DIR`),
  `README.md` (local GitRepository source, "What flate renders")

## Decisions

- **Static binary on scratch:** `CGO_ENABLED=0` is upstream's release
  build; flate execs nothing (no `os/exec` outside `*_test.go`: git,
  OCI, Helm repositories and S3 buckets are read in-process) and
  writes nothing unless given a cache directory: a one-shot CLI, no
  volume, no port.
- **Upstream's release build:** `-trimpath` and `-s -w` as
  `.goreleaser.yaml`; the version set as goreleaser sets it
  (`-X main.version`), `main.commit` left unstamped so `flate
  --version` prints the bare pinned version (`cmd/flate/main.go`,
  `versionString` appends a short commit when one is stamped). Built
  from the tag, pinned to its commit by `ADD --checksum`, rather than
  repackaging the release binary: its release splits its checksums,
  one `.sha256` per archive (`checksum.split`), so there is no one
  file whose sha256 Bake could pin for every platform
  (`containers/flux-toolbox/REFERENCES.md` records the same reason),
  and the repository's pattern for standalone images is building from
  the tag anyway (`containers/grype`).
- **Not upstream's image:** upstream publishes one (its `Dockerfile`):
  distroless `static:nonroot`, built from an unpinned checkout, a
  commit stamped into `--version`, no license file. This repository
  pins the tag's commit, ships the license, and keeps the binary
  root's.
- **CA bundle shipped:** remote GitRepository, HelmRepository,
  OCIRepository and Bucket sources are fetched over HTTPS in-process
  (`go.mod`: go-git/v6, helm.sh/helm, oras-go, minio-go); without the
  bundle every TLS fetch fails.
- **Smoke test offline:** the version line, then
  `containers/flux-toolbox`'s flate fixture: a GitRepository whose URL
  is the checkout's remote, with a branch ref, is read from the
  committed files (`README.md`, "What flate renders"); its
  Kustomization substitutes a variable and its HelmRelease renders a
  chart from that source. Nothing is fetched: `example.com` serves no
  repository, so the test runs with `--network=none`.
- **No CMD:** flate without arguments prints its help; there is no
  useful default. Arguments are flate's own
  (`docker run <image> build -p <path>`).
- **Automerge, patch and minor:** the smoke test checks the version
  and renders a real repository — substitution and a chart, what CI
  callers depend on.
- **License:** AGPL-3.0-only (`LICENSE`, version 3, with no "or later"
  notice), shipped in `/usr/share/doc/flate/`.
