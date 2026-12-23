# chainsaw

kyverno/chainsaw (declarative Kubernetes end-to-end tests, Go) built
from source as tagged, no patch, on this repository's busybox image
with kubectl copied from `containers/kubectl`: the contents of
upstream's image (a shell and kubectl), like `containers/git`'s final
stage and `containers/flux-toolbox`'s kubectl. Build as
`containers/dyff`. Runtime contract: the Containerfile's header.
Upstream sources and the reason for each choice:
[REFERENCES.md](REFERENCES.md).

## Rules

- **A shell, on purpose** (an exception of
  [containers/AGENTS.md](../AGENTS.md), "Shell-less"): the `script`
  operation runs `sh -c`, and `command` execs a program, kubectl in most
  suites. Not scratch.
- **`--keep-git-dir`:** the version line's commit and time come from
  the build's vcs stamps; the smoke test checks the commit against the
  tag's.
- **Done when** the build and its structure test pass: the smoke test
  checks `chainsaw version` (version, commit), lints a test file, runs
  it with `--no-cluster` (a `command` step, a `script` step, their
  outputs) and a failing check exits non-zero; the structure test checks
  the runtime contract and runs a test through the shipped shell and
  kubectl. No cluster: see REFERENCES.md.

## Updates

Renovate follows the repository's tags (betas excluded), automerged
once CI passes (patch and minor; majors by hand): the smoke test runs
real tests at the pinned version, which covers what a release or a Go
bump can break. Renovate rewrites the version and the tag's commit. The
golang `FROM` line follows `containers/dyff`'s, the same tag and digest.
The busybox and kubectl `FROM` lines follow their images' releases, not
automerged (as `containers/flux-toolbox`'s). Release notes:
<https://github.com/kyverno/chainsaw/releases>.
