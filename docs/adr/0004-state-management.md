# 0004 · State management with ChangeNotifier and an InheritedNotifier

- Status: accepted
- Date: 2026-12-03

## Context

The app has a handful of long-lived controllers (count session, benchmark, scans, settings) and a strong need for testability: camera, model, thermal sensors and the clock must be replaceable. Riverpod and Bloc were considered.

## Decision

Use Flutter's own `ChangeNotifier` + `ListenableBuilder`, an `InheritedNotifier` (`AppScope`) for app state, and constructor injection through `AppDependencies`. No state-management package, no code generation.

## Consequences

- Zero extra dependencies; any Flutter developer can read it.
- Every platform touchpoint is injectable, which makes widget, golden and integration tests deterministic (fixed clock, fake ticker, simulated engine).
- If the app grows (sync, accounts), migrating controllers to Riverpod is mechanical because they are already plain classes.
