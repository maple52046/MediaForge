---
name: git-commit
description: >-
  Analyse the repository's changes, write a Conventional Commits message, and run
  git commit (optionally git add and git push). Use when the user runs
  /git-commit or asks to commit staged changes with a generated message.
---

# git-commit

Commit what the user has staged, with a Conventional Commits message, and stop
there. Each flag below widens that default in one direction.

## Invocation

```
/git-commit [--auto-add] [--all] [--push] [--date <when>]
```

| Option | Effect |
| --- | --- |
| `--auto-add` | Select the files relevant to this change and `git add` them yourself. |
| `--all` | `git add -A` at the repository root: every modified, deleted, and untracked file. Wins over `--auto-add` when both are given. |
| `--push` | `git push` after a successful commit. |
| `--date <when>` | Set author date and committer date to the same git-parseable value, e.g. `'12 hours ago'` or `'2026-06-10 13:00 +0800'`. |

## Steps

1. **Gather state** in one parallel batch: `git status`, `git diff --staged`,
   `git log --oneline -15`. Done when you know what is staged and which types,
   scopes, and phrasing the repository already uses.
2. **Fix the commit scope** by mode.
   - Default: the staged files, exactly. With nothing staged, stop and report;
     the user chooses between staging files, `--auto-add`, and `--all`.
   - `--auto-add`: inspect `git diff` and untracked files, stage those that
     belong to this change, and respect `.gitignore`.
   - `--all`: `git add -A`.
   Done when the index holds exactly the intended files.
3. **Screen the index** for secrets and non-versionable files (`.env`,
   `credentials.json`, private keys, tokens, build artifacts, logs). Finding
   one is a stop: unstage it and warn the user. Done when the index is clean.
4. **Write the message** per
   [`docs/standards/conventional-commits.md`](../../docs/standards/conventional-commits.md),
   in English and the imperative mood, matching the scope names seen in step 1.
   State only what the diff shows; a test run or review that did not happen
   stays out of the message.
5. **Commit** with the message passed through a heredoc, and with hooks running
   as configured:

   ```bash
   git commit -m "$(cat <<'EOF'
   <type>(<scope>): <description>

   <optional body>

   <optional footers>
   EOF
   )"
   ```

   With `--date`, `git commit --date` moves only the author date; set the
   committer date to the same value through the environment:

   ```bash
   GIT_COMMITTER_DATE='<when>' git commit --date='<when>' -m "..."
   ```

   This affects the new commit only; existing history is untouched.

   A failing pre-commit hook means fix the cause and create a fresh commit. A
   passing hook that rewrote files means `git add` those files and `--amend`
   them into this commit.
6. **Push** only with `--push`: `git push` when the branch tracks a remote,
   `git push -u origin HEAD` otherwise. A force push to `main` or `master`
   needs the user's explicit go-ahead first.
7. **Report**: `git status` to confirm, plus `git log -1 --pretty=fuller` when
   `--date` was given so AuthorDate and CommitDate are shown equal. State the
   commit summary, the files included (naming the ones you staged yourself
   under `--auto-add` or `--all`), the date applied, and whether and where it
   was pushed.

An empty index after step 2 never becomes an empty commit.
