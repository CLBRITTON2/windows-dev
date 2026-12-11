---
id: no-weakened-assertions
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

A change keeps every check an existing test makes. It does not delete, loosen, skip or gate an assertion, or a whole
test, to make a test pass or a review finding go away.

## why

A check that is gone proves nothing and fails nothing, so the regression it guarded ships unseen. Restructuring a test
keeps its checks: dropping them is the shortcut a reviewer cannot see in a green run.

## discrimination

Flag a change that:

- deletes an assertion, or a test, whose fact no other check in the change still proves
- loosens an assertion: `Equal` to `Contains` or `NotEmpty`, an exact count to a minimum, a field check dropped from
  an object check
- wraps an assertion or test in a skip, an `if`, a platform gate or a comment pointing at an issue
- replaces a wait on an event with a sleep, or a check of a value with a check that the call returned

## example

Bad: a refactor of a posture check test drops `require.True(t, check.IsPassing)` and the service count check,
and skips the MFA case with `t.Skip("tracked in #1104")`.

Good: the same refactor keeps both checks. The MFA check that cannot pass yet asserts today's wrong answer, so it fails
when the upstream fix ships and someone updates it.

## boundary

Do not flag a check moved to another test, or replaced by a stronger check of the same fact. Do not flag the removal
of a check on behavior the change deletes on purpose. Name the deleted or loosened check and the line it was on.
