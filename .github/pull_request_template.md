<!-- Keep these five sections, in this order, and add no other "## " heading: put detail under
"### " headings inside a section. The Why job in CI holds a description to this shape. Text
before the first section is allowed. No "Generated with Claude Code" line, "Requested by" line or
claude.ai session or project link: the job fails a description that has one. -->

## Why

<!-- Why this change is needed, and what goes wrong without it. -->

## What changes

<!-- The data or schema change, and the source that backs it: a hardware observation (device and
firmware) or a public document by exact title and version. -->

## Checks

<!-- Tick what ran and passed. Name any check that didn't run, and why. -->

- [ ] `swift run catalog check` and `swift run catalog version-check BASE_SHA` pass
- [ ] A change under `schema/` bumps `VERSION`
- [ ] Values that aren't simply documented carry `verification`
- [ ] No em dash or en dash in the data, docs, commits or this text

## Hardware test

Needed: <!-- "yes" when software acts on the data you changed; otherwise "no" and why not, on
this line. -->

<!-- When needed, fill these in. CI keeps a ready pull request failing until "Head commit tested"
names its head commit, and a needed test, in a draft too, names its models on the "Models:" line:
product models separated by "; ", each with "(firmware 0xNN)" when the firmware matters, or "any". -->

- Models:
- Head commit tested:
- Devices and firmware:
- Plan and result:
- State the devices were left in:

## Open decisions

<!-- What the reviewer has to decide before merging, one per line, or "None". -->
