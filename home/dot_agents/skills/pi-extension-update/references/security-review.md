# Deep Security Review & Risk Rubric

This is the inspection contract for every candidate **install or update**. The reviewer reads
every changed line of code that pi can load, and is the final security review: it exists to catch
what upstream missed. The checklist below names the classes of change that turn a routine
version bump into a supply-chain compromise. Extensions run with full system
permissions, so treat each update as installing new code from a third party.

## How installs run here (context for weighting findings)

pi does **not** pass `--ignore-scripts`. It relies on the default of the configured package
manager, which `pi-ext.ts inventory` reports as `packageManager`. bun and pnpm (v10+) block
**dependency** lifecycle scripts by default and list them as "ignored build scripts". npm runs
every script. Two facts hold for every manager:

- A **git extension's own root scripts run**, because pi installs inside the clone dir and the
  extension is the root project.
- The manager can change, so state which manager each install-script finding assumes.

## Golden rules

- **Never execute the code you are evaluating.** `pi-ext.ts fetch` is the
  fetch step. Do not run the extension, its build, or its lifecycle scripts
  during review.
- **Inspect the artifact that will actually run.** For npm that is the
  published tarball, not just the git tag. For git it is the exact commit.
- **Diff the metadata before the logic.** `package.json`, dependencies, scripts,
  bin, and ownership carry more risk signal per line than app code.

## First install: no baseline, so review everything

For a package that is not installed yet there is no trusted prior version to
diff against. Apply the same checklist to the **whole** artifact rather than a
diff, and additionally assess the source's trustworthiness (repo age, history,
authorship, archived status, whether npm `repositoryUrl` really points at the
repo, whether the `pi` manifest's registered hooks match what the README
claims). Since "lines changed" is meaningless here, rate on capability: what the
extension can reach (shell, network, credentials, home dir, pi hooks) is the
risk, and an unreviewable amount of code is itself a medium-or-worse finding.

## What to gather per candidate

`pi-ext.ts fetch` gathers everything mechanically into a temp workspace and writes
`summary.json`. It uses only `curl`-equivalent HTTP, `tar`, and `git`, so it runs no package code:

- npm: integrity check of both tarballs, provenance, maintainers and publisher, deprecation,
  publish age, `package.json` metadata diff, `diff.patch` (tarball vs tarball), and the
  tarball-vs-git comparison at the release commit (gitHead, then tag, then the version-bump
  commit, which is marked APPROXIMATE).
- git: reachability from the default branch, relation to the installed SHA (update, DOWNGRADE,
  or DIVERGED, plus the commits a move would lose), commit list with authors and signature
  status, `package.json` metadata diff, and `diff.patch`.
- First install: the same, against an empty baseline, so the diff is the whole package.
- Both: `reviewChunks`, each with its own `chunk-<i>.patch` of code files only (up to 20,000 patch lines), and
  `bundles.json` (added URLs, env vars, modules, and sink counts for each minified bundle; for
  each wasm, its sha256, imports, and `capabilities`: imports beyond linker plumbing and pure libc).
- Both: a scan of added code lines (docs, tests, and images skipped): `newHosts`, the hosts
  that no removed line mentions, and regex hits with file:line per checklist category.

The reviewer reads `summary.json`, then reads its `chunk-<i>.patch` from the first line to the last. Add by hand only
what the script cannot know: GitHub Security Advisories for the package, and the age and owners
of each new dependency.

## The diff checklist (what to actually look for)

Scan the diff for these categories and note every hit with file + line:

- **Lifecycle scripts**: added/changed `preinstall`, `install`, `postinstall`,
  `prepare` in `package.json`. Risk is manager-dependent: high under npm (runs
  on install); under bun/pnpm a *dependency's* scripts are blocked unless
  trusted, but a **git extension's own** scripts still run. Report the script
  contents and state whether it would execute given the active `packageManager`.
- **New dependencies / transitive fan-out**: new entries in `dependencies`,
  version widening, or a dependency swapped to a fork/git URL. Each new dep is
  new third-party code.
- **`bin` changes**: new executables shimmed onto PATH.
- **Process & shell**: `child_process`, `exec`, `spawn`, `execSync`, backticks
  shelling out, `eval`, `new Function`, `vm`.
- **Network egress**: `fetch`, `http(s).request`, `net`, `dgram`, websockets,
  new hard-coded hosts/IPs/URLs. Note especially exfil-shaped calls (POST of
  env/fs contents).
- **Credential & environment access**: reads of `process.env`, `~/.ssh`,
  `~/.aws`, `~/.pi/agent/auth.json`, `.npmrc`, keychains, browser profiles,
  `.git-credentials`, cloud metadata endpoints (169.254.169.254).
- **Filesystem writes outside the workspace**: writes to home dir, shell rc
  files, cron, LaunchAgents, `.pi` config, or anything global.
- **pi-specific abuse surface**: new tools/commands that auto-run bash, changes
  to `tool_call`/`user_bash`/`before_provider_request` hooks that could
  intercept commands or leak provider payloads/headers.
- **Obfuscation**: minified/packed blobs in source, base64/hex blobs,
  `String.fromCharCode` chains, dynamic requires of computed names. Obfuscation
  in a source diff is itself a finding.
- **Churn size**: record files changed / lines added-removed as a proxy for how
  much trust the bump requires. A "patch" with a huge diff is suspicious.

## Risk rating

Assign one rating per candidate with a one-line rationale tied to findings.

| Rating | Meaning | Typical triggers |
|--------|---------|------------------|
| **low** | Mechanical, reviewable, no sensitive surface | small diff, no new deps/scripts, no network/cred/process access, maintainers unchanged, tarball matches git |
| **medium** | Benign-looking but touches sensitive surface or is hard to fully verify | new deps, notable network/fs code, large diff, major version bump with API changes |
| **high** | Multiple risk signals or a single serious one | added install scripts that will execute under the active manager, new credential/exfil-shaped access, maintainer change + version jump, tarball diverges from git |
| **critical** | Active red flags; do not recommend | obfuscated payloads, unreachable/force-pushed SHA, known advisory with exploit, secret exfiltration |

Recommendation policy:

- Present every option `check` finds, and recommend the newest release at least
  7 days old. A newer release stays a choice for the user, with its fresh-delta
  risk and its age shown. A patch/minor with a clean diff beats a major with churn.
- For **medium+**, default recommendation is *hold* or *update to an earlier
  safe version*, and say exactly what a human should eyeball before approving.
- Present **majors** separately from patch/minor even when they look clean, so
  breaking-change risk is a conscious choice.
