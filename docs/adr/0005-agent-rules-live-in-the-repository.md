# Agent rules live in the repository and are checked

## Context

A session that doesn't have a rule can cite a third-party page or skip the follow-up in the library.

## Decision

`AGENTS.md` holds the instructions, `CLAUDE.md` only imports it, and the `catalog-change` skill lives in `.agents/skills`. `catalog instructions`, `catalog check`, `catalog workflows`, `catalog docs` and the Why job refuse what a machine can judge. A doc says what the repository is now: the docs are a fixed list and none holds a date, so a report or status note goes in a pull request or an issue.

## Consequences

- No CI workflow runs an agent.
- The instructions, skills, conventions and records name no person, home or owned device, and `catalog instructions` checks it. The owner's name is read from the first commit, so no file says it.

## Sources

- [#124](https://github.com/brandtdaniels/insteon-device-catalog/pull/124), [#125](https://github.com/brandtdaniels/insteon-device-catalog/pull/125), [#126](https://github.com/brandtdaniels/insteon-device-catalog/pull/126), [#128](https://github.com/brandtdaniels/insteon-device-catalog/pull/128)
