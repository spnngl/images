# poutine

boostsecurityio/poutine (a security scanner for CI/CD pipelines: GitHub
Actions, GitLab CI, Azure Pipelines, Tekton; Go) built from source as
tagged, no patch, one static binary on `scratch`, like `containers/dyff`:
same build, user and layout. A one-shot CLI: it scans a folder
(`analyze_local`) or a remote repository or organization, and exits; no
state, no port, no volume. `--fail-on-violation` makes the exit code the
result: 0 none, 10 violations found, 1 an error. `mcp-server` serves MCP
over stdio. Runtime contract: the Containerfile's header. Upstream
sources and the reason for each choice: [REFERENCES.md](REFERENCES.md).

## Rules

- The version check stays off (`POUTINE_DISABLE_VERSION_CHECK=1`): it
  calls upstream's server and writes under `HOME`.
- The working folder stays `/src`: poutine reads its configuration
  there.
- No git in the image: poutine uses go-git. A new command that execs
  `git` means the image needs one (Dalec, or `containers/git`).

## Updates

Renovate follows the repository's tags, automerged once CI passes
(patch and minor; majors by hand): the build checks the version and
commit, and scans two workflows (a `pull_request_target` one that checks
out the pull request's head and runs `npm install`: exit 10 and finding
`untrusted_checkout_exec`; a clean one: exit 0), which covers what a
release or a Go bump can break. A release that changes the rules or the
checkout guard (`opa/rego/poutine/utils.rego`) can make the first
workflow stop matching: read its notes. What changed:
`https://github.com/boostsecurityio/poutine/releases`.
