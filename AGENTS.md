# AGENTS.md: Mortang · Tell Me a Story

Rules for any coding agent working in this repo. This file is the rule text. `.cursor/rules/mortang-contract.mdc` always applies and only points here. `.cursor/rules/architecture.mdc` and `.cursor/rules/coding.mdc` only point at sections of this file. They add no rules and hold no gates. `.cursor/rules/pstack-models.mdc` always applies the Bill-approved medium pstack budget; cheap lanes are in § Cheap lanes and docs. It is not a pointer and is not restated here.

## What governs a task
1. The one section of the task's plan in `docs/superpowers/plans/`, or the one Notion spec section the task links, and the product decisions that section cites (roadmap, "Product decisions"). § Build contract item 1 is the intake rule.
2. This file: layout, gates, code rules, § Architecture and layers, and § Build contract.
3. Older notes in `docs/impl-spec/`, `docs/plans/`, and `docs/m14-review/` are history. Read one only when the linked plan section cites it. `docs/design-doc/` holds locked decisions, including `docs/design-doc/ci.md`. A current plan wins over that history.
4. For any UI slice, required intake is the cited `docs/ux/` section(s), the committed contact sheet, and the cited Stitch screen IDs. Stitch is the visual lock. The UX doc supplies the exact tokens and numbers, in sync with Stitch.

If the code and the plan disagree, stop and report the difference. Do not reconcile silently. Chat is never a lock. If a Notion spec and a repo plan both cover the task and they disagree, stop and report in a draft PR body. Do not pick a winner.

## Layout
- `apps/tell_me_a_story/`: Flutter client (iOS, iPad, and web). Dependencies are in `apps/tell_me_a_story/pubspec.yaml`. The client uses `supabase_flutter` and `go_router`.
  - `lib/main.dart` starts the app and calls `initSupabase()`. `lib/app.dart` holds the app widget.
  - `lib/core/config/env.dart` reads `--dart-define` values. `lib/core/supabase/supabase_init.dart` builds the anon client. `lib/core/` also holds navigation, the router, and theme tokens.
  - `lib/data/`: PostgREST and edge-function gateways (`*_api.dart`) and session helpers. RPC error text goes through `mapRpcError` in `lib/data/rpc_error.dart`.
  - `lib/features/<feature>/`: screens.
  - `test/`: Flutter tests. The color guard is `test/core/theme/no_hardcoded_colors_test.dart`.
  - `integration_test/`: end-to-end flows (`integration_test/flows.md` and `integration_test/e2e_test.dart`). The manifest check is `e2e/check_flows.sh` at the repo root.
- `supabase/migrations/`: schema, row level security, storage policies, and SQL functions. A schema change is a new file here. Never edit a migration that has been applied.
- `supabase/functions/`: Deno edge functions. Shared code is in `supabase/functions/_shared/`. Tests are `supabase/functions/*/*_test.ts`. Add each new function to `supabase/config.toml`; the Supabase GitHub integration deploys only the functions declared there, from `main`, on each merge. `supabase/functions/_shared/config_functions_test.ts` fails when a function folder has no `[functions.<folder>]` block.
- `supabase/tests/`: pgTAP.
- `Makefile` and the README Tests block are the local commands. Tool versions are pinned in `.github/workflows/ci.yml`.

## Work rules
- Build only what the plan lists. Do not add or remove a feature, screen, endpoint, table, or dependency on your own. If it is unclear, stop and ask.
- Prefer the simplest implementation that meets the spec. Do not add abstraction layers or helpers beyond what the spec names or § Code rules force (for example, extract a private widget when a `build` method would exceed 40 lines).
- No direct push to `main`. Do not merge into `main`.
- TDD: write the failing test, make it pass, then refactor with the tests green.
- A schema change is a new SQL file under `supabase/migrations/`. Never edit a migration that has been applied.
- Every PR follows § Build contract (intake, scope, pre-PR checks, stop-and-report). It adds to these rules and relaxes none of them.

## Execution

Work directly in the repo. Do not spawn nested worker subagents for a single-PR slice. Make the first commit within 15 minutes. End the run after opening the PR, without watching CI. Do not take VM screenshots.

After each commit, run the size check in § Build contract item 2.6. Over the cap, stop per § 5.

Coding-agent briefs use [`docs/process/coding-agent-brief-template.md`](docs/process/coding-agent-brief-template.md).

## Cheap lanes and docs

Lanes 1 (copy), 4 (bug fix), and docs use the cheap rules below; lanes 2 (UI), 3 (big feature), and 5 (small feature) use the full medium setup in `.cursor/rules/pstack-models.mdc`.

Lane 1 (copy), lane 4 (bug fix), and docs agents omit the Task `model` and run on the parent model. Do not use arena, swarm, interrogate, or architect.

Docs agents work alone with no subagents. Skip local Makefile targets and Flutter or Deno test runs; CI runs them. Edit only the files named in the brief; do not explore beyond them. At most one review-fix round.

## Gates
Run from the repo root unless the command names another directory. Paste the output in the PR body. CI is `.github/workflows/ci.yml`. It runs four jobs, `flutter`, `deno`, `pgtap`, and `e2e`, on pull requests to `main` and on pushes to `main`. There is no path filter.

| Gate | Command | Baseline |
|---|---|---|
| Format | `dart format --output=none --set-exit-if-changed .` in `apps/tell_me_a_story` | 0 files changed |
| Analyze | the `flutter` job's analyze step | at most `ANALYZE_CEILING` issues (27), and no `error •` line |
| Flutter tests | `make test` | all passing, and never fewer tests |
| Deno | `deno check supabase/functions/*/index.ts supabase/functions/_shared/*.ts`, then `deno test --allow-env --allow-read=supabase/functions supabase/functions` | check clean, tests passing |
| pgTAP | `make db-test` | all passing |
| Flow manifest | `bash e2e/check_flows.sh` | exits 0 |
| Hit-test on binding | `bash scripts/tools/check_hit_test_on_binding.sh` | exits 0 |
| End-to-end drive | the CI `e2e` job | `flutter drive` of `integration_test/e2e_test.dart` on local Supabase |

- `make test` runs `flutter test` in `apps/tell_me_a_story`. `make db-test` runs `supabase test db`.
- The README Tests block is `supabase db reset`, then `supabase test db`, then `cd apps/tell_me_a_story && flutter test`. Local Supabase has to be up for the database commands.
- `e2e/check_flows.sh` fails when `apps/tell_me_a_story/integration_test/flows.md` and the `testWidgets` names in `apps/tell_me_a_story/integration_test/e2e_test.dart` disagree. The manifest lists flows C1 through C9.
- The analyze ceiling is `ANALYZE_CEILING: 27` in `.github/workflows/ci.yml`. Lower it when you fix issues. Never raise it. Do not add `// ignore:` or `// ignore_for_file:` to pass a gate.
- `docs/design-doc/ci.md` is the CI lock. It names the same four jobs.

## Review gates

Review follows one order. A later gate starts only after the earlier gate passes. On UI PRs, once CI is green, Dinesh (code review) and Mugatu (Deploy Preview vs Stitch) review the same head in parallel; Monica starts only after both PASS.

- Docs-lane (`AGENTS.md`, `.cursor/`, `docs/`) = Dinesh PASS only.
- Non-UI build PRs = Dinesh PASS → CI green → Monica PASS.
- UI build PRs = CI green → Dinesh PASS and Mugatu PASS (Deploy Preview vs Stitch), in parallel on the same head → Monica PASS.
- When more than one reviewer leaves findings on the same head (code review and Deploy Preview visual review), the coordinator relays them in one message. Fix all findings in one pass, re-run the § Build contract item 4 CI parity commands, push once, and report once. Do not push partial fixes between reviewers.

## Code rules
- No swallowed errors. Every catch shows or returns a mapped message, or rethrows.
- No bare `catch` in `lib/`. `test/architecture/no_bare_catch_test.dart` and the `avoid_catches_without_on_clauses` lint both require an `on` clause. Two files are exempt, each for a reason: `lib/core/supabase/auth_user_id.dart` returns null when Supabase throws `AssertionError` before initialize, and `lib/features/all_stories/all_stories_loader.dart` unwraps `ParallelWaitError` and rethrows the original gateway error. `test/architecture/no_object_or_error_catch_test.dart` is the guard that names those two files.
- Database failures that the product handles use one of these prefixes on the exception message: `NOT_FOUND:`, `FORBIDDEN:`, `VALIDATION:`, `INVITE_INVALID:`. The client reads them only in `mapRpcError` (`lib/data/rpc_error.dart`). The edge-function copy is `mapRpcError` in `supabase/functions/_shared/manage.ts`. A new prefix needs Bill's approval. Messages are user-facing detail after the prefix. Do not put raw database text in them.
- UI uses only `lib/core/theme/album_theme.dart` tokens. `test/core/theme/no_hardcoded_colors_test.dart` fails on `Color(0x` or `Colors.` anywhere else in `lib/`. Its skip list names files by exact path from `lib/` and only shrinks. Never add a path. A new token needs Bill's approval.
- No new user-facing copy without Bill's approval.
- No new dependencies without Bill's approval. Pin majors. Do not upgrade a package in passing. An approved dependency also needs the dependency note in § Build contract item 6. A note never stands in for the approval.
- `lib/` layer rules are only in § Architecture and layers item 1. Follow that item.
- Only `lib/core/config/env.dart` calls `String.fromEnvironment`. Defines are compiled in. They are never secrets in git.

## Anti-overbuild

Bill approved these rules on Dec 8, 2026.

- Plan before code. The first push, within 15 minutes, is a draft PR. The body holds a short plan: the files to touch, the approach, and a production-line estimate. The estimate is the § Build contract item 2.6 count in `git diff --stat origin/<base>...HEAD`. Keep the estimate at 300 or fewer so review fixes stay under the 380 cap. Over 300, or new machinery: stop after the push and report. New machinery is hand text measurement such as `TextPainter`, a custom `RenderObject` or `RenderBox`, a new state machine, or a parallel copy of an existing widget. Do not write that code until the coordinator relays a ruling.
- Framework first. When a built-in Flutter widget can do the behavior, use it. Cap height with `ConstrainedBox` and `maxHeight`, plus `Text` `maxLines` and ellipsis. Animate size with `AnimatedSize`. Do not pre-measure layout by hand.
- Put the deletion or retirement of an old layout or code path in its own PR.
- Overbuild tripwire. The `flutter` job runs `bash scripts/tools/check_overbuild.sh` after checkout. The script fails when a Dart file under `apps/*/lib/` contains `TextPainter`, or declares a class that extends `RenderObject`, `RenderBox`, `RenderProxyBox`, or another `Render*` base, unless that path is listed in `scripts/tools/overbuild-allowlist.txt`. The allowlist is one path per line, and `#` starts a comment. Adding a path needs an architecture ruling stated in the PR body.
- Bill's 2026-12-08 ruling grandfathered Family Thread `card_chips.dart`, `story_card.dart`, `thread_beat_tile.dart`, `thread_centre_sliver.dart`, `thread_settle_size.dart`, and `card_slot.dart` (allowlist that path only once #306 has merged into the feature branch). Add those paths in the `main` → `client/ft-family-thread` sync PR that first brings in this tripwire, not on `main` before the files exist. `expanded_card.dart` is not grandfathered. Every other new allowlist entry still needs Gilfoyle's ruling in the PR body.

## Architecture and layers

Extends Layout, Work rules, and Gates. Item 1 is the only statement of the `lib/` layer rules. `.cursor/rules/architecture.mdc` points here and adds no rules.

1. `lib/main.dart` calls `initSupabase()` in `lib/core/supabase/supabase_init.dart`. That function builds the anon client from `Env` in `lib/core/config/env.dart`. It does not read the service role key. `lib/app.dart` holds the router widget. `lib/core/` holds config, navigation, the router, Supabase init, and theme. `lib/data/` holds `*_api.dart` gateways and session helpers. `lib/features/<feature>/` holds screens. Session state lives in `lib/data/`. Import rules for `lib/` (paths are relative to `apps/tell_me_a_story/lib/`; `import` and `export` both count, whether written as `package:tell_me_a_story/` or as a relative path):
   - `state/` does not exist. No file may be added under it, and nothing may import it.
   - `main.dart` and `app.dart` may import anything under `lib/`.
   - `core/router/` may import `core/`, `data/`, and `features/`. It is the only part of `core/` that wires screens to routes.
   - The rest of `core/`, meaning `core/config/`, `core/supabase/`, `core/theme/`, and `core/navigation/`, may import only `core/`. It must not import `data/` or `features/`.
   - `data/` may import only `data/`, `core/config/`, and `core/supabase/`. It must not import `features/`, `core/router/`, `core/theme/`, or `core/navigation/`.
   - `features/<feature>/` may import `core/`, `data/`, and other features. Imports from one feature to another are allowed and are not checked. Code that is not a screen and is shared by two or more features belongs in `data/` or `core/`.
   - `lib/features/` and `lib/core/` outside `core/router/` and `core/supabase/` do not import `package:supabase_flutter`, except the paths in `test/architecture/no_feature_supabase_import_test.dart`. That list only shrinks. Signed-in user id and signed-in state come from `CurrentSession` in `lib/data/current_session.dart`, which calls `readAuthUserId` in `lib/core/supabase/auth_user_id.dart`.
   `test/architecture/lib_import_boundaries_test.dart` enforces these rules. Violations that already exist are listed in that test's `temporaryImportBoundaryViolations`, one `importer -> target` entry per import, with no line numbers. The list may only shrink. The test fails when an entry no longer matches. Adding an entry, loosening a rule, or creating `state/` is a stop-and-report to Gilfoyle.
2. The client talks to Supabase through `supabase_flutter`. New wrappers go in `apps/tell_me_a_story/lib/data/<name>_api.dart`. Screens go in `lib/features/<feature>/`. Follow the constructor pattern already in that folder. A screen takes the gateway as an optional argument and uses the live `*Api()` only when the argument is null. Tests pass a fake.
3. Schema, row level security, storage policies, and SQL functions live in `supabase/migrations/`. `supabase/migrations/20260923000004_rls.sql` enables row level security. `supabase/migrations/20260923000005_storage.sql` creates the private `story-photos` bucket. A change is a new migration file. Never edit a migration that has been applied.
4. Edge functions live in `supabase/functions/<name>/index.ts`. Shared helpers live in `supabase/functions/_shared/`. `userClient` and `serviceClient` are in `supabase/functions/_shared/supabase.ts`. pgTAP lives in `supabase/tests/`.
5. Rights come from row level security and from SQL functions that read `auth.uid()`. Do not trust a client-sent user id, family id, or role as permission. An edge function that changes data takes the caller's bearer token and uses `userClient`. `serviceClient` stays in edge functions. The Flutter app does not construct it.
6. The `story-photos` bucket is private. Storage policies on `storage.objects` check family membership. Read and write photos through the data gateways and those policies. `validate-invite-token` is the public invite preview. A rejected token returns `valid: false` and a null family name.
7. A handled database failure uses `raise exception` with one of `NOT_FOUND:`, `FORBIDDEN:`, `VALIDATION:`, or `INVITE_INVALID:`. On the client, `lib/data/rpc_error.dart` is the only file that reads a `PostgrestException`'s `message` or `code`, and it reads them only through these three functions:
   - `mapRpcError(error)` returns the trimmed detail after one of the four prefixes at the start of the message, or null when none matches.
   - `rpcErrorPrefix(error)` returns which of the four prefixes starts the message, as an enum with exactly four values, or null. A gateway that shows fixed catalog copy for a prefix (for example the §12 origin copy) picks the copy from this result.
   - `rpcConstraintViolation(error, sqlstate, constraint)` is true only when `error.code` equals that SQLSTATE and the message names that exact quoted constraint (for example `23505` and `"story_people_pkey"`). The code alone or the constraint alone is not a match. Each call site names one SQLSTATE and one constraint that exists in `supabase/migrations/`.
   Prefix checks use `startsWith` on the trimmed message and never `contains`. Nothing returns, shows, or wraps raw database text. When no function matches, the caller rethrows or shows the copy already on the screen. `mapRpcError` in `supabase/functions/_shared/manage.ts` maps the same four prefixes to HTTP status codes. Do not add a fifth prefix. Do not match error text anywhere else, whether with `contains`, a regex, or `toString()`. Do not catch a missing-column or missing-table error to retry a different query; a missing column is a deploy bug. Leave existing message text in place; rewriting one is a copy change for Bill. Anything these rules do not cover is a stop-and-report to Gilfoyle. `test/architecture/rpc_error_text_reads_test.dart` enforces this rule. It scans every `.dart` file under `apps/tell_me_a_story/lib/` except `lib/data/rpc_error.dart`. For each variable bound by a `catch` clause that is untyped or typed `Object`, `Exception`, `PostgrestException`, `FunctionException`, `AuthException`, or `StorageException`, it fails on `e.message`, `e.code`, `e.details`, `e.hint`, `e.toString(`, or `e` interpolated into a string (`$e` or `${e`). In those same files it also fails on any `.toString().contains(`, `message.contains(`, or `code ==`. In `lib/data/rpc_error.dart`, `.contains(` may appear only inside `rpcConstraintViolation`, and the test fails on any other occurrence. Hits that already exist are listed in that test's `temporaryErrorTextReads`, one `path: pattern: count` entry each, with no line numbers. The test fails when a file's actual count differs from its entry. The list may only shrink. The test fails when an entry no longer matches. Adding an entry or loosening a pattern is a stop-and-report to Gilfoyle.
Edge function errors. The wire codes are defined once, in supabase/functions/_shared/error_codes.ts: `export const ERROR_CODES = ["NOT_FOUND", "FORBIDDEN", "VALIDATION", "INVITE_INVALID", "AUTH_REQUIRED"] as const; export type ErrorCode = typeof ERROR_CODES[number];`. Every invite failure (expired, already used, revoked, unknown, or a deleted family) is INVITE_INVALID, and `message` says which. errorResponse in _shared/cors.ts takes `code: ErrorCode`, and so does the `code` field of the validate-invite-token decision, so adding a code is a compile error and needs a PRD reason. `message` is a prefix detail, a plain-English invite reason, or GENERIC_ERROR ("Try again"), and never contains an RPC or function name or internal payload text such as "returned no id". Programmer-error messages ("<field> is required", "Method not allowed", "Invalid JSON body") are a logged M2 follow-up.
On the client, rpc_error.dart is also the only file that reads a FunctionException or an edge error body. It does so through one function: `EdgeError edgeError(Object errorOrBody)`, which returns `class EdgeError { final EdgeErrorCode code; final String message; }`. It accepts a FunctionException (it reads `.details`) or a decoded response body map. `code` maps an exact wire-string match to EdgeErrorCode, and anything else becomes `validation`. `message` is the body's `message` when the code matched and the message is a non-empty String, otherwise "Try again". There is no reasonPhrase, no "Request failed", and no other fallback text.
InviteApiException and ManageFamiliesException carry `EdgeErrorCode code` (not String) plus `message`. Both API clients build them only from edgeError(...), both on the FunctionException catch and on the unexpected-status branch, or with a literal enum for client-side AUTH_REQUIRED.
UI reads the code with an exhaustive `switch (error.code)`, never `==` on a code. The guard's `code ==` pattern is textual and would flag an enum compare too.
Client payload failures, any malformed success payload (a missing id or expires_at), throw ManageFamiliesException(EdgeErrorCode.validation, "Try again"), so no internal text can reach a message.
A parity test (test/architecture/edge_error_codes_parity_test.dart) reads ../../supabase/functions/_shared/error_codes.ts and requires its ERROR_CODES list to equal the EdgeErrorCode wire strings, in order.
8. The Flutter app does not open Postgres on its own. It uses the Supabase client. The service role key, `RESEND_API_KEY`, and `RESEND_FROM` stay out of the client and out of git.
9. CI (`.github/workflows/ci.yml`) runs `flutter`, `deno`, `pgtap`, and `e2e` on pull requests to, and pushes to, `main` and the active feature branch listed in `.github/workflows/ci.yml`. There is no path filter.
   - `flutter` runs `bash scripts/tools/check_overbuild.sh` and `bash scripts/tools/check_hit_test_on_binding.sh` from the repo root after checkout (§ Anti-overbuild and § Gates), then in `apps/tell_me_a_story`: `flutter pub get --enforce-lockfile`, `dart format --output=none --set-exit-if-changed .`, the analyze ceiling, and `flutter test`.
   - `deno` runs `deno check supabase/functions/*/index.ts supabase/functions/_shared/*.ts` and `deno test --allow-env --allow-read=supabase/functions supabase/functions`.
   - `pgtap` runs `supabase db start`, `supabase test db`, and the splinter advisors check against `supabase/advisors-baseline.json`.
   - `e2e` runs `bash e2e/check_flows.sh`, then `flutter drive` against local Supabase. The drive target is `apps/tell_me_a_story/integration_test/e2e_test.dart`.
   Tool pins in that workflow are Flutter `3.47.7`, Deno `2.9.4`, and Supabase CLI `2.121.0`. A bump of any pin is its own PR and needs Bill's approval.

## Build contract

Extends Work rules, Gates, and Code rules. Architecture, layers, access control, and which CI jobs must stay green live in § Architecture and layers. This section does not change those rules. Each item has a Check that a reviewer can read from the diff or the PR body. Send the PR back when a Check fails.

### 1. Intake
1. Read only the one plan or spec section the task links (path and heading), the product decisions that section cites, this file, and the files that section names. Read `docs/impl-spec/`, `docs/plans/`, or `docs/m14-review/` only when that section cites it. For any UI slice, required intake is the cited `docs/ux/` section(s), the committed contact sheet, and the cited Stitch screen IDs. Stitch is the visual lock. The UX doc supplies the exact tokens and numbers, in sync with Stitch.
2. Copy that section's acceptance items into the PR body as a checklist under **Spec**, with the path and heading.
3. Stop and report (item 5) when the section is missing, unclear, contradicts the code, contradicts another linked section, or needs something it does not list. Do not improvise. When a Notion spec and a repo plan both cover the task and they differ, stop and report in a draft PR body. Do not pick a winner.
Check: The PR body has **Spec** with one path and heading and the acceptance checklist. Every changed file traces to an item in it. A UI slice names the cited `docs/ux/` section(s), the committed contact sheet, and the cited Stitch screen IDs.

### 2. Branch and PR scope
1. One PR is one milestone of one plan, and one lane. Branch from current `main`. Never push to `main` or merge into `main`.
2. Touch only files the milestone needs. No drive-by refactors, renames, reformatting of untouched files, or upgrades.
3. A new file under `supabase/migrations/` is in scope only when the milestone changes the schema. Never edit a migration that has been applied.
4. A lane is the path set the milestone declares. The lanes are the client at `apps/tell_me_a_story/`, the backend at `supabase/`, and docs at `AGENTS.md`, `.cursor/`, and `docs/`.
5. Name the branch `<lane>/<milestone>-<slug>`. Name a docs branch `docs/<slug>`, with no milestone.
6. The 380-line cap applies to hand-written production code diffs only. Tests do not count toward the cap. Do not count migration SQL toward the cap. Measure with `git diff --stat origin/<base>...HEAD`, where `<base>` is the PR's base branch. Count additions plus deletions of hand-written production code only; when the diff also contains tests or migration SQL, subtract those lines before comparing to 380. After each commit, if that production-code total exceeds 380 lines, stop, push, and open a draft PR with the overrun under **Stop-and-report**. Do not keep building past the cap. Mechanical `main` → feature-branch sync merges and approved docs PRs are exempt from the cap and the size stop. Keep DB migration PRs separate from UI PRs so Deploy Previews do not hit unapplied hosted schema.
Check: The PR body names **Milestone** and **Lane**. `git diff --stat origin/<base>...HEAD` lists only files in that lane and milestone. The diff has no unrelated hunks. Hand-written production code in the diff stays within 380 lines. Tests and migration SQL do not count toward that total. Mechanical `main` → feature-branch sync merges and approved docs PRs are exempt from the cap and the size stop.

### 3. Code rules for new and changed code
1. Keep a new or changed function or method body to at most 40 lines. Count a Flutter `build` method, and extract a private widget instead of letting `build` grow past that. Take at most 4 positional parameters. Use named parameters past that.
2. Give each new file one public top-level type, and name the file after that type in snake_case. SQL migrations and edge-function `index.ts` files are exempt.
3. Follow the gateway pattern already in the folder. A screen in `lib/features/` takes the gateway (`lib/data/*_api.dart`) as an optional constructor argument. The live `*Api()` is only the default when that argument is null. Tests pass a fake. `lib/main.dart` may construct the live gateways it passes into the router.
4. When behavior varies by kind, use a Dart `sealed` class and an exhaustive `switch`. Do not add a chain of `is` checks, `runtimeType` checks, or a string-keyed `if` ladder.
5. Do not add a state-management, dependency-injection, error-handling, or result library, and do not add a new error or result pattern. That is a dependency (item 6) and an architecture question. Stop and report. A new error pattern means anything other than the five rules in Client gateway errors.
Check: Function bodies and parameter lists in the diff stay within these limits, or the PR body names each exception and the reason. A new screen that calls a gateway takes that gateway as a constructor argument. The diff adds no new `is` or `runtimeType` dispatch chain.

### Which skill when

Read the skill at `.cursor/skills/<name>/SKILL.md` before the work in that row.

| When | Read |
|---|---|
| Bug fix | `tdd-bug-fix` and `fix-root-causes` |
| Any change with tests | `test-behavior-not-implementation` |
| Validation, errors, adapters, or endpoints | `boundary-discipline` |
| Before you declare the work done, or before you open the PR | `prove-it-works` |

### 4. Pre-PR checklist
Run these commands. They are the commands in the four jobs of `.github/workflows/ci.yml`. `make test` covers only the `flutter` job's `flutter test` step, so run every step of that job exactly as CI does, then run the other jobs' commands that apply to the files you touched. Paste the raw output in the PR body before reporting done, and rerun these commands after every review-fix push. No paste means the PR is not done.

1. From the repo root, run `bash scripts/tools/check_overbuild.sh` and `bash scripts/tools/check_hit_test_on_binding.sh`.
2. In `apps/tell_me_a_story`, run `flutter pub get --enforce-lockfile`.
3. In `apps/tell_me_a_story`, run `dart format --output=none --set-exit-if-changed .`.
4. In `apps/tell_me_a_story`, run the analyze step from the `flutter` job. The issue count is at most 27. An `error •` line fails.
5. Run `make test` from the repo root. It must pass. The test count does not drop.
6. From the repo root, run `deno check supabase/functions/*/index.ts supabase/functions/_shared/*.ts` and `deno test --allow-env --allow-read=supabase/functions supabase/functions`.
7. With local Supabase up, run `make db-test`. The README Tests block runs `supabase db reset`, then `supabase test db`, then Flutter tests.
8. Run `bash e2e/check_flows.sh`. It must exit 0. The CI `e2e` job also runs `flutter drive`. In **Gates**, write exactly `e2e: check_flows passed locally. flutter drive runs in the CI e2e job.`
9. Paste `git diff --stat origin/<base>...HEAD` and a clean `git status`, where `<base>` is the PR's base branch.
10. Under **Skills**, name every skill from the table above that applied. Write `None` only when no row applies.
11. For every new parameter, branch or option, name the real caller and the input that reaches it; if there isn't one, delete it.
Check: The PR body has a **Gates** section with raw output for each applicable command above (full `flutter` job steps for client changes), or the exact end-to-end line from step 8, including after every review-fix push. **Skills** names the skills that applied, or `None`.

### 5. Stop-and-report
Stop work on the blocked file. Keep doing unblocked work in the same milestone. The 380-line cap is a whole-PR stop: do not keep building other files once the cap is exceeded. Put the block below under **Stop-and-report** in the PR body. Always open that PR as a draft. Stop-and-report always goes in a draft PR body. Use the same block when a Notion spec and a repo plan disagree, and do not pick a winner.

- Task: plan or spec path and heading, Milestone, and Lane.
- Blocked by: quote the exact spec line or rule, and its path.
- Found: what the code or the repo actually has, with the path, symbol, or command output.
- Gap: what is missing or in conflict, in one sentence.
- Options: up to 3. Implement none of them.
- Done meanwhile: the unblocked items you finished.
- Owner: Gilfoyle for architecture. Erlich or Bill for process, scope, copy, and dependencies.
Check: Every deviation from the spec appears in this block. The diff contains no code for an option that nobody has chosen.

### 6. Dependency note
Any added or changed entry in `apps/tell_me_a_story/pubspec.yaml`, or any version pin in `.github/workflows/ci.yml` (Flutter, Deno, or the Supabase CLI), needs Bill's approval (Code rules) and this block under **Dependency note** in the PR body. A note never stands in for that approval.

- Package and version: `name: ^x.y.z` (major pinned) in `apps/tell_me_a_story/pubspec.yaml`, or the tool pin and its file.
- What it is: one sentence.
- Why this spec item needs it.
- Alternatives considered: at least (a) no new dependency, using code or an SDK already in the repo, and (b) one other package. Say why not, for each.
- Approval: Bill, and where he approved it.
Check: The diff touches a dependency in `apps/tell_me_a_story/pubspec.yaml`, `apps/tell_me_a_story/pubspec.lock`, or a tool pin in `.github/workflows/ci.yml` only when the PR body has a complete **Dependency note**, and a complete note is present only when such a diff exists. The lockfile has no version bump of an unrelated package.

### 7. Typed errors
1. In Dart, never throw a `String`, a number, a `Map`, or a bare `Exception(...)`. A handled database failure uses one of `NOT_FOUND:`, `FORBIDDEN:`, `VALIDATION:`, or `INVITE_INVALID:` on the message. The client maps that message only in `lib/data/rpc_error.dart`. The edge-function copy is `supabase/functions/_shared/manage.ts`. A new prefix needs Bill's approval.
2. Use `Error` subclasses (`StateError`, `ArgumentError`, and the rest) for programmer bugs only. Never catch one to choose a behavior.
3. Catch by type, with `on PostgrestException catch (e)`, `on FunctionException catch (e)`, `on AuthException catch (e)`, or another named type. A bare `catch` follows the Code rules bullet. On the client, showing the product message goes through `mapRpcError`. Never write `catch (_) {}`.
4. Never branch on raw error text outside `lib/data/rpc_error.dart` and `mapRpcError` in `supabase/functions/_shared/manage.ts`. Do not write `toString().contains(`, `message.contains(`, `.contains(` on an error message, or a `startsWith` check for those prefixes in a screen, a gateway, or a new edge function. Branch by calling `mapRpcError`, `rpcErrorPrefix`, or `rpcConstraintViolation`.
5. Every new prefixed failure has a test that asserts the prefix or the mapped detail.
Check: The added lines contain none of `throw '`, `throw "`, `throw Exception(`, `catch (_) {}`, `.toString().contains(`, `message.contains(`, or `text.contains(`. Each new prefixed failure has a matching test. Error-text reads exist only in the three functions in `lib/data/rpc_error.dart` and in `mapRpcError` in `supabase/functions/_shared/manage.ts`. `test/architecture/rpc_error_text_reads_test.dart` passes, and `temporaryErrorTextReads` did not grow. No code catches a missing-column error to retry. edge_error_codes_parity_test passes. `reasonPhrase` appears nowhere in lib/.

### 8. Tests
1. Ship tests in the same PR as the code. Write the test first (Work rules: TDD). The PR body has a **TDD log** with each new test name and the failure line from before the fix.
2. A changed non-generated file under `apps/tell_me_a_story/lib/` has a new or changed test under `apps/tell_me_a_story/test/`. A changed migration has a new or changed pgTAP file under `supabase/tests/`. A changed edge function has a new or changed `supabase/functions/*/*_test.ts`. Name any exception in the PR body, with a reason.
3. Never lower the test count. Do not delete a test. Do not add `skip:`, `@Skip`, or a tag change that moves a test out of `flutter test`, `deno test`, or `supabase test db`, unless the spec says so.
4. Assert what a user or a caller can observe: widget finders and text, return values, and the mapped RPC detail. Do not assert on private members. Input tables (for example a table of malformed payloads) are fine. A table that restates the code's own mapping (every enum value → the same output as the switch) is not, unless the spec says why. For a UI slice, before opening the PR, pin each measurable number the brief lists from the spec and cited `docs/ux/` in a behavior widget test (assert rendered size or color via finders). `make test` passes with no `--dart-define` and does not call the hosted project.
5. Do not edit `test/core/theme/no_hardcoded_colors_test.dart` to make a color pass, except to shrink its skip list.
Check: The diff pairs each changed source file with a test change. It removes or skips no test. The **TDD log** is present. Any color-guard edit only shrinks the skip list.

### 9. Do not
1. Push to `main`, or merge into `main`.
2. Edit outside the PR's lane or milestone, or bundle two milestones.
3. Add a dependency, feature, screen, endpoint, table, error prefix, theme token, or user-facing copy that the spec does not list and Bill has not approved.
4. Raise the analyze ceiling, add a path to a skip list, or add `// ignore:` or `// ignore_for_file:` to get past a gate.
5. Delete, skip, or weaken a test to go green.
6. Edit a migration that has been applied.
7. Edit the plan or the spec so that it matches your code.
8. Add a `TODO` or `FIXME` without a Stop-and-report entry for it.
9. Deploy Netlify, or change the hosted Supabase project `lchytafmnuefrgkguynt`, unless Bill asks. The GCP project `story-line-app` is not this repo's target. Do not put a secret in code, docs, or chat (Off limits).
10. Improvise around a spec gap. Stop and report.
11. Add a nested `AGENTS.md`, a `CLAUDE.md`, or a `.cursorrules`.
12. Keep building after the 380-line cap is exceeded.
Check: None of these appear in the diff or the PR body.

### Client gateway errors

Product failures from Postgres reach the screen through `mapRpcError`.

1. Gateways in `lib/data/` let `PostgrestException` and `FunctionException` pass through. They map only by letting the caller use `mapRpcError`. They do not turn a failure into null, false, or an empty result. The one exception is a method whose locked spec says not-found and unreadable look the same.
2. `lib/data/rpc_error.dart` holds `mapRpcError`, `rpcErrorPrefix`, and `rpcConstraintViolation`, as defined in § Architecture and layers item 7. `mapRpcError` returns the trimmed detail after `NOT_FOUND:`, `FORBIDDEN:`, `VALIDATION:`, or `INVITE_INVALID:`, or null when none of those prefixes start the message. Screens show that detail, gateway catalog copy chosen from `rpcErrorPrefix`, or the copy already on the screen when the result is null.
3. The edge-function copy is `mapRpcError` in `supabase/functions/_shared/manage.ts`. It maps the same four prefixes to status codes. A new edge function uses that function. It does not keep a second list of prefixes.
4. A failure that matches none of the four prefixes is a stop-and-report to Gilfoyle. Do not invent a type (item 5's GatewayReadException is the one sanctioned type) or a fifth prefix.
5. A screen that only needs 'the read failed' wraps the gateway call in `guardRead` (`lib/data/gateway_read.dart`) and catches `on GatewayReadException`. guardRead converts only its listed named types and carries no error text. Adding a type to that list is a stop-and-report to Gilfoyle. Screens that show a mapped detail still catch in a data helper and use `mapRpcError`. New screens add no `on Exception`.

A new error pattern means anything other than these five rules.

### PR body sections

Use this order. Spec, Milestone, Lane, Changes, Visual acceptance, Gates, TDD log, Tests, Skills, Dependency note (or "None"), Stop-and-report (or "None").

**Visual acceptance** is required.

- A UI PR lists the cited Stitch screen IDs and the cited `docs/ux/` section(s). Mugatu verifies the Netlify Deploy Preview at 1280px and at 390px against the dedicated synthetic fixture family per FT-R15. Coding agents do not take VM screenshots and never attach real-family or prod screenshots to this public repo.
- For a UI slice, the brief lists the spec's and cited `docs/ux/` measurable numbers (widths, heights, tap targets, padding, colors, text scale). The PR body has a table with one row per number: the value, its spec or UX section, and the test name. Pin each number in a test per § Build contract item 8.
- A non-UI or docs PR states `N/A (non-UI)`.

## Off limits
- No secrets in code, docs, or chat. Keep the Supabase service role key (`SUPABASE_SERVICE_ROLE_KEY`), `RESEND_API_KEY`, and `RESEND_FROM` out of git. Do not commit `.env` files. `supabase/functions/.env.example` is the example and holds no secret values.
- No production or hosted config changes (web hosting, DNS, the Supabase project, mail provider keys) unless Bill asks.
- Hosted deploy is Netlify (`netlify.toml`) plus the Supabase project `lchytafmnuefrgkguynt`. Run it only when Bill asks. The Netlify site's environment holds no server secrets: no `SUPABASE_SERVICE_ROLE_KEY`, no `SUPABASE_JWT_SECRET`, and no database URL. The web build needs only the public Supabase URL and anon key, plus a Mapbox public `pk.` token restricted to the app's URLs. Never add a server secret to `netlify.toml` or suggest one for Netlify env.
- The GCP project `story-line-app` is not this repo's target.
