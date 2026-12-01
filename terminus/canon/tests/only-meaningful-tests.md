---
id: only-meaningful-tests
applies_to:
  - tests
territory:
  - "**/*_test.go"
  - "**/*Tests.cs"
  - "**/*Test.cs"
  - "**/*.test.ts"
  - "**/*.test.js"
  - "**/test_*.py"
  - "**/tests/**"
  - "**/Tests/**"
---

## statement

Each test proves a behavior a real caller can reach (a user, a client the repo ships, a command line), and no other
test already proves it. A new check on a state a test already reaches goes into that test, not into a new one that
builds the state again.

## why

A pile of tests that repeat each other, or that prove paths no caller takes, buries what is covered, costs every run,
and drags test-only plumbing into the harness.

## discrimination

Flag:

- several tests that repeat the same slow setup, such as enroll, save a setting and restart, to each check one more
  outcome of that same state
- a test, or a step in one, for a path no shipped caller takes, such as sending an internal command over IPC only to
  see it refused
- a helper added to the shared test harness that only such a check uses
- a check that repeats what another check in the same test already proves, such as scanning every event for a
  password when the status reply check already reads the same struct
- a test added for a check an existing test can make in a line or two on the state it already reached

## example

Bad: `requiresLoginRejectsIncompleteLogin`, `requiresLoginKeepsOffIdentityOff` and `requiresLoginConnectsWithLogin`,
each saving a proxy that requires a login and restarting ZET before its few checks. A `LoadIdentity` client added to
`ipc.go` only to show ZET refuses it while waiting, when no client ever sends `LoadIdentity`.

Good: one `requiresLoginWaitsThenConnects` that saves the proxy, restarts once, and checks the waiting state, the
rejected inputs a user can send and the connection in order.

## boundary

Do not flag tests that need a different starting state, a split where one scenario's failure would hide whether the
next one works (a test that leaves the daemon stopped), or one short test per bad input where the setup costs nothing
(no restart, no enrollment). Do not flag a test for a path an untrusted caller can take on purpose, such as a request
on a pipe any local user can open, when the change adds a guard for it.
