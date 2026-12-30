---
name: commit
description: Create git commits with Conventional Commits messages. Use when the user asks to commit, checkpoint or save work, amend the last commit, or commit and push.
allowed-tools: Bash(git add:*), Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git branch:*), Bash(git commit:*), Bash(git push:*), Bash(git rev-parse:*)
---

Commit the current changes as one or more atomic commits. Each commit has one purpose and a Conventional Commits message.

The request can set these options, as a flag or in words:

- `--push`, `-p`: push after the commit.
- `--amend`, `-a`: amend the last commit.
- `--no-stage`: commit only what is staged.
- `--all`, `-A`: stage all changes and ask nothing.
- `--wip`: make a `chore: wip` checkpoint with no analysis.

## 1. Read the state

Run `git status`, `git branch --show-current`, and `git log --oneline -10`.

- If the branch is `main` or `master`, stop. Tell the user to switch to a feature branch.
- If there are no changes and this is not an amend, stop. An empty commit has no use.
- With `--wip`: run `git add -A`, then `git commit -m 'chore: wip'`, then go to step 5.

## 2. Choose the changes

- `--no-stage`: use what is staged.
- `--all`, or nothing is staged: use all changes.
- Something is staged and there is no option: ask the user to choose the staged files or all changes.

Read the changes: `git diff --cached` for the staged files, or `git diff HEAD` and each untracked file for all changes.

If a file can hold secrets (`.env`, credentials, keys), ask the user before you stage it.

If the changes have more than one purpose, propose a split and ask the user to confirm. Examples are a fix together with a feature, or changes to unrelated areas. Split by file, because hunk staging is interactive. A file with two purposes goes to the commit of its main purpose. With `--no-stage`, do not split. Tell the user that the commit has more than one purpose.

Done when: each changed file belongs to exactly one commit, or the user chose to leave it out.

## 3. Write each message

```text
<type>[(scope)][!]: <subject>

<body>

Refs: PROJ-123
```

- **Type**: `feat`, `fix`, `refactor`, `perf`, `docs`, `test`, `build`, `ci`, or `chore`. For a breaking change, add `!` and a `BREAKING CHANGE: <what breaks>` footer.
- **Subject**: imperative mood, lowercase, no period. It says what the change does, not which files it touches. The full first line is 72 characters or fewer.
- **Scope and style**: do what the recent log does.
- **Body**: the why, and what the diff cannot show. Omit the body when the subject says it all.
- **Refs**: the Jira key from the branch name, in uppercase (`PROJ-123/x`, `proj-58/feat/x`). If the branch has no key, ask the user once and use the answer for each commit. An empty answer means no footer.

With `--amend`, write the message from the last message (`git log -1 --format=%B`) and the staged diff. Show the message and ask the user to confirm. If `git status` shows that the last commit is already on the upstream, first tell the user that the push will need a force push.

## 4. Commit

For each commit:

1. Stage its files: `git add <paths>`, or `git add -A` for one commit of all changes. Skip this with `--no-stage`.
2. Commit. Add `--amend` for an amend.
   - Subject only: `git commit -m '<subject>'`. Single quotes stop the shell from expanding backticks and `$`.
   - With a body or footer: write the message to `/tmp/commit-msg.txt` with the file write tool, then run `git commit -F /tmp/commit-msg.txt`.

If a commit fails, report the error and stop.

## 5. Push

Push only when the user asked for it.

- If `git rev-parse --abbrev-ref @{u}` shows an upstream, run `git push`.
- If there is no upstream, run `git push -u origin HEAD`.
- If the push fails, report the error and stop. A force push needs the user's explicit request.

Report the hash and subject of each commit, and each changed file that is still not committed.
