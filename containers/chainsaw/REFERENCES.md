# chainsaw: references

## Sources

- Upstream: `github.com/kyverno/chainsaw` at tag `v<BASE_VERSION>`:
  `.goreleaser.yaml` (release build: `CGO_ENABLED=0`, `-trimpath`,
  ldflags, the root main package; `kos` builds upstream's image on
  `cgr.dev/chainguard/kubectl:latest-dev`), `pkg/version/version.go`
  (`BuildVersion`; time and commit from the `vcs.time` and
  `vcs.revision` build settings), `pkg/commands/version/command.go`
  (`chainsaw version`: three lines, no `--version` flag),
  `pkg/commands/test/command.go` (`--no-cluster`),
  `pkg/engine/operations/script/operation.go` (`sh -c`, the shell
  overridable per step, a temporary kubeconfig),
  `pkg/engine/operations/command/operation.go` (execs the entrypoint),
  `pkg/commands/lint` (`chainsaw lint test`)
- Operations: `website/docs/operations/{script,command}.md`;
  `website/docs/configuration/options/no-cluster.md`;
  `testdata/e2e/examples/script-env` (a test run with `--no-cluster`)

## Decisions

- **Busybox base, not scratch:** the only `os/exec` users are the
  `script` operation (`sh -c`) and the `command` operation (any
  entrypoint). A chainsaw without a shell fails most real suites at
  runtime. Upstream's image has the same contents (a shell and kubectl).
  This is the repository's Shell-less exception, as `containers/git`.
- **kubectl shipped:** the usual `command` entrypoint of a suite;
  upstream's base ships it. Copied from `containers/kubectl` (one build
  of each tool in the repository, as `containers/flux-toolbox`), not
  built here.
- **Upstream's release build, from source:** `-trimpath` and `-s -w` as
  `.goreleaser.yaml`; the version set as goreleaser sets it (no `v`).
  Built from the tag, pinned to its commit by `ADD --checksum`, as
  `containers/dyff`, and not repackaging the release binary: the build
  stage is where the smoke test runs.
- **`--keep-git-dir`:** `chainsaw version` prints the commit and time
  of go's vcs stamps, as upstream's release does; without the git
  directory they are `---`. It also lets the smoke test check the
  commit against `BASE_CHECKSUM`. `safe.directory` because the source is
  root's and the build user's git refuses it (`containers/minio`).
- **CA bundle shipped:** a cluster's API server may have a public CA;
  busybox ships no bundle.
- **Smoke test offline, `--no-cluster`:** a `command` step, a `script`
  step, checked outputs and a failing check; the engine is the same
  with a cluster, only the kubeconfig differs. `--network=none`, like
  every step that needs no network (`containers/trivy`).
- **Structure test runs a test through the shipped image:** the build
  stage's shell is Debian's, not the image's; the exec path (busybox
  `sh`, `/usr/bin/kubectl`) is what the runtime uses, so it is checked
  where it runs.
- **`/tmp`:** with a cluster, `script` and `command` write a temporary
  kubeconfig (`os.CreateTemp`): busybox's `/tmp` is 1777, and
  `--read-only` needs a tmpfs there.
- **`CMD ["version"]`:** chainsaw without arguments prints its help;
  `version` is the harmless default, as `containers/git`'s.
- **Automerge, patch and minor:** the smoke test runs real tests and
  checks the failure exit code, which CI callers depend on.
- **License:** Apache-2.0 (`LICENSE` at the repository root), shipped
  in `/usr/share/doc/chainsaw/`; kubectl's, also Apache-2.0, with its
  own; busybox's with the base.
