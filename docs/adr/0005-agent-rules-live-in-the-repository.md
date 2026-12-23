# Agent rules live in the repository and are checked

## Context

A session that doesn't have a rule can cite a third-party page or skip the follow-up in the library.

## Decision

`AGENTS.md` holds the instructions, `CLAUDE.md` only imports it, and the `catalog-change` skill lives in `.agents/skills`. `catalog instructions`, `catalog check`, `catalog workflows` and the Why job refuse what a machine can judge.

## Consequences

- No CI workflow runs an agent.
- Not built: a check that each registered document names its publisher ([#137](https://github.com/brandtdaniels/insteon-device-catalog/issues/137)) and one that refuses dated reports ([#140](https://github.com/brandtdaniels/insteon-device-catalog/issues/140)).

## Sources

- [#124](https://github.com/brandtdaniels/insteon-device-catalog/pull/124), [#125](https://github.com/brandtdaniels/insteon-device-catalog/pull/125), [#126](https://github.com/brandtdaniels/insteon-device-catalog/pull/126), [#128](https://github.com/brandtdaniels/insteon-device-catalog/pull/128)
