# AGENTS.md

Guidance for AI agents and human contributors. MediaForge is a Rust workspace
(`crates/`, the primary implementation language) presented through a
Flutter/Dart desktop application (`app/`).

## Mandatory workflow

Every task that creates or modifies a repository artifact (source, tests,
configuration, scripts, documentation, plans, agent tooling) runs
[`skills/develop-by-standards/SKILL.md`](skills/develop-by-standards/SKILL.md),
whether or not a skill matcher selected it. Its gates are fail-closed: a
failing check or an undisclosed deviation means the task is not complete.

## Standards

Read a standard in full before touching the files it governs. Existing code
that violates a standard is debt, not precedent.

- [`docs/standards/development-workflow.md`](docs/standards/development-workflow.md):
  the preflight, implementation, verification, semantic-audit, and handoff
  gates behind the mandatory workflow. Every task.
- [`docs/standards/architecture.md`](docs/standards/architecture.md): the Clean
  Architecture dependency rule. Any change that adds a type, module, port, or
  dependency edge.
- [`docs/standards/rust-style.md`](docs/standards/rust-style.md): any Rust
  change.
- [`docs/standards/comment-content-rule.md`](docs/standards/comment-content-rule.md):
  what a comment may say. Any Rust change, and whenever you write or delete a
  comment.
- [`docs/standards/dart-flutter-style.md`](docs/standards/dart-flutter-style.md):
  any change under `app/`.
- [`docs/standards/conventional-commits.md`](docs/standards/conventional-commits.md):
  writing a commit message. Messages are in English.

## Skills

Task-specific operating guides live under `skills/`, indexed in
[`skills/README.md`](skills/README.md). Read a skill only when the task matches
its description.
