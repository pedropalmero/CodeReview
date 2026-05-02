# CodeReviewTests

## Framework

Swift Testing (`import Testing`, `@Test`, `@Suite`, `#expect`, `#require`). Do not introduce XCTest.

## Layout

- One test file per source file or logical area (e.g. `DiffParserTests.swift` mirrors `Git/DiffParser.swift`).
- Shared helpers live under `Helpers/` (`TempDirectory.swift`, `Fixtures.swift`).
- Static fixture data lives under `Fixtures/` (`.diff` files for `DiffParser` tests).

## Loading fixtures

```swift
Fixtures.diff("simple_modify")  // loads CodeReviewTests/Fixtures/simple_modify.diff
```

Backed by `#filePath` — no bundle config needed. The `#filePath` default arg evaluates at the call site, so this works correctly when called from any file directly inside `CodeReviewTests/`.

## Isolation rules

- **Filesystem**: every test that touches disk uses `TempDirectory()`, which creates a unique tmp dir and cleans up on deinit. Never write under `~/.code-review-data` or the real working directory.
- **UserDefaults**: every `SettingsManager` test passes a fresh `UserDefaults(suiteName: "code-review-tests-<UUID>")`. Call `removePersistentDomain(forName:)` in a `defer` block to clean up.

## Concurrency

`ReviewStore` and `SettingsManager` are `@MainActor`. Mark the entire `@Suite` struct `@MainActor` to avoid wrapping every call in `await MainActor.run { }`.

## Running tests

Full suite:
```sh
scripts/checks.sh
```

Single suite while iterating:
```sh
xcodebuild -project CodeReview.xcodeproj -scheme CodeReview \
  -destination "platform=macOS" \
  -only-testing:CodeReviewTests/DiffParserTests test
```

## Policy

Any PR that adds new code or modifies existing behavior must include matching test coverage. See the Testing Guidelines section in `AGENTS.md` for the full policy.
