# Decision records

One record for each decision that outlives its pull request. A record says what holds, why, what follows and where that comes from. A decision that changes gets its record rewritten, and the history keeps the old one. What isn't known is said to be unknown.

Decisions that span the library and server are in [swift-insteon](https://github.com/brandtdaniels/swift-insteon/tree/main/docs/adr).

- [The catalog is static files, not a hosted API](0001-static-files-not-an-api.md)
- [The schema is the protocol as data, and its version says what a reader can read](0002-schema-is-the-protocol-as-data.md)
- [Only the maker's documents, the bench and firmware back a value](0003-sources-that-count.md)
- [The catalog tooling is Swift](0004-swift-tooling.md)
- [Agent rules live in the repository and are checked](0005-agent-rules-live-in-the-repository.md)
- [No AI tool authors a commit](0006-no-ai-commits.md)
- [A device test covers every command, for one firmware version](0007-command-support-per-firmware.md)
- [A device test sweeps a command space the catalog does not define](0008-sweep-a-fixed-command-space.md)
- [The protocol's messages are defined once, beside the command sets](0009-protocol-messages-defined-once.md)
- [The protocol's commands are data, apart from the products](0010-commands-as-data.md)
