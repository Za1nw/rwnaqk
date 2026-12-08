# OTP route arguments and Riverpod initialization

Date: 2026-12-08

## Issue

When registration navigated to the OTP screen, `OtpVerifyScreen.didChangeDependencies` immediately called `ForgotPasswordFlowNotifier.setFlow`. Riverpod state was therefore changed while Flutter was still building the route. The same lifecycle issue also existed for `setChallenge`; `setTarget` used a microtask, which was not a reliable post-frame boundary.

## Change

The screen now reads and parses route arguments without writing provider state, schedules one post-frame callback, and applies the flow, target, and challenge together after the widget tree has finished building. A per-screen guard prevents duplicate application when dependencies change again.

## Verification

- `dart format lib/modules/auth/views/otp_verify_view.dart`
- `dart analyze lib/modules/auth/views/otp_verify_view.dart` — no issues found.
- Widget tests were not run.
