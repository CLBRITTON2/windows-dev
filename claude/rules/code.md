# Code rules

The rules terminus reviews against (naming, comments, tests, simplicity) live only in its canon,
`~/dev/windows-dev/terminus/canon`, one file per rule. `lint-edited-lines.ps1` and the terminus review enforce them,
so read a canon file only when a finding names it. The rules below are the rest.

## Code style

- Strict typing everywhere: function returns, variables, collections. Avoid `any`, `unknown`, `var`,
  `List[Dict[str, Any]]`.
- Prefer structured data models over loose dictionaries. Create proper type definitions for complex
  structures.
- No default parameter values. Make every parameter explicit.
- Write pure functions: modify return values, never input parameters or global state.
- Single purpose per function. No multi-mode behavior, no flag parameters that switch logic.
- Plain `if`/`else` over a ternary.
- No lambda with a block body (`=> { ... }`): write a named method and pass it. A one-expression lambda is fine.
- Keep OOP simple and readable with limited inheritance.
- All imports at the top of the file.
- A program's entry point (Go's `main.go`) only starts the program: it calls one function in an internal package
  and exits on its error. Flag parsing, setup and the work itself live in internal packages.
- Follow DRY, KISS, YAGNI. Check whether the logic already exists before writing new code.

## Naming

- Where a file already has a naming pattern (casing, initialisms, prefixes), match it over these rules.
- Name a function for the steps it performs or the command it calls, not a generic verb: `EnrollAndEnableMFA`, not
  `SetupMFA`. `SendPendingNotifications`, not `Flush`.
- Name for the concept, not the tool or transport behind it: `OpenCommandPipe`, not `DialIPC`. `DriveIdPFlow`, not
  `DrivePKCEFlow`.
- A method that only returns a value is a noun, with no `Get` or `Resolve`: `PayloadEnrollMode`, `SavedZetConfig`.
  C# follows the .NET guidelines instead: a value with no parameters is a noun property (`SavedZetConfig`), and a
  method with parameters is a verb (`ParseUsername(url)`, `FormatProxyUrl(host, port)`).
- A parameter says what it is for, not its shape: `destination`, not `folder`.
- When a change alters what a thing's own body does or holds (scheme, unit, one vs many), rename it in the same
  change. A change to its callers or neighbors is no reason to rename it:
  `HttpUrl` to `HttpsUrl`, `StableFrameTimeoutMs` to `StableFrameMaxCaptures`, `PurgeIdentitiesByExternalId` to
  `PurgeIdentityByExternalId`.
- An assert helper names the exact fact it checks: `assertMfaEnabled`, not `assertValidMfaIdState`.
- Drop words the context already says: `RunWithTimeout` in a test package, not `RunTestWithTimeout`.

## Comments and docs

- Leave existing comments alone unless your change makes one wrong, then fix or delete it. Existing means present
  on the base branch: a comment this branch added is yours to fix. English only.
- Never decorate with banners and `==== section ====` bars.
- Documentation, when the code needs it, lives in the docstring of the function or class it describes. Separate docs
  files only when a concept cannot be expressed in code. Never duplicate documentation across files.
- Write a comment or docstring only when it carries what the canon's `no-narrating-comments` allows. Before a
  review, reread each comment the change adds against that rule and delete the ones it would flag.

## Error handling

- Raise errors explicitly. Never silently ignore them.
- Use specific error types that indicate what went wrong. Avoid catch-all handlers that hide the cause.
- Error messages must be clear, actionable, and carry enough context to debug: request params, response
  body, status codes.
- No fallbacks unless I explicitly ask for them.
- Retry external API or service calls only in long-running processes (services, daemons, UI clients): warn on each
  retry, then raise the last error. Scripts and CI steps call once and fail, since a rerun is the retry.
