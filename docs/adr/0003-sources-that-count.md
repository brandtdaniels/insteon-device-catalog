# Only the maker's documents, the bench and firmware back a value

## Context

Hobbyist pages and other projects hold useful but unconfirmed values, and software acts on catalog values.

## Decision

A value comes from a document from the product's maker, registered by exact title and publisher, from a bench observation or from firmware. A third-party page is a lead to confirm, never registered or cited, and `swift run catalog check` fails on a registry entry that names any publisher but a maker of a cataloged product. A reviewer still confirms from the document that the name is true. A value that isn't simply documented says how sure it is.

## Consequences

- Some values stay out until a device can be tested.
- A pull request that added values from a third-party list was closed unmerged ([#123](https://github.com/brandtdaniels/insteon-device-catalog/pull/123)). Its leads are [#133](https://github.com/brandtdaniels/insteon-device-catalog/issues/133) and [#134](https://github.com/brandtdaniels/insteon-device-catalog/issues/134).

## Sources

- [#38](https://github.com/brandtdaniels/insteon-device-catalog/pull/38), [#101](https://github.com/brandtdaniels/insteon-device-catalog/pull/101), [#124](https://github.com/brandtdaniels/insteon-device-catalog/pull/124)
