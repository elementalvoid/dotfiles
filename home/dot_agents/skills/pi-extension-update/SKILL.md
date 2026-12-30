---
name: pi-extension-update
description: >-
  Safely install new pi extensions/packages and security-review updates to
  already-installed ones (npm and git sources) declared in settings.json. Use
  whenever the user wants to install, add, or try a pi extension/plugin/package —
  for example "I want to install this extension" followed by a spec such as
  git:github.com/user/repo, a pasted `pi install npm:foo` or
  `pi install git:github.com/user/repo` command, or a bare repo URL or npm name
  offered as an extension — and whenever they want to update, upgrade, bump,
  audit, or check for new versions, or ask whether their extensions are out of
  date or whether a package is safe to install or update. Deeply inspects the
  code that will actually run (whole package for a first install, diff for an
  update), follows npm packages to their git source, rates safety, pins an exact
  version or commit SHA, and only edits settings or installs after explicit
  approval.
metadata:
  version: "3.3.0"
  tags: pi,extensions,packages,install,updates,security,supply-chain,npm,git
---

# Pi Extension Install & Update

Two modes, one review gate:

- **INSTALL**: the user wants a *new* package. Review the whole package, then pin and install.
- **UPDATE**: the user wants installed packages moved forward. Review the diff, then repin.

A spec, URL, or pasted `pi install …` means INSTALL. "Update / upgrade / bump / out of date / audit" means UPDATE. A pasted spec that `inventory` shows is already installed means UPDATE. Ask if the request is still ambiguous.

Extensions run with full system permissions. Treat every install and every update as a security review of new third-party code.

## The tool

Every mechanical step is a subcommand of one zero-dependency script. Node 22.18+ runs it directly:

```bash
S=<skill-dir>/scripts/pi-ext.ts
node $S inventory                                  # declared packages vs disk, plus problems[]
node $S check [--only NAME] [--min-age-hours 168]  # update candidates + review plan for installed packages
node $S check --spec npm:foo | --spec git:host/o/r # candidates for a package that is not installed
node $S fetch NAME|SPEC --to V|SHA [--from V|SHA]  # workspace: summary.json, chunk-<i>.patch, bundles.json
node $S apply SPEC... [--local]                    # backup, wedge preflight, pi install, verify
node $S rollback <settings.json.bak-…>             # apply the backup's pins; pi remove packages added since
```

All output is JSON. Add `--project-dir D` when the project is not the cwd. `NAME` is an npm name or a git `owner/repo`.

## Hard rules

1. **`apply` and `rollback` are the only writes.** Run `apply` only after the user approves a specific list of specs. Run `rollback` only when the user asks. `inventory`, `check`, and `fetch` are read-only.
2. **Pin exactly.** npm takes an exact version. git takes a full 40-char SHA, because tags and branches are mutable. `apply` refuses anything else.
3. **The code under review stays inert.** `fetch` downloads with HTTP, `tar`, and `git` only. Review with file reads. Install only through `apply`, after approval. `pi -e <spec>` and a bare `pi install` both run the code, so they come after the review too.
4. **Present every option, and recommend the aged one.** `check` gives up to two targets in the same major. `recommended` is the newest release at least 7 days old (`--min-age-hours`, default 168). `newest` is anything younger. A major bump is a separate `major` choice. A git candidate must be ahead of the installed SHA. The user picks. You recommend `recommended`, because age is a signal that review cannot replace: a week gives scanners, users, and yanks time to catch a bad release.

## Layered review

`check` returns `reviews[]`, a ready list of `fetch` commands. Run exactly those:

- **recommended**: installed → `recommended`.
- **fresh delta**: `recommended` → `newest` (`--from`). This is one diff for all young releases, so 13 fresh releases still get one review.

Every review is a full read of all changed code that pi can load. Our agents are the final security review, so no option goes into the table on a sample. `fetch` makes a full read possible:

- `reviewChunks` splits the code into chunks of up to 20,000 changed lines. Most packages fit in one chunk.
- `bundles.json` turns each minified bundle into its added URLs, env vars, and modules, plus sink counts before and after. A reviewer can read that in full.

[references/reviewer-prompt.md](references/reviewer-prompt.md) gives the chunk reviewer brief, and the integrator brief for packages with more than one chunk.

## Workflow A: INSTALL

1. **Parse.** Normalize the request to a spec: `npm:<name>` or `git:<host>/<owner>/<repo>`. State the type, name, requested ref, scope (user by default, `--local` for project), and filters. Project scope ships the code to every teammate who trusts the repo, so call that out. A local path has no pin and no registry. Review its tree on disk.
2. **Inventory.** Run `inventory`. If the package is already declared, switch to Workflow B.
3. **Resolve.** Run `check --spec <spec>`. It gives `recommended`, `newest`, and `reviews[]`. If the user named a version or ref, use only that, and resolve a git ref to its SHA with `git ls-remote`. Done when every target is an exact version or a 40-char SHA.
4. **Review.** Run each `reviews[]` command, then dispatch the reviewers as [references/reviewer-prompt.md](references/reviewer-prompt.md) says. The first review is a "first install", so its diff is the whole package. Also judge the source: repo age, history, authorship, archived status, and whether npm `repository` really points at that repo. Done when you have a risk rating from the rubric in [references/security-review.md](references/security-review.md).
5. **Propose.** Show the block below as reply text, with the capabilities the user grants. Then ask for approval with one `ask_user` call. If `check` gave two options, use the multi-select shape from Workflow B step 4. Silence is not approval.

   ```text
   Spec requested   git:github.com/DietrichGebert/ponytail (no ref)
   Resolved pin     git:github.com/DietrichGebert/ponytail@<40-char-sha> (v0.3.1)
   Scope            user
   Registers        1 extension (tool_call hook), 2 skills
   Risk             medium
   Findings         root postinstall runs `node build.js` (git root scripts always run)
   Recommend        install / hold
   ```

6. **Apply.** Run `apply <pinned-spec> [--local]` yourself. The approval covers it. Filters for a new install go in by hand after `apply`: edit only that entry in `packages[]` with a JSON-aware edit, then rerun `inventory`. Done when `allVerified` is `true`. Report the `rollbackAll` command.

## Workflow B: UPDATE

1. **Inventory.** Run `inventory`. Every entry with a non-empty `problems[]` is a finding: unpinned, a git pin that is not a SHA, a wedged clone, or disk that differs from the pin. Offer to pin it to what is installed. Skip `type: "local"` entries.
2. **Check.** Run `check`. For each result:
   - `up-to-date`: report it and stop for that package.
   - `update-available`: the targets are `recommended` and `newest` (either can be null), plus `freshDelta`, the young releases.
   - `major-only`: only a major bump exists, in `major`. Offer it as a conscious choice. Run its review with `fetch NAME --to <version>`.
   - `skipped[]` (git): the candidate is a downgrade or diverged. Report the reason and do not propose it.
3. **Review.** Run every `reviews[]` command across all packages, then dispatch the reviewers as [references/reviewer-prompt.md](references/reviewer-prompt.md) says. Done when every chunk reviewer reports `read lines 1-N of N`, with N equal to that chunk's `patchLines`. Check the number yourself. If a reviewer stopped early, send one more reviewer from the first unread line. If that one also stops early, mark the row "review incomplete".
4. **Propose.** This takes two parts in this order. The question is short because the table above it holds the details.
   - **Table (reply text, required).** Write the table in your visible reply, not only in thinking, before you call `ask_user`. Done when the user can read every row number, target, age, risk, and reason above the question. Use a Markdown pipe table, not a fenced code block, so it renders as a table. The table has one row per option. A newest row carries the risk of its fresh delta and the age of its youngest release. Show git targets as short SHAs, with the tag in parentheses. Under the table, list each behavior change the user must know about (telemetry, new hooks, cost changes), one line per package.

     | # | Package | Option | Installed → Target | Age | Risk | Why |
     |---|---|---|---|---|---|---|
     | 1 | pi-lens | recommended | 4.4.6 → 4.4.9 | 8d | low | provenance, no new deps |
     | 2 | pi-lens | newest | 4.4.6 → 4.4.12 | 3d | medium | +3 fresh releases; minimatch 11 |
     | 3 | plannotator | newest | 0.28.62 → 0.28.64 | 1h | medium | +2 fresh releases; new gh star prompt |
     | 4 | ponytail | recommended | 7801d06 → 96608e0 | 15d | low | README + 2 SVGs only |

   - **Question (one `ask_user` call).** Use `multi: true` and `allowOther: false`. The title is "Which updates do you approve?". Make one option per table row, in table order. The UI numbers the options, so the label is `package → target (option)` with no number and no detail. Set `recommended` to the list of keys of every recommended row, so each one gets the badge and `r` selects them all. `recommendation` explains the pick in one sentence. Unselected packages are held. The context is one line: "Every row had a full security review. Tab adds a note."
   - **Answer**: if the user picks two rows of one package, ask once which one.
   - **Notes**: a note that makes a pick conditional ("only if X") is a gate. Check X against the review reports, report the result in one line, and drop the pick if X fails.

5. **Apply.** Run `apply` once with every approved spec. It backs up the settings file, removes a wedged clone dir, runs `pi install <spec>` for each spec (npm and git alike, replacing the pin in place and keeping filters), and then checks the pin and disk. Run it yourself. The approval covers it. Done when `allVerified` is `true`. If an entry fails, show its `piInstallOutput` and fix that one before you report.
6. **Report.** Tell the user to `/reload` or restart pi. List what changed and what you held and why. Give the single `rollbackAll` command from the `apply` output as the rollback. Repeat any `problems[]` the user declined to fix, so they come back on the next run.

## Wedged git clone dir

`apply` handles this, so this section only explains the error. When a clone dir exists, `pi install` and `pi update` only fetch and reset it. An interrupted clone leaves a dir with no resolvable `HEAD`, and every retry then fails with `fatal: ambiguous argument 'HEAD'`. The "fetch" line in the output looks like progress, but it is not. The dir holds no unique state, so `apply` removes it, and pi then does a clean clone. `inventory` reports such a dir as `wedged clone dir` in `problems[]`.
