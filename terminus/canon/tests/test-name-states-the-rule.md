---
id: test-name-states-the-rule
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

A test name states the operation, the outcome and the condition, in terms of the rule under test. A scenario test
names the state it starts from and the outcome it ends with, not each step between.

## why

The list of test names is the specification a reader skims. A name built from a sample input does not say which rule
broke when it fails.

## discrimination

Flag a test name that:

- names a sample value instead of the rule (`rejectsSocks5Proxy` for an unsupported-scheme check)
- leaves out the operation or the outcome (`withValidTotp`, `invalidProviderFails`)
- names only a middle step of a multi-step scenario, leaving out where it starts or how it ends
- lists every step or check of a scenario
  (`requiresLoginWaitsKeepsOffIdentityOffThenTakesUserUrlReplacedAndUsernameOnlyLogins`)
- joins a second outcome onto the first with `And`, where the second is a separate rule or a check made on the way
  (`escClosesTheOfferAndItIsNotMadeAgainThisRun`)
- narrates how the condition came about or when the outcome shows, where naming the condition is enough
  (`anOfferARepositorySwitchClosedIsMadeAgainOnTheNextPoll` for `switchReopensOffer`)
- repeats words the enclosing test or package already says (`TestMissingWorkTreeOffer/escClosesTheOffer...`)

## example

Bad: `rejectsSocks5Proxy`.

Good: `setProxyRejectsUnsupportedScheme`.

Good, for a scenario: `serviceAccessRevokedByMfaCheckAndRestoredByMfaEnroll`, `requiresLoginWaitsThenConnects`.

## boundary

Do not flag names that drop words the package already says, or a scenario name that leaves out the checks made on the
way. Do not flag `And` joining a scenario's start and end (`revokedByMfaCheckAndRestoredByMfaEnroll`). Flag a long name
for one of the patterns above, not for its length. Do not ask to rename a scenario test because a check was folded into
it: the name keeps the scenario's start and end.
