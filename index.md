# Index

Catalog of this memory repository, one line per file. Keep it current: when you
add, move, or remove a file, update this index in the same commit.

## Memory and rules

- `CLAUDE.md`: entry point. Hard rules plus the working memory; auto-loaded at session start.
- `README.md`: what this repo is, for humans browsing it.
- `portable.md`: distilled, paste-ready core for chats that do not auto-load CLAUDE.md.

## Routines

- `routines/memory-upkeep.md`: scheduled lint pass that opens a PR with proposed memory fixes.
- `routines/chrome-net-watch.md`: weekly report, grouped by project, on Chrome and QUICHE networking changes relevant to Max's Firefox work.
- `routines/sync-forks.md`: fast-forward every mxinden-bot fork's default branch to its upstream.
- `routines/sync-forks.sh`: the script that routine runs.

## References

- `references/bugzilla-prefill-url.md`: build a pre-filled `bugzilla.mozilla.org` enter_bug.cgi URL.
- `references/necko-reviewers.md`: who to name as reviewer on a `netwerk/` patch, and why not to tag `#necko-reviewers`.
- `references/necko-triage.md`: run a Necko triage pass (untriaged queue query, criteria, mis-filings, regressor lookup).
- `references/orwell-writing-rules.md`: Orwell's six rules from "Politics and the English Language", verbatim. The writing style Max aspires to.
- `references/neqo-cargo-test-in-web-sandbox.md`: build and `cargo test` mozilla/neqo in a web sandbox (git blocked, NSS needed), plus a stub-crate harness for linting one new file with no NSS at all.
- `references/neqo-firefox-downstream.md`: bump neqo in Firefox (Cargo.toml revs, `mach vendor rust`, version-to-rev cargo-vet audits, glue files) and the libxul out-of-disk fix.
- `references/glam-telemetry.md`: read Firefox Glean metrics from GLAM's public API (percentiles, label shares, the OS-filter trap, probe naming, performance.mozilla.org CSVs).
- `references/run-firefox-in-web-sandbox.md`: run a prebuilt Firefox headless in a web session (proxy/MITM/offline/socket-process gotchas, Marionette driver, MOZ_LOG) to observe network-stack behavior.
- `references/sync-fork-with-upstream-web-sandbox.md`: fast-forward a mxinden-bot fork's `main` to upstream in a web sandbox (proxy-blocked upstream remote, shallow-clone deepen loop).
- `references/github-pr-reviews-in-web-sandbox.md`: read a PR's reviews from a web session when the PR's repo is out of session scope (what `add_repo`/`WebFetch` can and cannot reach, and why a child session is a dead end).
- `references/firefox-agent-skills.md`: catalog of Firefox's in-tree `.agents/skills/` (bug filing, reviewer lookup, profiler analysis, spec-to-code mapping, and more), with cross-references to what overlaps in this repo.
- `references/chrome-net-watch.md`: track Chrome networking and QUICHE (Gerrit REST queries, QUICHE flag defaults, chromestatus) for updates mapped to Max's Firefox topics, plus a dated baseline.
- `references/firefox-profile-network-logs.md`: capture Necko and neqo logs into a Firefox profile and read them (fast `profiler-cli` install, neqo logs in shipped builds, congestion-control logging string and log lines).
