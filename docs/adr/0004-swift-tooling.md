# The catalog tooling is Swift

## Context

The catalog's build, checks and ingest were Python scripts.

## Decision

All tooling is Swift. The Python was deleted after the Swift build matched its output.

## Consequences

- One language and toolchain across the catalog and the library.

## Sources

- [#105](https://github.com/brandtdaniels/insteon-device-catalog/pull/105), [#114](https://github.com/brandtdaniels/insteon-device-catalog/pull/114)
- The reason for the move isn't recorded in those pull requests.
