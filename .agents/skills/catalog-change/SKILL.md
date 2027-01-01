---
name: catalog-change
description: Make a change in insteon-device-catalog, such as adding or correcting a profile from a document, recording a bench observation, adding a command set or growing the schema. Use for any change to devices, commandSets, documents or schema.
---

# Changing the catalog

Read AGENTS.md, CONVENTIONS.md, README.md and API.md first. AGENTS.md has the sources rule, the
steps and the "Before pushing" list; run that list, don't copy it here.

## Before anything

- Say what goes wrong without the change. It opens the pull request's Why section.
- Name the source of every value: a document from the product's maker by exact title, a bench
  observation, or a firmware read. A third-party page is a lead only. If a value has no such
  source, it stays out; record the lead in the pull request, not in the data.

## Checklists

### (a) A profile or value from a document
- The document is registered in `documents/registry.json` by its exact title, kind, publisher and edition
  before a profile cites it. Two titles that look alike are one document until both are read.
- Each value the document states carries no `verification`. A value read from a similar product
  or from behavior is `inferred`, with what it was read from. Documents that disagree make it
  `conflicting`, naming each and the value used.
- `swift run catalog check` passes and the profile's file is named for its model.

### (b) A bench observation
- The observation comes through `insteon observe` and `swift run catalog ingest check`, `draft`,
  then `apply` (README, "Recording what a device did"). Read the report before applying.
- An observation only marks a value `observed`, with the firmware: "Seen on a device running
  firmware 0x41: ...". It never changes a value. A disagreement goes in the pull request for a
  person to decide.
- The file holds no address, host, path or account data.

- A test of a device's commands goes in the profile's `commandSupport`, every item, for the one
  firmware version tested (README, "Command support by firmware"). `catalog check` refuses a
  partial record. When a command set gains an item, each record that uses the set lists it as
  `notTested`.
- Every new `commandSupport` record needs the device's sweep: run `swift run catalog sweep --help`,
  then run it on the test device. `catalog check` refuses the record without it. A command set in
  `testing/loud.json` can make a loud noise: add one that can, and ask the owner before its sweep.

### (c) A command set
- Flags, settings and commands are protocol terms. No two flags share a bit and no two commands
  share a command. A flag linking may change on its own is on the command set's allowlist,
  never one with a guard; a linking flow changes and restores no other.
- Each value has a source as in (a). Software acts on command sets, so the hardware test applies.

### (d) A schema field
- Ask first whether an existing field states it. A field describes the protocol, never a product.
- A change under `schema/` bumps `VERSION`; `swift run catalog version-check BASE_SHA` passes.
- API.md describes the field for software. The pull request says which swift-insteon change
  will read it (AGENTS.md, "After merging").

## Pull request

- Fill in the template, its five sections in order and no others: Why, What changes with its
  source, Checks, Hardware test ("Needed: yes", or "Needed: no" and why not), Open decisions.
- Draft until CI passes on the head and, for data software acts on, the hardware test is filled
  in. Run `/code-review` at the level AGENTS.md gives.
- After merging, do the swift-insteon follow-up AGENTS.md names.
