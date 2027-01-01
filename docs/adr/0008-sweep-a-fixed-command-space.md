# A device test sweeps a command space the catalog doesn't define

## Context

A record of command support covers what a command set lists. A value nobody has written down is never sent, so a test can pass as complete while a device supports more than the catalog says.

## Decision

`testing/command-space.json` fixes the values every sweep sends, independent of any profile, and `testing/skip.json` gives each value never sent, one at a time, with why: it wipes, locks, cuts off the device, changes its links or writes its memory. `catalog sweep` sends the rest through the `insteon` command. `catalog check` refuses a record of command support with no sweep for its model, identity and firmware version, and a sweep with a value neither tested nor skipped. A value the sender itself won't send counts only where the device's command set guards it. The records made before sweeps are listed in `SweepRules.recordedBeforeSweeps`, which only shrinks. Neither the space nor the sweeps are published.

## Consequences

- Adding a value to the space makes every sweep incomplete until it is sent or skipped.
- Skipping a value is a reviewed change with a reason, not a choice made during a run.
- A device whose command set `testing/loud.json` lists is swept only once the owner has agreed, which `--noise-agreed` states. The list holds command sets, and `catalog check` refuses a name that is none.
- A result is what came back (acknowledged, refused by the device, silent), not what the device did.

## Sources

- `Sources/CatalogRules/SweepRules.swift`.
- The maintainer's requirement that a device test sends every plausible command.
