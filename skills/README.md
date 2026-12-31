# Repository Agent Skills

This document is the entry point that directs AI agents to the skills available
in this repository. All paths are relative to the repository root.

A skill is a task-specific operating guide. Read a skill only when the current
task matches its purpose.

## Skill Layout

All skills for this repository live under `skills/`. Each skill is a folder
containing a `SKILL.md` (plus optional `scripts/` or `references/` resources),
and must be listed in the Skill Index below.

## Skill Index

| Skill | Path | When to Use |
| --- | --- | --- |
| Develop by Standards | `skills/develop-by-standards/SKILL.md` | Mandatory for every task that changes source code, tests, configuration, scripts, documentation, plans, or agent tooling. Triggered by `/develop-by-standards` and required by `AGENTS.md` even without explicit invocation. |
| Git Commit | `skills/git-commit/SKILL.md` | When the task needs to analyse the repository's changes, draft a Conventional Commits message, and optionally run `git commit` / `git push`. Triggered by `/git-commit`. |
| Writing for Agents | `skills/writing-for-agents/SKILL.md` | When creating or editing a skill, `AGENTS.md`, a standard, a prompt, or any other document an agent reads, and it needs to be tightened: pointers, information hierarchy, completion criteria, leading words, pruning. Not for human-facing prose. |
| Grilling | `skills/grilling/SKILL.md` | When the user wants a plan, decision, or design stress-tested through rounds of questions with recommended answers until every branch is settled. Fires on phrases such as "grill me". |
| Grill Me | `skills/grill-me/SKILL.md` | User-invoked entry point that runs the `grilling` interview on a plan or design. Triggered by `/grill-me` (Claude Code, Cursor) or `$grill-me` (Codex) only. |

## Adding a New Skill

For every new skill:

1. Create a folder named after the skill containing a `SKILL.md` (for example
   `skills/inspect-logs/SKILL.md`). Put any helper scripts or resources inside
   that folder.
2. Use a clear, action-oriented title and open with a short "When to Use This
   Skill" section so agents can quickly decide whether the skill applies.
3. Keep all paths inside the skill relative to the repository root.
4. Add a row to the Skill Index above with the skill title, its path, and a
   one-sentence "When to Use" description.
5. Add a thin wrapper for every supported platform (see below): Claude Code,
   Codex, and Cursor. A skill without all three wrappers is incomplete.

## Agent and IDE Integration (Wrapper Convention)

Skills are platform-neutral and every skill is available on every supported
platform. The canonical instructions (and any helper scripts) for each skill
live once in `skills/<name>/SKILL.md`; that file is the single source of truth.
Individual `SKILL.md` files MUST NOT restate this convention — it is defined
here only.

Each platform adds a thin wrapper that *references* the canonical file instead
of duplicating it. A wrapper carries only discovery frontmatter (`name`,
`description`, and any platform-specific invocation flags) plus a pointer back
to `skills/<name>/SKILL.md`. Skills meant to run only when the user asks for
them by name set `disable-model-invocation: true` in the Claude Code and Cursor
wrappers and `policy.allow_implicit_invocation: false` in the Codex metadata.

- **Claude Code**: `.claude/skills/<name>/SKILL.md`. Invoke with `/<name>` or
  let Claude Code match the description. Claude Code reads the root `AGENTS.md`
  directly as project instructions.
- **Codex**: `.agents/skills/<name>/SKILL.md`, with a copy of the canonical
  `agents/openai.yaml` beside it when the skill ships one. Invoke with `$<name>`
  or let Codex match the description. Codex reads the root `AGENTS.md` directly.
  Do not place skills under `.codex/skills/`: project `.codex/` is for trusted
  configuration, hooks, and command execution policy rules.
- **Cursor**: `.cursor/skills/<name>/SKILL.md` so `/<name>` works as a slash
  command. Always use this folder form — never a flat `.cursor/skills/<name>.md`,
  and never drop the `skills/` path segment. Cursor reaches `AGENTS.md` through
  `.cursor/rules/agents-md.mdc`.
- **Other agents**: register the skill wherever the tool scans and reference
  `skills/<name>/SKILL.md` rather than copying it.
