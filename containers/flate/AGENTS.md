# flate

home-operations/flate (a local validator and renderer for Flux GitOps
repositories, Go) built from source as tagged, no patch, one static
binary on `scratch`, like `containers/grype`: same build, user and
layout. A one-shot CLI: it validates (`flate test`) or renders (`flate
build`) the repository named by `-p` and exits; no port, no volume,
the cache in memory unless `--cache-dir` or `FLATE_CACHE_DIR` names a
writable mount. Runtime contract: the Containerfile's header. Upstream
sources and the reason for each choice:
[REFERENCES.md](REFERENCES.md).

## Updates

Renovate follows the repository's tags, automerged once CI passes
(patch and minor; majors by hand): the build checks the version and
renders a Flux repository offline (a Kustomization's substitution, a
HelmRelease's local chart), which covers what a release or a Go bump
can break. A release whose `go.mod` needs a newer Go fails the build
(the golang image sets `GOTOOLCHAIN=local`) until
`containers/kustomize`'s `golang` has it: Go follows that image's
`golang` `FROM` line, the same tag and digest, which Renovate updates
in both. What changed:
`https://github.com/home-operations/flate/compare/<old>...<new>`.
