# poutine: references

## Sources

- Upstream: `github.com/boostsecurityio/poutine` at tag
  `v<BASE_VERSION>`:
  `.goreleaser.yaml` (release build: `CGO_ENABLED=0`, `-trimpath`,
  ldflags `-s -w -X main.version -X main.commit -X main.date -X
  main.builtBy`, main package at the root; `kos`: the image on
  `cgr.dev/chainguard/git`; `checksums.txt`), `poutine.go` (the
  variables `version`, `commit`, `date`; no `builtBy`),
  `cmd/version.go` (`poutine version` prints `Version:`, `Commit:` and
  `Built At:`; no `--version` flag), `cmd/root.go` (exit codes 0, 1, 2
  and 10; `--fail-on-violation`; `--quiet`; config discovery in the
  working folder; the version check skipped for `mcp-server` and
  `completion`), `versioncheck/versioncheck.go` and
  `versioncheck/config.go` (the daily call to
  `version-check.cicd.fun`; `$HOME/.poutine/config.yaml`;
  `POUTINE_DISABLE_VERSION_CHECK`), `providers/gitops/gitops.go` (go-git;
  `GitCommand` unused), `providers/local/client.go` (`analyze_local`),
  `cmd/mcp_server.go` (MCP over stdio; `GH_TOKEN`, `GL_TOKEN`),
  `cmd/analyzeRepo.go` (`--token`), `results/results.go` (`rule_id`),
  `opa/rego/rules/untrusted_checkout_exec.rego` and
  `opa/rego/poutine/utils.rego` (the rule the smoke test triggers, and
  actions/checkout's guard it assumes), `.poutine.yml` (upstream's own
  configuration), `LICENSE`

## Decisions

- **Static binary on scratch, no git:** `CGO_ENABLED=0` is upstream's
  release build; poutine reads repositories with go-git, in process
  (`providers/gitops/gitops.go`: `GitCommand` "unused by the go-git
  implementation"), and has no `os/exec` outside its `dagger/` module
  and tests. Upstream's own image ships chainguard's git, which poutine
  never runs.
- **Upstream's release build:** `-trimpath` and `-s -w` as
  `.goreleaser.yaml`; the version, commit and date set as goreleaser
  sets them (`-X main.version`, `main.commit`, `main.date`: RFC 3339,
  from `SOURCE_DATE_EPOCH`, as `containers/grype`). `-X main.builtBy`
  left out: `poutine.go` declares no such variable. Built from the tag,
  pinned to its commit by `ADD --checksum`, rather than repackaging the
  release binary: the repository's pattern for standalone images
  (`containers/dyff`), and the build stage is where the smoke test runs
  anyway.
- **Writes nothing:** reports go to stdout; the only file poutine
  writes is the version check's instance id (below), and its
  `poutine-*` temp folders are cleaned on a signal. So no volume, no
  tmpfs and no state folder.
- **Version check off:** `POUTINE_DISABLE_VERSION_CHECK=1`
  (`versioncheck/versioncheck.go`) returns before any read, write or
  call. Otherwise poutine calls upstream's server once a day with an
  anonymous instance id, saved in `$HOME/.poutine/config.yaml`; without
  `HOME` (no passwd entry) the path is relative to the working folder.
  The image's tag is the version, as `containers/grype`'s
  `GRYPE_CHECK_FOR_APP_UPDATE`.
- **`WORKDIR /src`:** poutine looks for `.poutine.<ext>`, then
  `.github/poutine.<ext>`, in the working folder (`cmd/root.go`), and
  upstream's image uses `/src`: mounting the repository there makes its
  configuration apply. `--config` points elsewhere. Root's, created
  before `USER`: the user has nothing to write there.
- **CA bundle shipped:** `analyze_repo`, `analyze_org` and
  `analyze_repo_stale_branches` call the GitHub or GitLab API and clone
  over HTTPS; without the bundle every TLS call fails.
- **Credentials from the runtime:** `--token`, `GH_TOKEN` or `GL_TOKEN`.
  `mcp-server` starts without one and asks only when a remote tool runs.
- **Smoke test offline:** the version and commit lines; a workflow that
  must be flagged (`pull_request_target`, a checkout of the pull
  request's head, then `npm install`) and a clean one;
  `--fail-on-violation` exits 10 and 0 (what CI relies on). The fixture
  sets `allow-unsafe-pr-checkout: true`: since actions/checkout's guard
  (v2.8 and later releases), the rule assumes the checkout refuses the
  fork's code and stays silent without it (checked: only
  `default_permissions_on_risky_events` and `unverified_script_exec`
  fire then). The check looks for `"rule_id":"untrusted_checkout_exec"`:
  the report names every rule under `"rules"`, so a bare name matches
  whatever the findings. The clean fixture has no `uses:`, so no action
  rule can fire. It runs from `/tmp` (the
  `WORKDIR`), not `/src`: upstream's `.poutine.yml` there adds custom
  rules. `analyze_local` reads files, so
  the test runs with `--network=none`.
- **MCP not in the smoke test:** `mcp-server` serves JSON-RPC over
  stdio and needs a client. Checked by hand when the image was added:
  `initialize`, then `tools/list`, over `docker run -i` lists
  `analyze_local` (and four more tools), with no network.
- **No CMD:** poutine without arguments prints its help. Arguments are
  poutine's own (`docker run <image> analyze_local /src`).
- **Automerge, patch and minor:** the smoke test runs a real scan and
  checks the exit-code contract, which is what callers (CI jobs)
  depend on.
- **License:** Apache-2.0 (`LICENSE` at the repository root; no NOTICE
  file), shipped in `/usr/share/doc/poutine/`.
