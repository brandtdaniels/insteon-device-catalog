# Insteon protocol

[`commands.json`](commands.json) gives the commands of the Insteon protocol as data, so that a core written in any language sends and reads the same bytes. A core is tested against it. Which commands a product and firmware take, and what product-specific values mean, are in the profiles and command sets.

## How a command is identified

A command number alone doesn't name a command. cmd1 `0x45` is Flash LED for lighting, Sprinkler Get Program Request for irrigation and I/O Output On for sensors and actuators. A command is identified by its message type, cmd1, cmd2 where it is fixed, and device category. Two commands share all of these only where `toAddress` tells them apart, as the two tests on cmd1 `0x03` are told apart.

## Fields

| Field | Meaning |
| --- | --- |
| `name` | The name code and data refer to. Unique. |
| `title` | The name the command's document gives it. |
| `description` | What it does. |
| `type` | `standardDirect`, `extendedDirect`, `allLink` or `broadcast`. |
| `command1` | cmd1, as `0x11`. |
| `command2` | cmd2. Absent when it carries a value or isn't read. |
| `toAddress` | What a broadcast's To address holds, where that tells it from another command: `identity` or `zero`. |
| `categories` | The device categories its document defines it for. Absent for every category. |
| `requirement` | Which devices must support it: `allDevices`, `someDevices` (see the description), `category` (every device in its categories) or `optional`. |
| `fromEngine` | The earliest engine on which every device it's for takes it: `i1` or `i2`. Absent when that depends on the product. |
| `extendedFrom` | The earliest engine that takes the standard command only as an extended one, with the same cmd1 and cmd2, D1 through D13 `0x00` and a checksum in D14: `i2cs`. |
| `deprecated` | `true` when its document says not to use it. |
| `verification` | For a value that isn't simply documented: `status`, which is `inferred` (no document states all of it) or `conflicting` (Insteon's documents disagree), and a `note` saying what it rests on. |
| `sources` | The documents that give it, by exact title. |

A product in a category a command doesn't list takes it too where the product's own documents say so.

The file says nothing about what a device has done. That is recorded for each firmware version, in `seenOn` in [`messages.json`](messages.json) and in the profiles' `commandSupport`.

FX Commands, cmd1 `0xF0` and above, aren't here: each maker chooses what they mean, so command sets hold them.

## Versions

`formatVersion` is the MAJOR.MINOR that a core matches. It changes when a field's meaning changes or a field is added or removed. Adding or correcting a command doesn't change it. It is apart from the catalog's `VERSION`, which covers the published files.

## Checks

`swift run catalog check` holds the file to this page, to the registered document titles, and to [`messages.json`](messages.json), which adds the user data, replies and effects of the messages it lists: each message there is a command here, with the same bytes and engines.
