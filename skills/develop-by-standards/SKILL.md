---
name: develop-by-standards
description: >-
  Apply MediaForge's mandatory development gates before, during, and after any
  change to a repository artifact (source, tests, configuration, scripts,
  documentation, plans, agent tooling). Use for every artifact-changing task.
---

# Develop by Standards

The gates are defined once in `docs/standards/development-workflow.md`; this
skill is the ordered walk through them. A step is done only when its criterion
holds.

1. **Preflight.** Read `AGENTS.md`, `docs/standards/development-workflow.md`,
   and every standard that applies to the files in scope (Rust always adds
   `docs/standards/architecture.md` and
   `docs/standards/comment-content-rule.md`). Done when every standard you will
   be judged against has been read in full this task.
2. **Inspect.** Read the implementation, tests, manifests, and `git status` in
   scope. Done when you can state the behaviour you are changing and the
   unrelated changes you will leave untouched.
3. **Plan.** Create or update `docs/plans/manuscripts/YYYYMMDD-<short-topic>.md`
   (a local, git-ignored working file) with goal, scope, constraints, and
   verification plan. Done before the first edit.
4. **Implement** the smallest coherent change under gate 2 of the standard.
   Done when tests, API documentation, semantic comments, and the manuscript
   all describe the same design.
5. **Verify** with the gate 3 commands for the kind of change. Done when every
   in-scope check passes as written; a failing check is fixed, never weakened
   or bypassed.
6. **Audit.** Walk the final diff file by file against every applicable gate 4
   question. Done when each answer is yes or is recorded as a deviation.
7. **Hand off** with the gate 5 evidence: what changed, each command and its
   result, confirmation that the audit ran, and every skipped check, deviation,
   residual risk, or external prerequisite.

A missing tool, user decision, or authority is a blocker: stop and report it
rather than continue past it.
