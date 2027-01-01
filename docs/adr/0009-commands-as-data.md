# The protocol's commands are data, apart from the products

## Context

Command sets describe what a product family adds. The commands every family shares, such as linking, identification, the ALL-Link database and a device's broadcasts, are part of the protocol and no product's. A core for the protocol may be written in more than one language, and a list of commands written in one of them can't hold the others to the same bytes. A repository of its own for the list would need its own checks and agent instructions.

## Decision

`protocol/commands.json` defines each command of Insteon's documents once, apart from the FX Commands, whose meaning each maker chooses. Where one is known, it says how the command is sent and answered, what it does to the device, and on which identities and firmware versions it has been seen to do that. A core is tested against the file.

The published catalog doesn't hold the commands, and the file has its own `formatVersion`. A command set doesn't define a command every family shares again. A profile says how to talk to its device through its engine, its command set and, for one firmware version, its `commandSupport`.

## Consequences

- A change to the command file publishes nothing. A core takes it by refreshing its copy.
- Software that reads the catalog needs a core that defines the commands.
- Commands that command sets repeat across families, such as Light On, are still written in each set.

## Sources

- `protocol/README.md`, `protocol/commands.schema.json` and `Sources/CatalogRules/CommandFileRules.swift`.
- The maintainer's requirement that the catalog include how to talk to each device, and that the protocol be defined for cores in other languages.
