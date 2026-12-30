# Project Notes

gob is a process manager written in Blood. `docs/daemon.md` explains how it works.

## Build and Test

- Load the `blood` skill before changing `.blood` files. Run `blood guide` in here, since the pinned version may differ from the skill's.
- run all checks with `gob run make test`; `make unit-test` is fast enough for every change
- `make test` already depends on `make build`
- Decisions belong in `gob/core`, which touches nothing, or in `gob/tui/state.blood`. Test them there with properties; use `test/*.bats` for what needs real processes.
- The database must stay readable by older releases: add migrations, never edit one.

## Release Process

- See [docs/releases.md](docs/releases.md) for the release process
