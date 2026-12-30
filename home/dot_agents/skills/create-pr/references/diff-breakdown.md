# Diff breakdown

Make a table of line counts by category. The table tells a reviewer *why* the diff is its size. Find the categories in the diff. Do not assume them.

## 1. Read the files and the commits

```bash
git diff <base>...HEAD --numstat
git log <base>..HEAD --oneline
```

Group the files by **purpose**, not by extension or directory. A `*_test.go` file and a `charts/*/tests/*.yaml` file are both tests.

The commit log is the author's statement of what belongs together:

- Files from one commit with one purpose are one category, even when their paths differ.
- A commit such as `chore: regen CRD manifests` marks a change as mechanical. Put it with the generated files.
- A one-time bootstrap gets a different name than ongoing maintenance.

## 2. Choose 4 to 8 categories

- **Generated files** get their own category: CRD manifests, protobuf stubs, deep-copy methods, API clients. They add lines but hold no human decision.
- **Tests** get their own category. The ratio of test lines to production lines is a signal.
- **Workflow artifacts** (plans, specs) are separate from **user-facing docs**.
- **Infrastructure layers** are separate from each other and from the source: a Helm chart, a CI workflow.
- **Trivia** has no row: lock files, version bumps, `go.mod`, badges. Put it in the category that caused it.
- If the smallest two or three rows total fewer than about 50 lines, merge them into one row, such as "Release prep & deps".

## 3. Count with awk

Do not add the numbers yourself. Replace the `if`/`else` branches with your categories. The first match wins, so each file is in exactly one category.

```bash
git diff <base>...HEAD --numstat | awk -F'\t' '
{
  if      ($3 ~ /_test\.go$|\/tests\//)  c = "Tests"
  else if ($3 ~ /^docs\/plans\//)        c = "Plans"
  else                                   c = "Production code"
  add[c] += $1; del[c] += $2; ta += $1; td += $2
}
END {
  print "| Category | Added | Removed |"
  print "|---|---:|---:|"
  fflush()
  rows = "sort -rn | cut -f2-"
  for (c in add) printf "%d\t| %s | +%d | %s |\n", add[c], c, add[c], (del[c] ? "-" del[c] : "0") | rows
  close(rows)
  printf "| **Total** | **+%d** | **%s** |\n", ta, (td ? "-" td : "0")
}'
```

The output is the finished Markdown table, with the largest category first. Paste it as it is.

Done when: the Total row matches `git diff <base>...HEAD --shortstat`, and the `else` category holds only what its name says. If a file is in the wrong row, fix the patterns and run the script again.

## 4. Add one sentence

Put one sentence above the table when something is notable: the ratio of tests to production code, or a generated category that dominates the count. Example: "Most of this diff is generated CRD manifests. The hand-written change is about 300 lines." If nothing is notable, omit the sentence.
