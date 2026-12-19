## Why

<!-- Which objective this serves, written as "Objective N" (CLAUDE.md lists them), and what goes
wrong without it. CI fails a description without it. -->

## What changes

<!-- The data or schema change, and the source that backs it: a hardware observation (device and
firmware) or a public document by exact title and version. -->

## Checks

- [ ] `swift run catalog check` and `swift run catalog version-check BASE_SHA` pass
- [ ] A change under `schema/` bumps `VERSION`
- [ ] Values that aren't simply documented carry `verification`
- [ ] No em dash or en dash in the data, docs, commits or this text

## Hardware test

Complete this section when software acts on the data you changed. Otherwise write "Not
device-affecting" and say why.

- Head commit tested:
- Devices and firmware:
- Plan and result: <!-- link or paste the report -->
- State the devices were left in:

Mark the pull request ready only after this section is filled in.
