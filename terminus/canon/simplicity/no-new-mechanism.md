---
id: no-new-mechanism
applies_to:
  - all code
territory:
  - "**/*.go"
  - "**/*.cs"
  - "**/*.c"
  - "**/*.h"
  - "**/*.ts"
  - "**/*.tsx"
  - "**/*.js"
  - "**/*.mjs"
  - "**/*.py"
  - "**/*.rs"
  - "**/*.lua"
  - "**/*.ps1"
  - "**/*.sh"
---

## statement

A change does its job with the kinds of mechanism the repo already uses for that job. It adds no new kind: no first
command flag, status field, lock, background poll, config read from another process, or setting that applies live
where every sibling applies at restart.

## why

A new kind of mechanism is a new thing every later reader and change has to learn, and it behaves unlike its siblings
in the cases the author did not think of. The repo's existing mechanism already carries that care.

## discrimination

Flag a change that adds:

- a flag or option to a command when no sibling command takes one
- a state, mode or field in a status reply or event that no sibling feature reports that way
- a lock, semaphore, thread or poll where the surrounding code is single-threaded or event driven
- a second process reading or writing a file that one process owns
- a setting that applies at once, or a second way to turn something on or off, where the existing settings and
  toggles work another way

## example

Bad: `SetProxy` gets a `-c` flag, while no other ZET IPC command takes a flag.

Good: `SetProxy` takes its input the way its sibling commands take theirs.

## boundary

Do not flag a mechanism the repo already uses for the same purpose, or one the task asked for by name. Name the sibling
that does the same job the existing way. When no existing mechanism can do the job, say so in the finding and ask
rather than block.
