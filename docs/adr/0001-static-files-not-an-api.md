# The catalog is static files, not a hosted API

## Context

The repository began as a template for a hosted lookup API. Software needs to support a device by looking it up, without code for each model.

## Decision

Profiles and command sets are JSON files, validated in CI and published to GitHub Pages as static files.

## Consequences

- There is no server to run or pay for.
- Software keeps its own copy current from the published manifest.

## Sources

- [#15](https://github.com/brandtdaniels/insteon-device-catalog/pull/15)
- API.md.
