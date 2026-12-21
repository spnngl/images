# dyff: references

## Sources

- Upstream: `github.com/homeport/dyff` at tag `v<BASE_VERSION>`:
  `.goreleaser.yml` (release build: `CGO_ENABLED=0`, `-trimpath`,
  ldflags, main `./cmd/dyff/main.go`; `checksums.txt` for every
  platform), `internal/cmd/version.go` (the version variable, `dyff
  version`), `internal/cmd/root.go` (the command names itself after its
  executable), `internal/cmd/common.go` (`--set-exit-code`: 0 no
  difference, 1 differences, 255 error; `--omit-header`), `README.md`
  (`KUBECTL_EXTERNAL_DIFF="dyff between --omit-header
  --set-exit-code"`)
- `github.com/gonvenience/ytbx` (`input.go`: inputs loaded from files,
  HTTPS URLs or stdin)

## Decisions

- **Static binary on scratch:** `CGO_ENABLED=0` is upstream's release
  build; dyff execs nothing (no `os/exec` under `cmd/`, `internal/`,
  `pkg/`) and writes nothing: a one-shot CLI, no volume, no port, no
  environment.
- **Upstream's release build:** `-trimpath` and `-s -w` as
  `.goreleaser.yml`; the version set as goreleaser sets it
  (`-X github.com/homeport/dyff/internal/cmd.version`);
  `-extldflags '-static'` left out (a no-op without cgo). Built from
  the tag, pinned to its commit by `ADD --checksum`, rather than
  repackaging the release binary: the repository's pattern for
  standalone images (`containers/grype`), and the build stage is where
  the smoke test runs anyway.
- **CA bundle shipped:** inputs can be HTTPS URLs
  (`gonvenience/ytbx`, `input.go`, `http.Get`); without the bundle
  every TLS input fails.
- **Smoke test offline:** the version line, a diff of one changed value
  (`--set-exit-code` exits 1, the human report says "value change"),
  identical inputs (exit 0), and a JSON document converted to YAML
  (`dyff yaml`). The diff logic is transport-independent: a URL input
  exercises the same code once loaded, so the test runs with
  `--network=none`, like every step that needs no network
  (`containers/trivy`).
- **No CMD:** dyff without arguments prints its help; there is no
  useful default. Arguments are dyff's own
  (`docker run <image> between <from> <to>`).
- **Automerge, patch and minor:** the smoke test runs a real diff and
  checks the exit-code contract, which is what callers (CI jobs,
  `KUBECTL_EXTERNAL_DIFF`) depend on.
- **License:** MIT (`LICENSE` at the repository root), shipped in
  `/usr/share/doc/dyff/`.
