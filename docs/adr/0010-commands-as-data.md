# The protocol's commands are data, apart from the products

## Context

A core for the protocol may be written in more than one language. A list of commands written in one of them can't hold the others to the same bytes. A repository of its own for the list would need its own checks and agent instructions.

## Decision

`protocol/commands.json` gives every command Insteon's documents define once, apart from the FX Commands, whose meaning each maker chooses. A core is tested against it. It has its own `formatVersion`, is not part of the published catalog, and says nothing about what a device has done.

`protocol/messages.json` stays as published: it adds the user data, replies, effects and hardware evidence of the messages every product family shares. `swift run catalog check` holds each of its messages to be a command, with the same bytes and engines.

## Consequences

- The protocol is described in two files that a check keeps from disagreeing. Making them one changes the published format, so it needs a `VERSION` change and a swift-insteon change that reads it.
- A change to the command file alone publishes nothing new.

## Sources

- `protocol/README.md` and `Sources/CatalogRules/CommandFileRules.swift`.
- The maintainer's requirement that the protocol be defined for cores in other languages.
