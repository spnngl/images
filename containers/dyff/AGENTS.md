# dyff

homeport/dyff (a diff tool for YAML and JSON files, Go) built from
source as tagged, no patch, one static binary on `scratch`, like
`containers/grype`: same build, user and layout. A one-shot CLI: it
compares its inputs (files, HTTPS URLs, stdin) and exits; no state, no
port, no volume. `--set-exit-code` makes the exit code the result: 0 no
difference, 1 differences, 255 an error. Runtime contract: the
Containerfile's header. Upstream sources and the reason for each
choice: [REFERENCES.md](REFERENCES.md).

## Updates

Renovate follows the repository's tags, automerged once CI passes
(patch and minor; majors by hand): the build checks the version and
runs a real diff (one changed value: `--set-exit-code` exits 1,
identical inputs 0; a JSON document converted to YAML), which covers
what a release or a Go bump can break. What changed:
`https://github.com/homeport/dyff/compare/<old>...<new>`.
