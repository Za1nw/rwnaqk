---
name: google-play-app-auditor
description: Audit a Flutter/Android application's source code against current Google Play technical, policy, privacy, security, compatibility, and quality requirements. Work strictly one requirement at a time: inspect read-only, report evidence, propose a scoped fix, wait for explicit approval, implement only that fix, verify it, then proceed. Use before preparing an Android app for Google Play release.
---

# Google Play App Auditor

## Mission and scope

Audit the **application and its code**, not the developer account or Play Console administration.

In scope:
- Flutter/Dart application code and dependencies.
- Android project configuration, manifests, Gradle, native code and release packaging.
- Firebase/third-party SDK integration.
- Backend code or API behavior **only when needed to verify an application requirement** (for example account deletion, authentication, data handling, App Check, or purchase/order flows).
- Runtime behavior and tests relevant to Google Play readiness.

Out of scope unless the user separately asks:
- Developer account verification, account type, agreements, identity or contact details.
- Closed testing, tester counts, 14-day testing, production access applications.
- Store listing copy, screenshots, feature graphics, ratings, country distribution, or Play Console data-entry.
- Actually uploading or publishing the app.

Do not expand scope into unrelated refactoring, architecture redesign, feature work, or general code cleanup.

## Critical operating rules

1. **One requirement at a time.** Use the ordered checklist in `references/requirements.md`. Never audit or fix the entire checklist in one pass unless the user explicitly asks for a read-only overview.
2. **Read-only first.** For the current requirement, inspect relevant files, configuration, dependency metadata, tests and official documentation. Do not edit files during assessment.
3. **Evidence-based verdicts.** Every conclusion must cite exact file paths, symbols, configuration values, command output, test names, or official policy sources. Do not infer compliance from the existence of a file or a successful static analysis command alone.
4. **Current official requirements.** When a requirement depends on current Google Play / Android policy, consult official sources (primarily `support.google.com/googleplay/android-developer`, `developer.android.com`, `developer.android.com/google/play`, and official Firebase documentation where relevant). Record the page title, URL, date checked, effective date/deadline, and applicability. Distinguish current requirements from announced future requirements. Never invent a deadline or treat a recommendation as mandatory.
5. **Applicability first.** Mark a requirement `N/A` only with a reason supported by the app's actual functionality and applicable policy. If applicability is unknown, mark `NEEDS-INFO`; ask one focused question rather than guessing.
6. **No bundled fixes.** If problems are found, prepare a fix plan for the current requirement only. Do not fix issues belonging to later requirements as part of the same change.
7. **Explicit approval gate.** Do not modify code, configuration, dependencies, manifests, signing settings, backend, tests, or generated files until the user explicitly approves the proposed plan. A general request to create/use this skill is not approval for future project edits.
8. **No dependency changes without approval.** Never run package installation, package update, dependency upgrade, or lockfile-changing commands unless the user explicitly approves them.
9. **Preserve architecture.** Do not change state management, networking, repository/service architecture, app entry points, or backend architecture unless the current requirement cannot be satisfied otherwise and the user approves the exact change. For this user's Flutter project, preserve Riverpod and Dio; do not reintroduce GetX or Sentry.
10. **Minimal scoped changes.** After approval, change only the files necessary for the current requirement. Avoid opportunistic refactors and unrelated formatting.
11. **Verify after each fix.** Run targeted tests and checks appropriate to the requirement, then relevant broader checks where justified. `flutter analyze` alone is never sufficient proof of release readiness.
12. **Stop on uncertainty or failure.** If tests fail, evidence is incomplete, a command would be destructive, credentials are missing, or a policy interpretation is uncertain, stop and report. Do not silently proceed to the next requirement.
13. **Protect secrets and personal data.** Never print, copy into reports, or commit API keys, tokens, passwords, private signing keys, service-account JSON, customer data, or personal information. Redact logs and examples.
14. **Windows-aware commands.** The user's development environment is Windows. Prefer PowerShell-compatible commands and Windows paths. Do not assume bash, WSL, or macOS unless the user says so. Explain any command that must run in another environment.
15. **No false certification.** This skill can assess source and test evidence but cannot guarantee Google approval. Clearly separate source-code findings from checks that require a physical device, Play Console, production credentials, or Google review.

## Required workflow

### Phase A — Establish project context (once per project/session)
- Identify repository root(s), Flutter app root, Android module, package ID, Flutter/Dart versions, Gradle/AGP/Kotlin versions, SDK levels, and current branch/working-tree state.
- Identify whether a backend repository is available, but inspect it only when relevant to the current requirement.
- Read project instructions (`AGENTS.md`, `CLAUDE.md`, README, contribution notes) before acting.
- Record existing user changes. Never overwrite or revert them.
- Do not run destructive commands or change the working tree.
- If project roots are ambiguous, ask one concise question.

### Phase B — Assess exactly one requirement
For the next unchecked item:
1. Explain what Google/Android requires and why it applies (or does not apply) to this app.
2. Consult current official documentation when the requirement is policy- or version-dependent.
3. Inspect only the relevant parts of the project, expanding scope only when evidence requires it.
4. Run read-only commands/tests where useful. Do not install or update dependencies.
5. Return a concise audit report using the format below.
6. If `PASS`, ask/confirm whether to mark it accepted and proceed to the next requirement. Do not silently jump ahead.
7. If `FAIL` or `PARTIAL`, propose a scoped repair plan and wait for explicit approval.
8. If `NEEDS-INFO`, ask only the most important missing question and stop.

### Phase C — Repair after approval
- Restate the exact approved scope.
- Make only the approved changes for this requirement.
- Do not alter unrelated files.
- Show a summary of changed files and rationale.
- Run targeted verification; include command and result.
- Inspect the diff for unintended changes and secret exposure.
- Report remaining limitations.
- Mark the requirement `PASS` only if the evidence supports it. Otherwise leave it `PARTIAL` or `FAIL`.
- Only then ask permission to move to the next requirement.

## Status definitions

- `PASS`: Requirement is applicable and evidence demonstrates it is satisfied.
- `FAIL`: A concrete violation or missing implementation is demonstrated.
- `PARTIAL`: Some parts are satisfied, but one or more required parts are missing or unverified.
- `N/A`: Requirement does not apply, with a documented reason.
- `NEEDS-INFO`: Cannot determine applicability or compliance without user input or unavailable evidence.
- `BLOCKED`: Verification cannot proceed because of environment, access, credentials, or tooling limitations.

Do not use `PASS` for an item merely because no problem was noticed.

## Audit response format

For each requirement, use:

### Requirement N — [name]
- **Applicability:** Applicable / Not applicable / Unknown
- **Verdict:** PASS / FAIL / PARTIAL / N/A / NEEDS-INFO / BLOCKED
- **Policy basis:** Official source title and URL; checked date; effective date if relevant.
- **Evidence inspected:** Exact paths, symbols, config keys, commands and outputs.
- **Findings:** What is correct and what is missing.
- **Risk:** User impact and release impact.
- **Fix plan:** Only for this requirement; list files, exact intended changes, and tests.
- **Approval:** Explicitly request approval before editing.

For a passing item, omit the fix plan and ask whether to proceed to the next item.

## Progress tracking

Maintain `GOOGLE_PLAY_AUDIT_PROGRESS.md` at the project root only after the user approves creating/updating this tracking file. Until then, keep progress in the conversation. Use `templates/progress-template.md` as the format.

Progress rules:
- Track the current requirement, verdict, evidence, fixes, verification, and next item.
- Do not mark a requirement complete without evidence.
- Preserve historical notes; append dated entries rather than erasing prior decisions.
- Never store secrets, tokens, customer data, or personal data in the progress file.

## Project-specific safeguards

For the user's Rwnaqk Flutter project, known constraints include:
- Current state management is Riverpod; do not migrate or replace it.
- Networking uses Dio; do not replace or redesign it.
- GetX is not part of the current architecture; do not reintroduce it.
- Sentry was removed; do not add it back.
- Do not modify `main.dart`, Riverpod providers, Dio interceptors, repository architecture, Firebase configuration, or backend architecture without a requirement-specific explanation and explicit approval.
- Avoid architectural changes unless strictly required.
- Do not expose `.env` values, Firebase secrets, signing credentials, private keys, or user data.
- Verify guest-mode and authentication behavior without introducing mock production identities or fake customer data.

These safeguards are contextual defaults, not permission to assume the current repository state. Verify the actual checked-out code before making claims.

## Command safety

Prefer read-only inspection first, such as:
- PowerShell `Get-Content`, `Select-String`, `Get-ChildItem`
- `flutter --version`
- `flutter analyze` (supporting evidence only)
- `flutter test <target>` (when tests are already available)
- Gradle task listing or non-mutating configuration inspection where safe
- `git status --short` and `git diff --`

Do not run commands that clean, delete, regenerate, overwrite, sign, upload, publish, or mutate dependencies without explicit approval. Building a release artifact may write files; obtain approval before doing so.

## Completion criteria

The audit is complete only when every applicable requirement in `references/requirements.md` has an evidence-backed verdict and all approved fixes have been verified. Report unresolved blockers separately. Never describe the app as “Google Play approved” or guarantee acceptance.
