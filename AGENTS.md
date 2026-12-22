# Working in insteon-device-catalog

Read [CONVENTIONS.md](CONVENTIONS.md), [README.md](README.md) and [API.md](API.md) first. The
conventions set names, spelling and style; the README describes a profile and how sure a value is;
API.md describes what software reads.

These instructions are for any agent. `CLAUDE.md` holds only the line `@AGENTS.md`, and each entry
in `.claude/skills` links to a skill in `.agents/skills`. `swift run catalog instructions` fails on
anything else.

## Objectives

Every change serves one of these, and its pull request's Why section says which and what goes
wrong without it. CI fails a description that names none.

1. The most robust Insteon device catalog.
2. Very thin interfaces: the app and the `insteon` command call libraries and present results.
3. A core that knows the protocol and no device.
4. Remote monitoring and notifications.

## What the catalog is

- **The schema is the Insteon protocol as data.** A profile says what a product is. A command set
  says how it speaks: ALL-Link record data, operating flags, extended settings, commands, the
  flags a linking flow may change and restore, and how a relay holds a state. Software reads these
  fields and carries no code for a device, so a behavior that software needs is a field in
  protocol terms, never a device name.
- **Facts come from hardware observations or public documents cited by exact title and version.**
  Mark every value that isn't simply documented with `verification`: `inferred`, `conflicting` or
  `observed`. An observation names the firmware it was seen on, in the form "Seen on a device
  running firmware 0x41: ...". A value nobody has checked is marked unverified.
- **What counts as a source.** A document from the product's maker, registered by its exact
  title in `documents/registry.json`, a bench observation, or a value read from firmware. A
  third-party page, such as a forum post, a hobbyist site or another project's code, is a lead:
  confirm the value in one of those sources before it goes in, and never register or cite the
  page. A value only a lead gives stays out.
- **A field's meaning changes only with a version.** `VERSION` holds the MAJOR.MINOR that software
  matches. A change to a file under `schema/` needs a VERSION bump, and a change that only adds
  data does not. `swift run catalog version-check BASE_SHA` enforces it against a pull request's base.

## How a change goes

1. Say what the change adds and which source backs it.
2. Write the failing test or the failing profile check first (`SwiftTests/`, `swift run catalog check`).
3. Add the data or the schema field, then run `swift run catalog check` and
   `swift test`.
4. One logical change per commit; commit messages and pull request text carry no attribution
   lines: no "Generated with Claude Code" line, no "Requested by" line and no claude.ai session or
   project link, which the Why job fails.
5. Open a draft pull request from `.github/pull_request_template.md`, keeping its five sections in order:
   Why, What changes, Checks, Hardware test, Open decisions. Put detail under `###` headings. The
   Why job fails a description that drops, renames, reorders or adds a section, whose Why names no
   objective, or whose Hardware test doesn't open with "Needed: yes" or "Needed: no" and why not.
   CI must pass on the head commit.
6. A change to data that software acts on needs a hardware test on the head before it is marked
   ready, with the report in the pull request. Its Hardware test section says "Needed: yes", and
   the Why job fails a ready pull request until "Head commit tested" names its head commit.
7. Run `/code-review` before marking ready: low for data cited from a document, medium for a rule
   or tool, high for a schema change. Check each finding against the head before acting on it.

The `catalog-change` skill (`.agents/skills`) is the checklist for each kind of change.

## After merging

A push to main publishes the catalog. swift-insteon bundles a copy and reads one MAJOR.MINOR:

- A data change: refresh the bundled copy in swift-insteon with `Scripts/update-device-catalog.sh`.
- A `VERSION` change: swift-insteon needs a change that reads the new MAJOR.MINOR before it can
  use the catalog. Say so in the pull request and open that change.

## Before pushing

- `swift build -Xswiftc -warnings-as-errors`, `swift test` and `swift run catalog check` pass, and
  `swift run catalog version-check BASE_SHA` passes against the base.
- A change to a workflow passes `swift run catalog workflows`, which wants each action pinned to a
  commit, each image to a digest and each job a time limit. CI also lints the workflows with
  actionlint.
- A change to `AGENTS.md`, `CLAUDE.md` or a skill passes `swift run catalog instructions`.
- No em dash or en dash anywhere, in data, docs, commits or pull request text.
- Check `git log -1 --format=%ae` against the identity the repository is configured with before
  every push.
