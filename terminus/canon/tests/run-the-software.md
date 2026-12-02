---
id: run-the-software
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

A behavior a user can reach is tested by running the built program and doing what the user does: start it, send
the keys, the command or the request, and check what it shows or writes. A unit test is for logic with many input
cases, such as a parser or a formatter, or for a path a running program cannot reach on demand.

## why

A unit test proves a function returns what its test expects, not that the program does the thing. A key that is never
bound, a pane that never draws or a command that never reaches the daemon passes every unit test and still breaks
for the user.

## discrimination

Flag, in a repo that already has a harness that runs the built program (an e2e or integration suite):

- a new or changed user-facing behavior (a key, a command, an option, a screen, an IPC request a shipped client sends)
  that only a unit test of its helpers checks
- a bug fix the user hit by running the program, proven only by a unit test of the function that held the bug
- a unit test that rebuilds what the program wires together (a fake model, fake config and fake transport) to check
  one flow the harness can drive end to end

## example

Bad: a new `s` key that stages the selected file, tested only by calling `Model.Update` with a `tea.KeyMsg` and
checking a field on the returned model.

Good: an e2e test that starts the built exe on a scratch repo, presses `s`, waits for the file to show as staged, and
checks `git diff --cached` lists it.

## boundary

Do not flag a repo with no harness that runs the built program: building one is a planned piece of work, not a review
finding. Do not flag a unit test beside an e2e test when the unit test covers input cases the e2e test does not, such
as malformed or edge values of a parser. Do not flag a path a running program cannot reach on demand (a timeout, a
disk full error), or a change to scripts, docs, configs or build files. Name the e2e test file the change should have
touched.
