---
name: create-pr
description: Create or update the GitHub PR for the current branch. Use when the user asks to open a PR, update one, or write its description.
---

Create or update the GitHub PR for the current branch. A reviewer must get the why, the change, the proof, and the risk in one minute.

The user's request can set: draft, reviewers, base branch, title, Jira key, and "no template".

## 1. Find the state

1. If the branch is the default branch, stop. Tell the user to switch to a feature branch.
2. Run `gh stack view --json`. Exit 0 means the branch is in a **stack**. Any other result means no stack. In a stack, read the `gh-stack` skill and obey its non-interactive rules.
3. Run `gh pr view --json number,url,baseRefName,title,body,isDraft`.
   - A PR exists: **update mode**. The base is `baseRefName`.
   - No PR: **create mode**. In a stack, the base is the branch below the current branch in `branches[]`, or `trunk` for the bottom branch. Tell the user if this overrides a requested base. With no stack, the base is the requested base, or the default branch.
4. If the base is not the default branch, the PR is **stacked**. Get the parent PR number from `branches[].pr.number`, or from `gh pr list --head <base>`.
5. Get the Jira key from the request, then the branch name, then the current body. If there is none, ask the user once. Reuse the answer for every PR in a stack.

Done when: mode, base, parent PR (if stacked), and Jira key (or "none") are known.

## 2. Write the body

Read `git diff <base>...HEAD` and `git log <base>..HEAD`. In update mode, also read the current body, because it can hold evidence and decisions that the diff does not show.

Read `~/.agents/skills/pr/SKILL.md`. It owns the Summary, Evidence, and Merge Danger sections. Write the body to `/tmp/pr-<branch>.md`, with `/` in the branch name as `-`.

### Shape

With no template:

```markdown
[KEY]($JIRA_URL/browse/KEY)
Stacked on #N. Merge that first.

<why this change exists: one or two sentences>

## Summary
## Change Breakdown
## Evidence
## Merge Danger
```

Omit the lines that do not apply. `Change Breakdown` is only for a big PR.

With a template, the template is the skeleton. Find it unless the user said "no template":

```bash
find . -maxdepth 3 \( -name "PULL_REQUEST_TEMPLATE.md" -o -path "./.github/PULL_REQUEST_TEMPLATE/*.md" \) -not -path "./.git/*"
```

If there is more than one template, ask the user which to use. Sort each template section:

- **Slot**: content that a person or a tool depends on, such as a Jira link, a deployment note, or a checklist. Keep the heading and fill it. Keep checklist text exactly, and check the items that the diff or the evidence proves. Write `None.` in a slot with nothing to report.
- **Prompt**: an instruction to the author, such as "Why are we making this change?". Delete the instruction. Put the why in the first such section, and put the `pr` sections directly after it. With no such section, put both at the top.
- **Neither**: keep the section as it is, and name it in the preview.

Use the template's heading style and its Jira URL pattern. If stacked, the `Stacked on #N.` line starts the why. With no Jira key, keep the slot with `<!-- TODO: add Jira link -->`.

### Rules

- **Evidence has a source.** Each claim points to a test, a fixture diff, a run table, or command output. A before/after table is the default form. With no evidence, write `<!-- TODO: evidence -->`.
- **Visible or collapsed.** Keep the main Summary visual, the main Evidence table, the breakdown, and Merge Danger visible. Put method, inputs, history, rejected options, and secondary tables in `<details>` blocks.
- **One paragraph per line.** GitHub wraps prose. Only code fences, lists, and tables keep their line breaks.
- **Big PR.** `git diff <base>...HEAD --shortstat` shows more than 400 changed lines or more than 15 files. Obey `references/diff-breakdown.md` and put the table under `Change Breakdown`.
- **Update mode.** Keep what the author wrote by hand: a filled Jira link, a deployment note, checked boxes.

Done when: each change in the diff appears in Summary, and each Evidence claim has a source or a TODO.

## 3. Title

- Create mode: `<type>: <what this PR does>`, 72 characters or fewer. Take the type from the commits (feat > fix > refactor > chore). A title from the user wins.
- Update mode: keep the title. If the scope changed, propose a new title in the preview.

## 4. Preview

Show the file path, the title, one line for each section, and each TODO. Ask the user to confirm: publish, edit, or cancel. After an edit, show the preview again.

In a stack, also name the other branches that have no PR, because step 5 opens a draft PR for each of them.

## 5. Publish

If a command fails, report the exit code and stderr, and stop. A force push needs the user's explicit request.

With no stack:

- Create mode: if the branch has no upstream, run `git push -u origin <branch>`. Then run `gh pr create --title … --body-file <file> [--draft] [--base …] [--reviewer …]`.
- Update mode: run `gh pr edit <number> --body-file <file> [--title …]`.

In a stack, `gh stack` does every push and every PR creation:

- Create mode:
  1. Run `gh stack submit --auto`. It pushes every branch and opens a draft PR for each branch without one.
  2. Run `gh pr view --json number` to get the new PR number.
  3. Run `gh pr edit <number> --title … --body-file <file> [--add-reviewer …]`.
  4. Unless the user asked for a draft, run `gh pr ready <number>`. `submit --open` is wrong here, because it marks every PR in the stack ready.
- Update mode: if the branch is ahead of its upstream, run `gh stack push`. Then run `gh pr edit <number> --body-file <file> [--title …]`.

Report the PR URL and each TODO left in the body.
