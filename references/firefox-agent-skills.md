# Firefox's in-tree agent skills

Firefox ships a catalog of agent skills in the tree itself:
https://github.com/mozilla-firefox/firefox/tree/main/.agents/skills . 44 skills
as of 2027-01 (19 in 2026-08). This is a snapshot of a moving target: to
re-check it without a checkout, clone with
`--depth 1 --filter=tree:0 --no-checkout` and run
`git ls-tree HEAD .agents/skills/`.

Per the directory's own
[README](https://github.com/mozilla-firefox/firefox/blob/main/.agents/skills/README.md),
in-tree skills are for "broadly useful, tree-wide workflows"; component-specific
ones belong in marketplace plugins instead
([`firefox-aidev-plugins`](https://github.com/mozilla/firefox-aidev-plugins),
[`aidev-plugins`](https://github.com/mozilla/aidev-plugins), both by mozilla).
Skill descriptions load into every session's context, so that boundary is
deliberate: do not propose adding a narrow one to `.agents/skills/` upstream.

Claude Code finds the skills through `.claude/skills`, which is no longer
committed: it is a gitignored link that any `./mach` command creates (see
`link_claude_skills` in
[`build/mach_initialize.py`](https://github.com/mozilla-firefox/firefox/blob/main/build/mach_initialize.py)).
In a fresh checkout, run one `./mach` command first, or read
`.agents/skills/<name>/SKILL.md` directly. Checked 2027-01.

## Prefer these over goldfish's own recipes, when a firefox checkout is present

- `necko-review`: the Necko team's guidelines for writing or reviewing a
  `netwerk/` patch (tests, IPC, threads, prefs, telemetry, what goes upstream
  into neqo). Read it before any `netwerk/` work.
  https://github.com/mozilla-firefox/firefox/blob/main/.agents/skills/necko-review/SKILL.md
- `firefox-commits`: commit message format, keeping the `Differential Revision:`
  line, neutral wording for security bugs, and updating one revision of a stack
  (`moz-phab submit --single <rev>`).
  https://github.com/mozilla-firefox/firefox/blob/main/.agents/skills/firefox-commits/SKILL.md
- `bug-filing` / `file-good-first-bug`: prefilled `enter_bug.cgi` via
  `./mach file-info bugzilla-component`, same idea as
  `references/bugzilla-prefill-url.md` but mach-driven and always current on
  component names. Use the goldfish recipe only outside a firefox checkout
  (e.g. drafting a bug against neqo or another repo with no `mach`).
  https://github.com/mozilla-firefox/firefox/blob/main/.agents/skills/bug-filing/SKILL.md
  https://github.com/mozilla-firefox/firefox/blob/main/.agents/skills/file-good-first-bug/SKILL.md
- `find-reviewer`: fills `r=` from `./mach file-info reviewers` (Herald group
  data first, VCS history fallback). Complements, does not replace, the necko
  reviewer roster in `references/necko-reviewers.md`: that note explains *why*
  ([`mots.yaml`](https://searchfox.org/mozilla-central/source/mots.yaml),
  module `core_necko`) and carries Max's personal picks, which the skill has
  no way to know.
  https://github.com/mozilla-firefox/firefox/blob/main/.agents/skills/find-reviewer/SKILL.md
- `profiler-analysis`: drives `profiler-cli` against a loaded
  profiler.firefox.com/share.firefox.dev profile with structured queries over
  stacks, markers, threads, and samples; explicitly never hand-parses profile
  JSON or fetches the profiler UI with WebFetch. Different surface from
  `references/glam-telemetry.md` (that one is GLAM's aggregate percentile
  API; this is a single profile's raw samples).
  https://github.com/mozilla-firefox/firefox/blob/main/.agents/skills/profiler-analysis/SKILL.md

## The rest

- `profile-capture`: record a profile through the Firefox MCP.
- `perftest` / `perf-regression-triage`: run perf tests locally or on try, and
  work a Perfherder regression bug from alert to fix.
- `static-analysis`: `./mach static-analysis` (clang-tidy), including
  reproducing the review bot's findings.
- `nimbus-prefs`: put a feature behind a pref that Nimbus can control.
- `webspec-index` / `specmap` / `gecko-web-standard-implementation`: spec ->
  code (-> WPT) mapping. `webspec-index` is the underlying CLI (WHATWG, W3C,
  IETF, TC39 spec queries); `specmap` builds the full spec/code/test gap
  table; `gecko-web-standard-implementation` uses it to review WebIDL/C++
  against spec algorithm steps line by line. `spec-trace` checks one claim
  about spec behavior and gives a verdict to paste into a bug.
- `stack-split-commit` / `stack-reorganize`: split one commit, or clean up a
  whole stack before review. Both work in git and jj.
- `accessibility-frontend-review`: parallel accessibility-checklist and
  High-Contrast-Mode subagents, output as a Phabricator-ready comment.
- `media-patch-review`: fans `dom/media` review checklists out one per
  subagent, added lines only, advisory.
- `mozlint`: `./mach lint` usage and how to add a new linter (Python, or
  Rust via mozcheck).
- `fluent-migration`: writes `python/l10n/fluent_migrations/` recipes; the
  hard rule is no partial migrations and no hardcoded strings.
- `documentation`: the Sphinx/MyST `./mach doc` workflow.
- `js-perf-investigation`: SpiderMonkey perf work, hypothesis first,
  `samply`, Mann-Whitney evaluation over knob-tuning.
- `stmo`: `stmo-cli` for https://sql.telemetry.mozilla.org, `REDASH_API_KEY`-gated,
  files live under `artifacts/stmo/`.
- `android` / `android-new-module` / `android-retrace`: use `./mach gradle`, not
  `gradlew`; scaffolding for a new android-components module; decoding
  obfuscated Fenix and Focus stacks.
- `desktop-frontend`: HTML/JS/CSS conventions (design-system
  tokens, Fluent for new strings, logical properties, `./mach build faster`).
- Outside Max's area: `desktop-theme*`, `desktop-probing`, `typescript-*`, and
  reviews for other components (`js-review`, `perftest-review`,
  `recomp-frontend-review`, `tabbrowser-review`, `taskgraph-review`,
  `urlbar-review`).

Full list with links:
https://github.com/mozilla-firefox/firefox/tree/main/.agents/skills
