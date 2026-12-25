# speculaire

Spéculaire (node agent: registry mirror, peer-to-peer blob sharing, NRI
image-verification gate, Rust) built from source at a release's commit,
no patch, one static-PIE musl binary on `scratch`. The binary is
upstream's release binary, byte for byte. A drop-in for
upstream's `packaging/Containerfile` image in its DaemonSet: same path
(`/usr/bin/speculaire`), entrypoint and user. Runtime contract: the
Containerfile's header. Upstream sources and the reason for each
choice: [REFERENCES.md](REFERENCES.md).

## Rules

- Root, with no capability: no `USER` line.
- `ENTRYPOINT ["/usr/bin/speculaire"]` and no `CMD`.
- The build stage's image is upstream's (`build/Containerfile`): same
  tag; the binary is upstream's while the digests match too (check:
  REFERENCES.md). The toolchain is the one `rust-toolchain.toml` pins,
  which the build installs when the image has another.
- `SOURCE_DATE_EPOCH=0` and `CARGO_TARGET_DIR=/target` on the cargo
  build, as upstream's: they keep the build reproducible.
- `-C strip=debuginfo` through `cargo rustc`, on the final link only:
  the symbol table stays (profilers, `/debug/pprof`), DWARF goes. No
  `CARGO_PROFILE_RELEASE_*` nor `RUSTFLAGS`: REFERENCES.md.
- The build stage compiles as UID 65532.

## Tests

The build stage runs `just musl`'s checks (static-PIE, the
cargo-auditable section), the symbol table, the version line, and
`configure` on a containerd config in `/tmp`, as the init container
runs it. Neither the agent nor `check-config` runs: both need a
runtime's socket. Upstream's own tests run in upstream's CI, on the
same commit.

Once pushed, signed and attested, `verify.sh` runs `speculaire verify`
from the list on itself under `policy.yaml` (bake-push; upstream
D199): it prints `allow` and exits 0. By hand, on a pushed digest:
`containers/speculaire/verify.sh ghcr.io/spnngl/images/speculaire@<digest>`.
`policy.yaml` names `build-apps.yml` at `refs/heads/main`: a rename
of the workflow, or a push from another branch, fails the check until
the policy follows.

## Updates

Never automerged. Every update is a release of upstream: a `v` tag,
its version and its commit. Before merging it, read the release's
notes and upstream's changes since the previous tag, checking:

- `build/Containerfile` and `justfile` (`musl` recipe): a new build
  package, flag or check goes in the build stage. Set the rust entry of
  `docker-bake.hcl` to the build stage's image (tag, digest), with its
  `depName` and `extractVersion`. A new toolchain in
  `rust-toolchain.toml` needs no change.
- The binary: compare it with the release's (REFERENCES.md).
- `packaging/Containerfile`, `packaging/speculaire.service`: a new
  path, port or file the image needs goes in the header.

The rust digest moves with the base digests, automerged on Saturday.
