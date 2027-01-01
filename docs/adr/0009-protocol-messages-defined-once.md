# The protocol's messages are defined once, beside the command sets

## Context

Command sets describe what a product family adds. The messages every family shares, such as linking, identification, the ALL-Link database and a device's broadcasts, were written only in one library's code, so the catalog couldn't say how to talk to a device.

## Decision

`protocol/messages.json` defines each of those messages once: its bytes, who sends it, from which engine every device takes it, its sources and the devices it has been seen to work on. A command set doesn't define one again. A profile says how to talk to its device through its engine, its command set and, for one firmware version, its `commandSupport`.

Hardware proves a message only where `seenOn` lists a device. `swift run catalog check` refuses a `commandSupport` record that a message's `seenOn` leaves out.

## Consequences

- Software can check its encoders against the catalog. Encoding stays in software: a downloaded file doesn't choose the bytes of a write.
- A new value in a message's shape is a schema change.
- Messages that command sets repeat across families, such as Light On, are still written in each set.

## Sources

- `schema/messages.schema.json` and `Sources/CatalogRules/ProtocolMessageRules.swift`.
- The maintainer's requirement that the catalog include how to talk to each device.
