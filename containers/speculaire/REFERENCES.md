# speculaire: references

## Sources

- Upstream: `github.com/foulsystem/speculaire` at tag `v<BASE_VERSION>`,
  commit `<BASE_CHECKSUM>`:
  `build/Containerfile` (build stage: image, packages,
  `CARGO_AUDITABLE_VERSION`, `SOURCE_DATE_EPOCH`), `justfile` (`musl`
  recipe), `.cargo/config.toml` and `.cargo/lld-cc` (static-PIE link,
  path remapping), `rust-toolchain.toml`, `Cargo.toml` (release profile,
  mimalloc on musl), `packaging/Containerfile` (upstream's image),
  `packaging/config.toml` (paths and ports), `packaging/speculaire.service`
- Decisions, in `docs/decisions/`: D13 (musl static-PIE), D46 and D217
  (mimalloc), D53 (root without capabilities), D57 (reproducible build),
  D112 (system trust roots), D157 (release image), D199 (`speculaire
  verify` on this image), D228 (releases), D49, D142, D149, D150 (what the policy
  checks)
- Docs: `docs/operations.md`

## Decisions

- **A release's commit** (`ADD --checksum`), followed by upstream's
  `v` tags (D228). The image's tag is the version, which the build
  checks against the binary's. Merged by hand: each release is
  reviewed before nodes pull through it. Before upstream's first
  release, commits of `main`, tagged by their first 8 characters.
- **Upstream's release build:** upstream's build image
  (`rust:<tag>-alpine` at its digest), `cargo auditable build --release
  --locked --target <arch>-unknown-linux-musl -p speculaire` with
  `CARGO_TARGET_DIR=/target` and `SOURCE_DATE_EPOCH=0`, as `just musl`.
  The source at `/src` and the registry at `/usr/local/cargo`: the
  paths `.cargo/config.toml` remaps. mimalloc and the
  static-PIE link come from the source, no flag to pass. At commit
  `3e1010cf`, the arm64 binary's SHA-256 was that of upstream CI's
  `speculaire-aarch64-unknown-linux-musl` artifact, before the symbol
  table was kept.
- **The symbol table kept:** `cargo auditable rustc ... -- -C
  strip=debuginfo` overrides `Cargo.toml`'s `strip = true`
  (`symbols`) on the final link: profilers and speculaire's
  `/debug/pprof` name functions from `.symtab`. `debuginfo`, not
  `none`: the standard library's DWARF would come too, of no use
  without `debug`. Not `CARGO_PROFILE_RELEASE_STRIP`: cargo hashes the
  profile into every crate's `-C metadata` (`compute_metadata`), so
  symbol names and code change. Not `RUSTFLAGS`: it replaces
  `.cargo/config.toml`'s `rustflags`, the path remapping. Arguments
  after `--` reach the final crate only, outside the hash. Cost:
  +5.3 MB (17.4 to 22.8 MB on arm64). Upstream's `just musl` passes the
  same flag: at 0.3.0 on arm64, the binary is the release's, byte for
  byte. To check: `cmp` it with the release's
  `speculaire-<version>-<arch>-unknown-linux-musl`.
- **Alpine, not Debian:** upstream's build (D13): its lld links
  Alpine's musl objects. No Debian snapshot: nothing from the build
  stage but the binary and the CA bundle reaches the image.
- **The toolchain followed:** upstream can pin a toolchain before Docker
  Hub has its image, as 0.3.0 does (1.101.0 on `rust:1.100.1-alpine`);
  rustup then installs it in upstream's build, and here. rustup checks
  each download against the SHA-256 of the release's manifest, fetched
  over TLS. `rustup override` on `/src` keeps it from fetching the
  other components `rust-toolchain.toml` lists.
- **cargo-auditable at upstream's version,** read from
  `build/Containerfile`: one pin, upstream's. The `.dep-v0` section is
  `just musl`'s check (`rust-audit-info` would be one more tool).
- **Built as UID 65532:** the crates' build scripts need no root.
- **Root at runtime, as upstream's (D53):** the runtime's sockets,
  content store and registry config, the kubelet's key and the NRI
  socket are root's. As their owner, root needs no capability.
- **The image holds the binary, Alpine's CA bundle and `LICENSE` and
  `NOTICE` (Apache-2.0).** The CA bundle: TLS to upstream registries
  and Sigstore's TUF repository uses the system's roots
  (`rustls-native-certs`, `crates/registry/src/connect.rs`); upstream's
  image has none. A node's own CA in its trust store (D112's `public`
  upstream) needs the host's bundle mounted over `/etc/ssl/certs`, or
  named by `SSL_CERT_FILE`. `NOTICE`: Apache-2.0 asks for it with the
  binary.
- **`/usr/bin/speculaire`, its entrypoint and no `CMD`:** upstream's
  image's, so the DaemonSet applies with only `image.*` changed.
- **No `VOLUME`, no `HEALTHCHECK`:** every path is a host path the
  DaemonSet mounts; the probes are the pod's HTTP ones (`/livez`,
  `/readyz` on 7482).
- **No upstream tests in the build:** upstream's CI runs them on the
  commit; the binary being upstream's, they hold for it.
- **`speculaire verify` on the pushed list (D199), from that list:**
  the project passes its own gate (D28), as upstream's dropped
  `verify` job did (D157): anonymously, over the public-good TUF root,
  with `--runtime containerd` and a containerd config without registry
  config (`version = 3`), so ghcr.io's requests go to ghcr.io.
- **`policy.yaml`:** keyless, `build-apps.yml@refs/heads/main` by
  GitHub's issuer, exact: the identity of bake-push's
  `attest-build-provenance` bundle. It requires that bundle
  (`https://slsa.dev/provenance/v1`): an authority requiring
  attestations passes on them alone (D149). `sbom: required` passes on
  BuildKit's SPDX SBOM in the list, bound by that signature on the
  list's digest (D49, D150): no second attestation to push. The cosign
  key's `.sig` has no Rekor entry, which every authority needs (D142):
  not an authority.
