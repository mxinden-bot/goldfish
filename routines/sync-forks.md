# Routine: sync forks

Fast-forward the default branch of every `mxinden-bot` fork to its upstream.
The work is done by `routines/sync-forks.sh`, which looks up the list of forks,
each upstream and each default branch (`main`, `master`, `ctap2-2021`, ...)
through the GitHub API, so a new fork needs no change here.

## Steps

1. Run `routines/sync-forks.sh` in the background with a 60 minute limit
   (forks run in parallel; chromium is by far the slowest).
2. For each `NOT ATTACHED` fork, call `add_repo` (owner `mxinden-bot`, access
   `push`) and rerun the script with just those names. Do not clone them: the
   script needs no checkout.
3. Rerun each `FAILED` fork once.

## Rules

- Never force-push. `DIVERGED` means the fork's default branch holds commits
  that upstream lacks, and forcing would delete them. Leave it alone.
- Notify only when a fork is still `FAILED` or `NOT ATTACHED` after the steps
  above, or is `DIVERGED` and not listed below. Otherwise stay silent.

## Known diverged

- `draft-inden-happy-optimistic-quic`: since 2026-12-21 its `main` holds the
  draft itself, not yet in upstream. Remove this entry once it syncs.

## How this is wired up

The schedule lives in the web UI, with goldfish as a source. Change behavior by
editing these files, not the prompt. The scheduler prompt is:

    Read routines/sync-forks.md in the goldfish repository and carry out the
    routine exactly as described there.
