# Insteon protocol

[`commands.json`](commands.json) gives the commands of the Insteon protocol as data, so that a core written in any language sends and reads the same bytes. A core is tested against it. Which commands a product and firmware take, and what product-specific values mean, are in the profiles and command sets.

## How a command is identified

A command number alone doesn't name a command. cmd1 `0x45` is Flash LED for lighting, Sprinkler Get Program Request for irrigation and I/O Output On for sensors and actuators. A command is identified by its message type, cmd1, cmd2 where it is fixed, and device category. Two commands share all of these only where `toAddress` tells them apart, as the two tests on cmd1 `0x03` are told apart.

## Fields

| Field | Meaning |
| --- | --- |
| `name` | The name code and data refer to. Unique among commands and variants. |
| `title` | The name the command's document gives it. |
| `description` | What it does. |
| `type` | `standardDirect`, `extendedDirect`, `allLink` or `broadcast`. |
| `command1` | cmd1, as `0x11`. |
| `command2` | cmd2. Absent when it carries a value or isn't read. |
| `toAddress` | What the To address of a broadcast or ALL-Link broadcast holds: `identity` (the sender's category, subcategory and firmware version), `zero` (`00.00.00`), `group` (the group in its low byte) or `groupReport` (the command, member count and group). |
| `categories` | The device categories its document defines it for. Absent for every category. |
| `requirement` | Which devices must support it: `allDevices`, `someDevices` (see the description), `category` (every device in its categories) or `optional`. |
| `fromEngine` | The earliest engine on which every device it's for takes it: `i1` or `i2`. Absent when that depends on the product. |
| `extendedFrom` | The earliest engine that takes the standard command only as an extended one, with the same cmd1 and cmd2, D1 through D13 `0x00` and a checksum in D14: `i2cs`. |
| `sender` | For a command every product family shares, which no command set defines again: `controller` (software or a controller sends it) or `device`. |
| `parameter` | The value cmd2 carries, with its `name` and `description`. |
| `fixed` | User data bytes, D1 to D14, that tell commands with the same cmd1 and cmd2 apart. |
| `data` | The values in the user data. |
| `integrity` | `checksum`, in D14, or `none`. |
| `reply` | `acknowledgment`, or the command that follows the acknowledgment. |
| `replyValue` | The value the acknowledgment carries in cmd2. |
| `effect`, `idempotent` | For a command a controller sends, as [What a command does](../API.md#what-a-command-does) describes. |
| `supportItem` | The item of a profile's `commandSupport` that records a device's answer. |
| `seenOn` | The identities and firmware versions on which it has been seen to do what is said. Without it, hardware hasn't proven it. |
| `variants` | The commands this one is sent as, each with its own `name`, told apart by `sender` and `fixed`, as reading and writing the ALL-Link database are. A variant takes `type`, `command1`, `command2` and `fromEngine` from its command. |
| `deprecated` | `true` when its document says not to use it. |
| `verification` | For a value that isn't simply documented: `status`, which is `inferred` (no document states all of it) or `conflicting` (Insteon's documents disagree), and a `note` saying what it rests on. |
| `sources` | The documents that give it, by exact title. |

A product in a category a command doesn't list takes it too where the product's own documents say so.

FX Commands, cmd1 `0xF0` and above, aren't here: each maker chooses what they mean, so command sets hold them.

## Versions

`formatVersion` is the MAJOR.MINOR that a core matches. It changes when a field's meaning changes or a field is added or removed, and `swift run catalog version-check` wants it raised when `commands.schema.json` changes. Adding or correcting a command doesn't change it. It is apart from the catalog's `VERSION`, which covers the published files.

## Checks

`swift run catalog check` holds the file to [`commands.schema.json`](commands.schema.json), to this page and to the registered document titles. It also holds `seenOn` to the profiles: each identity is one a profile reports, and a `commandSupport` record that marks a `supportItem` agrees with it.
