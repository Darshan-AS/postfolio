# Logic & Purity Conventions

## 1. Immutability & Data Modeling
- **Freezed**: Use for all data classes and state unions.
- **Sealed Classes**: Always use `sealed class` for Freezed models to ensure exhaustive pattern matching.
- **Immutability**: Never mutate state in place; always use `copyWith`.

## 2. Enums and JSON Serialization
- **Case and Format Parity**: Ensure that serialization casing (camelCase, snake_case, PascalCase) matches consistently across all models and the database. By default, enums in the codebase serialize to `camelCase` (e.g. `OneTimeSchemeType`, `DepositStatus`). Ensure new enums align with this standard unless explicit database rules dictate otherwise.
- **Dangers of raw `.name` in DB payloads**: Avoid using the raw Dart `.name` property when serializing enums for database payloads. A refactor or a different serialization configuration (like `@JsonEnum` renaming) will cause silent runtime validation failures or database check constraint violations. Always serialize enums using their designated serialization method (e.g., `.toJson()`) or map them cleanly through model-level serialization.
- **Brain & Muscle Separation**: Business rules, sequential workflows, allocations, and dynamic mathematical logic (The Brain) belong in pure, highly-testable client-side Dart files. The database schema, indexes, and cascades (The Muscle) are responsible for data integrity, atomicity, and performance. Do not leak complex domain calculations or client-side business rules into PostgreSQL database triggers.

## 3. Modern Dart 3 Features
- Use native **Records**, **Pattern Matching**, and **Sealed Classes** for error handling.
- Use **Dart 3.12–3.14** idioms where they tighten safety or cut boilerplate:
  - **Private named parameters** (`required this._field`) instead of redundant `: _field = field` initializers when the public parameter name matches the private field.
  - **Selective primary constructors** on compact, single-constructor non-Freezed value/result/exception/geometry types (keep `@freezed` for domain models & state unions, and traditional constructors for large widgets or multi-constructor classes).
  - **`Future.pause(duration)`** instead of callback-less `Future.delayed(duration)`.
  - **`List.unmodifiableOf(...)` / `Map.unmodifiableOf(...)`** instead of untyped `.unmodifiable(...)`.
  - **`const` constructor `assert(...)` limits**: Dart only evaluates primitive operations in `const` asserts (not `Duration` comparisons or getters); check `Duration` invariants at the top of `build(...)` (before reduced-motion early returns) to keep widgets `const`-constructible.
- **Current Stack Default**: Prefer native Dart 3 `Result` / sealed classes / pattern matching over external functional wrappers like `dartz`.

## 4. Business Logic & Determinism
- **Pure Functions**: Keep logic in pure functions inside Notifiers or separate domain classes.
- **Explicit Clock Inputs**: Pass `DateTime` (`now` / `asOf`) into time-dependent domain methods (`*At(now)`). Never call `DateTime.now()` inside `lib/features/**/domain/` (`test/core/architecture_invariants_test.dart` enforces this).
- **Error Handling**: Controller mutation methods return typed `Future<Result<T, String>>` instead of throwing. Inside `AsyncNotifier.build()`, convert repository `Failure(:final error)` into `throw Exception(error)` (or a domain `*Exception` — never `StateError`/`Error`) so `AsyncValue.error` drives UI error states without tripping `AppProviderObserver` (`test/core/architecture_invariants_test.dart` enforces this).
- **Validation**: Use factory constructors on Freezed models for validation (e.g., `Model.create()`).

## 5. Hooks
- Use `flutter_hooks` to extract complex screen logic (e.g., form validation) from the UI layer.
