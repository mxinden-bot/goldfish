# Running `cargo test` for mozilla/neqo in a Claude Code web sandbox

As of 2026-07, the web sandbox blocks the raw git protocol through the proxy
(HTTP 403 on `git clone`/`git fetch`), but allows HTTPS to
`codeload.github.com`, `raw.githubusercontent.com`, and the crates.io sparse
index. neqo pulls its crypto from the `nss-rs` crate via a git dependency, and
needs a recent NSS (`>=` the version in `nss-rs`'s `min_version.txt`, which was
`3.121`). Debian's NSS is older than that and there is no system NSS, so
pkg-config cannot satisfy it. This recipe works around both.

Try plain git first: by 2026-09 the proxy served anonymous `git fetch` of public
repos such as [mozilla/neqo](https://github.com/mozilla/neqo) (see
`references/github-pr-reviews-in-web-sandbox.md`). If the clone works and cargo
can fetch `nss-rs`, skip steps 1 to 3; they are the fallback for a 403.

Toolchain already present: `cargo`, `clang`/`libclang-18`, `ninja`, `cc`,
`python3`, `pip3`. Missing by default: `gyp`, `hg`, system NSS.

## Recipe

1. Get the neqo source without git (tarball over HTTPS). `<owner>` is e.g.
   `martinthomson` for a PR branch, `<ref>` is a branch name or commit SHA:
   ```sh
   curl -sSL "https://codeload.github.com/<owner>/neqo/tar.gz/<ref>" -o neqo.tgz
   mkdir neqo && tar xzf neqo.tgz -C neqo --strip-components=1
   ```

2. Vendor the `nss-rs` git dependency (the only git dep) at the exact revision
   pinned in `Cargo.lock`:
   ```sh
   rev=$(grep -m1 'nss-rs#' neqo/Cargo.lock | sed 's/.*nss-rs#//')
   curl -sSL "https://codeload.github.com/mozilla/nss-rs/tar.gz/$rev" -o nss-rs.tgz
   mkdir nss-rs && tar xzf nss-rs.tgz -C nss-rs --strip-components=1
   ```

3. Redirect the git dep to the vendored copy. Append to the workspace root
   `neqo/Cargo.toml` (absolute paths):
   ```toml
   [patch."https://github.com/mozilla/nss-rs"]
   nss-rs = { path = "/abs/path/nss-rs" }
   test-fixture = { path = "/abs/path/nss-rs/test-fixture" }
   ```

4. Build NSS. The firefox checkout at `/home/user/firefox` ships an NSS source
   tree new enough (was `3.126`, requirement was `3.121`). Copy it out (do not
   build in-tree: the build writes `out/` and a sibling `dist/`), with NSPR as a
   `../nspr` sibling, then build static libs:
   ```sh
   pip3 install gyp-next            # gyp is the only missing build tool
   cp -r /home/user/firefox/security/nss  build/nss
   cp -r /home/user/firefox/nsprpub       build/nspr
   ( cd build/nss && PATH=/usr/local/bin:$PATH ./build.sh \
       -Ddisable_tests=1 -Ddisable_dbm=1 -Ddisable_libpkix=1 \
       -Ddisable_ckbi=1 -Ddisable_fips=1 --opt --static )
   ```
   Fallback if the firefox NSS is absent or too old: `ftp.mozilla.org` is
   reachable over HTTPS, so download an NSS "with-nspr" release tarball from
   `https://ftp.mozilla.org/pub/security/nss/releases/` (it extracts to the same
   `nss/` + `nspr/` sibling layout).

5. Point `nss-rs`'s `build.rs` at the prebuilt NSS and run the tests:
   ```sh
   export NSS_DIR=/abs/build/nss          # must be absolute
   export NSS_PREBUILT=1                   # skip the rebuild
   export LIBCLANG_PATH=/usr/lib/llvm-18/lib  # for bindgen
   export PATH=/usr/local/bin:$PATH        # pip-installed gyp
   cargo test -p neqo-transport --lib [test_name]
   ```
   First compile is ~1 to 2 minutes (bindgen plus deps from crates.io, which is
   reachable). Verified end to end: `neqo-transport` unit tests build and run.

## Shortcut when neqo is a provided session repo

When neqo is one of the session's own repos it is already cloned and its
`nss-rs` git dep is already resolved, so steps 1 to 3 (tarball vendoring, the
`[patch]` block) are unnecessary. You can also skip the manual `build.sh` and
`NSS_PREBUILT`: point `NSS_DIR` at the copied NSS *source* and `nss-rs`'s
`build.rs` runs `build.sh` for you (same flags), rebuilding incrementally via
ninja on later runs. `LIBCLANG_PATH` was not needed either. One shot:

```sh
pip install gyp-next
mkdir -p ~/nssbuild
cp -r ~/firefox/security/nss ~/nssbuild/nss
cp -r ~/firefox/nsprpub      ~/nssbuild/nspr   # sibling of nss/
cd ~/neqo && NSS_DIR=~/nssbuild/nss cargo test -p neqo-transport --lib
```

NSS builds into `~/nssbuild/dist`, so the firefox tree stays clean. Verified
2026-07: 768 `neqo-transport` lib tests build and pass this way.

## The post-quantum link failure (2026-08)

NSS split its post-quantum code out of freebl into `libpqcwrap_static.a` (which
in turn calls into `libcrux.a`). The `nss-rs` revision neqo pins predates that
split, so its `build.rs` never links either, and every test binary fails at the
link with `undefined symbol: Kyber_NewKey` / `MLDSA_NewKey`, then, once pqcwrap
is added, `libcrux_ml_dsa_*`. Nothing in the error points at NSS versions, so it
reads like a broken build rather than a stale dependency.

Fix without touching any manifest: add the two libs through `RUSTFLAGS`.

```sh
export RUSTFLAGS="-L native=$HOME/nssbuild/dist/Release/lib \
  -l static=pqcwrap_static -l static=crux"
```

Keep it exported for `cargo test`, `cargo clippy`, and `cargo doc` alike. Drop
it once `nss-rs` is bumped past the split. Verified 2026-08: the full
`neqo-common`, `neqo-transport` and `neqo-http3` suites link and pass.

## Plain `cargo test` is NOT the CI check

CI's test job does not run `cargo test`. It runs the whole feature powerset:

```sh
cargo hack test --locked --feature-powerset --tests \
  --exclude-features gecko,ci,build-fuzzing-corpus \
  --mutually-exclusive-features bench,blapi,default,disable-encryption
```

A green default-feature run says nothing about the ~30 other combinations, the
same way a green clippy says nothing about rustfmt. Install it with
`cargo install cargo-hack --locked` and run the command verbatim before pushing.

CI also runs this for both debug and release (`$BUILD_TYPE`). The release half
cannot be reproduced here: `cargo test --release` hits the NSS runtime version
gate (see Gotchas), so only the debug half is verifiable in the sandbox.

## Pre-existing sandbox test failures

`cargo test --workspace` never goes green in the sandbox, and neither failure is
yours. Confirm against the base commit before chasing them, or just exclude both:

- `mtu`: `test::inet_v4`, `test::inet_v6`, `test::loopback_v6` read the real
  interface (eth0 is 1400, not 1500, and there is no IPv6).
- `neqo-bin`: `tests::write_qlog_file` binds an IPv6 socket and gets
  `Address family not supported by protocol`.

`mtu` sorts first, so any run aborts there and silently skips every neqo crate,
the powerset run included. Pass `--exclude mtu --exclude neqo-bin`, then cover
`neqo-bin` separately with `-p neqo-bin ... -- --skip write_qlog_file` so its
other seven tests still run. As of 2026-08 that is 29 feature combinations green
across the workspace, plus 4 for `neqo-bin`.

## Gotchas

- `--static` is required. `cargo test` uses the dev/debug profile, and `nss-rs`
  `build.rs` static-links NSS in debug builds; without `--static` the static
  `.a` libs are absent and linking fails.
- `NSS_DIR` must be absolute. The `NSS_DIR` code path skips the NSS version
  check (only the pkg-config path enforces `min_version.txt`), so a
  "Beta"/customized NSS from firefox is accepted.
- This is local-only scaffolding: the `[patch]` block and any test edits must
  not be committed to neqo.
- `cargo test --release` does NOT work with this NSS setup: the release build
  hits an NSS runtime version gate (`Minimum NSS version of 3.126 not supported`,
  `UnsupportedVersion`) in `test-fixture`'s one-time init, so `default_client()`
  panics before any test body runs. (Debug builds pass; only the release path
  enforces it.) So to observe release semantics, e.g. what a `debug_assert!` does
  once it is compiled out, do NOT reach for `--release`. Instead build in debug
  and neutralise the specific assert(s) by hand (comment them out, or wrap in
  `if false { assert!(..) }`), then run the normal debug `cargo test`. Verified
  2026-08 while checking neqo's key-update duplicate crash in release.

## Running clippy (same NSS setup)

Use the RIGHT clippy, and the RIGHT (latest) nightly. neqo's CI runs clippy on
a **rolling `nightly`**, so it uses whatever nightly is current the day CI runs.
A stable clippy gives false green; so does a nightly that is even a couple of
weeks stale, because new lints land constantly. Update first, then run:

```sh
rustup update nightly            # <-- do NOT skip: get the newest nightly, matching CI
rustup component add clippy --toolchain nightly
# exact CI check, per crate, with the NSS env from step 5 exported
# (NSS_DIR, NSS_PREBUILT, LIBCLANG_PATH, PATH):
cargo +nightly clippy --locked --all-targets \
  --manifest-path neqo-http3/Cargo.toml --no-default-features -- -D warnings
```

Concrete trap (2026-07): a pinned nightly 0.1.98 (2026-06-30) reported clean
across the workspace, but CI on nightly 0.1.99 (2026-07-14) failed. The two
weeks between them added `redundant_else` firing on `if let { .. } else { .. }`
where the `if` branch diverges (`neqo-http3/src/stream_type_reader.rs`), and
`mut_mut` on `mem::swap(&mut a, &mut b)` where `a`/`b` are already `&mut`
(`test-fixture/src/lib.rs`, `neqo-transport/src/connection/tests/mod.rs`). These
were pre-existing upstream code, not from the patch under test: a rolling-nightly
CI still fails the whole run on them, and upstream fixes them in their own churn
PR (here, https://github.com/mozilla/neqo/pull/3811). So when clippy fails on code your patch never
touched, confirm it against `upstream/main` and look for an upstream fix PR
before folding unrelated lint changes into your own patch.

CI also runs the full feature matrix via `cargo hack clippy --feature-powerset`;
the per-crate `--no-default-features` run above catches most issues, but a lint
can hide behind a feature, so run default features too if in doubt.

Shortcut: `neqo-common` has no NSS dependency, so `cargo clippy -p neqo-common`
(and 32-bit `rustup target add i686-unknown-linux-gnu` +
`--target i686-unknown-linux-gnu`) needs none of the NSS scaffolding. It holds
the `usize`/`u64` conversion code and the pointer-width assumptions, so it is
the cheap first check for 32-bit / cast breakage.

Verified 2026-07: with NSS built (gyp via `pip install gyp-next`; if the
firefox checkout is absent, `nss-rs` will clone NSS+NSPR itself via `hg`, which
needs `pip install mercurial` and, in the web sandbox, a `~/.hgrc`
`[http_proxy] host = ${HTTPS_PROXY#http://}` pointing at the egress proxy whose
PORT changes every container restart), clippy runs clean per crate.

## Reviewing one new file without NSS at all

For a PR that adds a single self-contained module, do not build neqo. Lift the
file into a throwaway crate that mimics neqo's lint setup and check it there.
This takes about a minute and catches the lints CI would, with no NSS, no
`nss-rs` vendoring and no nightly beyond `rustfmt`.

```sh
# a package with neqo's exact lint table, config and edition
python3 -c "s=open('Cargo.toml').read(); \
  print(s[s.index('[workspace.lints.cargo]'):s.index('# Optimize build dep')] \
        .replace('[workspace.lints.','[lints.'))" >> /tmp/h/Cargo.toml
cp .clippy.toml .rustfmt.toml /tmp/h/          # both matter, see below
```

Then stub whatever the file pulls in from the rest of the tree: `neqo-common`
as a crate exporting no-op `qdebug!`/`qtrace!` macros, `test-fixture` as a
crate with `now()`, and the `crate::` modules it names (`rtt`, `streams`, ...)
as modules in the harness `lib.rs` carrying the real constants and newtypes.
Copy the file in unchanged, so line numbers still match the PR.

Then run what CI runs:

```sh
cargo clippy --all-targets
cargo test
cargo +nightly fmt --check
RUSTDOCFLAGS="--deny rustdoc::broken_intra_doc_links --deny warnings" \
    cargo doc --no-deps --document-private-items
```

Notes:

- **Copy `.clippy.toml` or you get false positives.** It sets
  `allow-unwrap-in-tests = true`, without which every `.unwrap()` in the test
  module reports as `clippy::unwrap_used`.
- **The docs job is a real gate and it is easy to miss.**
  [`clippy.yml`](https://github.com/mozilla/neqo/blob/main/.github/workflows/clippy.yml)
  runs `cargo doc --document-private-items` with
  `--deny rustdoc::broken_intra_doc_links --deny warnings`, so
  `--document-private-items` means a stale `[`Self::old_name`]` link in a
  **private** method's doc breaks CI just as hard as a public one. Renaming a
  method and leaving a link behind is the usual way in. Found exactly this in
  [#3982](https://github.com/mozilla/neqo/pull/3982).
- Stable clippy catches most things, but CI uses a rolling nightly, so a clean
  stable run is not a promise.
