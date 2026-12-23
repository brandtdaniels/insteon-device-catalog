# The schema is the protocol as data, and its version says what a reader can read

## Context

Software carries no code for a device, so a behavior it needs must be data. A reader must know whether it understands the format.

## Decision

A command set says how a device speaks in protocol terms. `VERSION` holds MAJOR.MINOR: a change under `schema/` raises it, and a data change doesn't. Below 1.0, a client accepts only the MAJOR.MINOR it was built for.

## Consequences

- A new behavior means a schema change here and a change in each reader.
- `catalog version-check` enforces the version rule.

## Sources

- [#54](https://github.com/brandtdaniels/insteon-device-catalog/pull/54), [#88](https://github.com/brandtdaniels/insteon-device-catalog/pull/88)
- AGENTS.md and API.md.
