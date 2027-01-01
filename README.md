# Insteon Device Catalog

[![Catalog](https://github.com/brandtdaniels/insteon-device-catalog/actions/workflows/catalog.yml/badge.svg?branch=main)](https://github.com/brandtdaniels/insteon-device-catalog/actions/workflows/catalog.yml)
[![Device profiles](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fbrandtdaniels.github.io%2Finsteon-device-catalog%2Fv0%2Fmanifest.json&query=%24.devices&label=device%20profiles)](https://brandtdaniels.github.io/insteon-device-catalog/v0/catalog.json)
[![Catalog version](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fbrandtdaniels.github.io%2Finsteon-device-catalog%2Fv0%2Fmanifest.json&query=%24.version&label=catalog)](https://brandtdaniels.github.io/insteon-device-catalog/v0/manifest.json)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

What each Insteon product is and what it can do, as data, so software can support a device by
looking it up instead of carrying code for it.

Each product has a profile in [`devices/`](devices), named by its model number. A profile lists:

- **Name, aliases and description:** the product's name, other names it's known by, and what
  it is.
- **Identities:** the category and subcategory the product reports when asked to identify
  itself, the firmware versions they cover where those matter, and its product key where a
  source gives one.
- **Radio and role:** where a source states them, how it communicates (powerline, RF or both), and whether it can be an
  ALL-Link controller, a responder, or both.
- **Groups:** its ALL-Link groups, and whether software must link a group.
- **Capabilities:** what it can do, chosen from a fixed set: `onOff`, `dimmable`, `modem`,
  `hub`, `hubPro`, `thermostat`, `groupEvents` and `heartbeat`. A capability is a description,
  never code.
- **Engines:** where a source states it, the Insteon engine (i1, i2 or i2CS) the product runs
  under each identity and firmware version.
- **Command sets:** where a source states it, the command set the product uses under each
  identity: its operating flags, extended settings, other standard and extended commands, a
  modem's serial commands, and the direct messages it sends, which [`commandSets/`](commandSets) describes once for every
  product that shares them.
- **Lifecycle:** how to install the product, link and unlink it, wake it, reset it and take it
  out of service, as steps a person or an app follows.
- **Sources:** the documents its values come from.

[`schema/device-profile.schema.json`](schema/device-profile.schema.json) and
[`schema/command-set.schema.json`](schema/command-set.schema.json) define the formats.
Messages that belong to Insteon itself rather than to one product family, such as linking and
identification, are each defined once in [`protocol/messages.json`](protocol/messages.json), which
[`schema/messages.schema.json`](schema/messages.schema.json) describes.
Every command of the protocol, for a core in any language to be tested against, is in
[`protocol/commands.json`](protocol/commands.json), which [`protocol/README.md`](protocol/README.md) describes.

## Using the catalog

Every change to `main` publishes the profiles to GitHub Pages:

- `https://brandtdaniels.github.io/insteon-device-catalog/v0/catalog.json`: every profile,
  sorted by model, every command set and every message
- `https://brandtdaniels.github.io/insteon-device-catalog/v0/manifest.json`: the catalog's
  version, when it was built, the number of profiles and the catalog's SHA-256
- `https://brandtdaniels.github.io/insteon-device-catalog/v0/device-profile.schema.json` and
  `command-set.schema.json` and
  `messages.schema.json`: the schemas
- `https://brandtdaniels.github.io/insteon-device-catalog/`: a page listing the files and every
  profile, for people rather than software. Each profile's card opens everything the catalog
  states about the product: its identities, groups, setup steps, commands and settings, how sure
  each value is, and its sources

See [API.md](API.md) for the files' formats, how to keep a copy up to date and how to look a
device up. In short: read the manifest first, check that its version is one you understand, then
download the catalog and check its hash. The catalog follows semantic versioning, and the path
names its MAJOR version; it stays at 0 until the format is final. Software should ship a copy of
the catalog and treat downloading a newer one as optional.

## Adding or changing a profile

1. Add or edit `devices/<model>.json`. Check every value against a document, and list the
   document in `sources`. Each string in `sources` is a document's exact title as registered in
   [`documents/registry.json`](documents/registry.json); to cite a document the catalog hasn't
   cited yet, add an entry there first (`title`, `kind` and `publisher`, plus `edition` and a public
   `url` where you know them). The publisher is the maker of a cataloged product: `Insteon` (which
   covers SmartLabs, Smarthome and Insteon's later owners) or `Compacta International` (the EZ
   modules, sold as SimpleHomeNet and Smartenit). A document from anyone else is a lead, not a
   source. `swift run catalog check` fails on any other publisher; that the name is true, a reviewer still
   confirms from the document. The registry is for the repository's checks and isn't published. The build also fails on two
   titles of one kind that look like one document, such as one model under two names; keep one
   title, or, once you have read both documents and found them different, list the pair in
   [`documents/reviewed-distinct-titles.json`](documents/reviewed-distinct-titles.json).
2. Run `swift run catalog check` to validate. It checks
   each profile against the schema, that the file is named for its model, that no capability
   appears twice, that no two profiles claim the same identity for the same firmware, that every `sources` string is a registered document, and that
   each engine and command set entry names one of the product's identities and no firmware
   version twice. It also checks each command set in `commandSets/` against its schema, and that
   no two of its flags share a bit or a command, no two values share a byte, no two writes
   share a selector, no two commands or direct messages share a command, no message fills a
   byte's bits twice, every flag and enumeration it names exists, and each command's `effect`
   and `idempotent` fit what the protocol and the command set say about it, as
   [API.md](API.md#what-a-command-does) describes.
   A change to the tools comes with a test in `SwiftTests/`; `swift test` runs them. The page's
   own script, [`templates/detail.js`](templates/detail.js), is tested there too: the tests run it
   on every profile with JavaScriptCore on macOS, and with Node.js, which must be installed,
   elsewhere.
   `swift run catalog version-check BASE_SHA` checks the version rule,
   `swift run catalog workflows` checks that the workflows pin each action and image and limit
   each job, `swift run catalog instructions` checks that the instructions for agents live in
   [AGENTS.md](AGENTS.md) and `.agents/skills`,
   `swift run catalog docs` checks that no doc is a dated report or a status note, and
   `swift run catalog build --output site --patch N --built ISO` writes the site CI publishes.
3. Follow [CONVENTIONS.md](CONVENTIONS.md) for names, terms and citations; the build fails on
   the forms it rules out.
4. Open a pull request. CI runs the same check.

### Recording what a device did

`insteon observe` asks a device read-only questions (its engine, identity, product key, state and
operating flags) and writes the answers to one JSON file. The file holds no device, modem or Hub
address, no host and no account data. A question the device didn't answer is recorded as silent,
which says nothing about it: a battery-powered device that is asleep answers nothing, so run it
with the device awake.

1. Run `insteon observe` for the device and read the file it writes. A `--note` is optional.
2. Send the file to the catalog's maintainer by opening a Device observation issue and pasting its contents. Don't
   edit the file; if it holds an address, a host or a path, `swift run catalog ingest check` says which
   field and what kind of data, never the data, and you run the observation again.
3. The maintainer runs `swift run catalog ingest check FILE...` and
   `swift run catalog ingest draft FILE... --report report.json --md report.md`. The report lists
   the profile each file matched, the verification marks it would add, what the catalog already
   records, and every disagreement: an engine, a product key or a firmware the profile doesn't
   cover, or a device with no profile. A disagreement writes nothing.
4. After reading the report, the maintainer runs `swift run catalog ingest apply report.json`,
   which sets the marks, runs the build and leaves the diff to review and commit. It refuses a
   working tree with other changes.
   `apply` checks the catalog with the same rules as `catalog check`. The commands read no network;
   a repeated key, `NaN` and a pattern that ends before a final line break are refused, and a bad
   command line exits with 64.

An observation only marks a value `observed`, with the firmware it was seen on and a note written
from a template: "Seen on a device running firmware 0x34: ...". It never changes a value, and your
note and the device's own wording are shown to the maintainer and copied nowhere. Nothing is
merged without a person reading it.

### Command support by firmware

A device test covers every command, and its results are recorded for the one firmware version the
device reported. A profile's `commandSupport` holds a record for each identity and version tested,
with each item of the command set and each standard read (one the set lists as a command is recorded under
the command's name) as `supported`, `notSupported` or
`notTested` with why. `catalog check` refuses a record that leaves one out. A result says nothing
about another version, and a version with no record is untested.

### Sweeping every value

A record covers what the catalog lists, so it can't find what the catalog lacks. A sweep does:
`testing/command-space.json` names every value a sweep sends, the same for every device (each
standard cmd1, each Get and Set Operating Flags cmd2 from 0x00 to 0x1F, and known extended reads),
and `testing/skip.json` gives each value never sent, with why. `swift run catalog sweep` sends the
rest to a test device through the `insteon` command and writes
`testing/sweeps/MODEL/CATEGORY-SUBCATEGORY-FIRMWARE.json`. `swift run catalog check` refuses a
`commandSupport` record with no sweep, and a sweep with a value neither tested nor skipped.
A result says what came back, not what the device did.

A sweep may sound a device that can make a loud noise, so `catalog sweep` refuses one whose command
set `testing/loud.json` lists until the owner has agreed and `--noise-agreed` says so.

### Lifecycle steps

Write each procedure in `lifecycle` as the product's documents give it, one action per step: a
step that holds the SET button and then releases it is two steps. Mark a step done on the other
device being linked with `"device": "other"`. Put another way of doing the same thing, such as
from a Hub, in the procedure's `alternatives`, with a `description` that names it. A Hub's
commands are `send` steps naming their Insteon `command`: the Hub's own commands, such as Start
ALL-Linking, are on the `other` device, and the commands the Hub sends the product, such as Enter
Linking Mode or Ping, are on `this` one. [API.md](API.md#a-products-lifecycle)
lists every `action`.

Give the same as data in `lifecycle.fromHub`: the links to make with the Hub's modem, in order,
whether the product goes into linking mode first, whether the modem can put it there with Enter
Linking Mode, and, for a battery-powered product, how to keep it awake. Keep a From a Hub note
only where it says more than that data does. The build checks each link's device group against
the profile's groups.

### How sure a value is

A value with no `verification` is documented: an Insteon document gives it, and none of the
catalog's sources disagree. Where that isn't so, give the profile, identity, product key (`productKeyVerification`, where it differs from the identity's), engine, command set entry, group, lifecycle procedure, `fromHub` or its legs,
remote Enter Linking Mode or keep-awake message, or modem link data byte, or the command set's
flag, reading, value, write, field, command or direct message, value table, group type, state
`onWhen`, outputs, link data byte or `linkingChanges` entry, a `verification` with a `status`
and a `note`:

| Status | Meaning | The note says |
| --- | --- | --- |
| `documented` | An Insteon document gives the value, as when `verification` is omitted. | What more there is to know about the source. |
| `inferred` | No document states it. | What it's read from: an example, a similar product, or how the product behaves. |
| `conflicting` | Insteon's documents disagree, or a device didn't do what the value says. | What each gives, and which value the catalog uses. |
| `observed` | Seen on a device. | What was seen. List the firmware versions the device was running in `firmware`. |

```json
"verification": {
  "status": "conflicting",
  "note": "The 2472D Developer Notes give 0x63 as the default over-temperature limit; the <other document's title> gives 0x7D. The catalog uses 0x63."
}
```

An app can warn before it sends a command, or trusts a reading, whose status is `conflicting`
or `inferred`. When a device shows a value, change its status to `observed`.
