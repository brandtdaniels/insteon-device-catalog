# A device test covers every command, for one firmware version

## Context

Which commands a device supports can change from one firmware version to another, in either direction. A test of some commands reads like a test of the device, and a result on one firmware gets read as a result for the next.

## Decision

A profile's `commandSupport` holds one record for each identity and firmware version tested. A record gives every item of the command set that version uses, and each standard read, exactly one result: supported, not supported, or not tested with why. `swift run catalog check` refuses a record that leaves an item out, gives one twice or names one the set doesn't have. A record names one firmware version, never a range, and nothing is read from it for another.

## Consequences

- A command added to a set has to be added, as not tested, to every record of a device that uses the set.
- Not supported is a claim and needs an observation. Where a device can't be told apart from one that wasn't reached, the result is not tested.
- A version with no record is untested, not unsupported.

## Sources

- `schema/device-profile.schema.json` and `Sources/CatalogRules/SupportRules.swift`.
- The maintainer's requirement that support is recorded per firmware version.
