---
name: jira
description: Read and change Jira Cloud issues through the Atlassian MCP - view, search with JQL, create, edit, link, transition, rank, comment, attach, assign. Use when the user mentions Jira, an issue key such as ENP-123, an epic, or JQL, wants a plan pushed into Jira, or says to begin, start, or pick up a ticket.
---

# Jira through the Atlassian MCP

The Atlassian tools work only inside `codemode`. Start every script with this prelude. The recipes below write it as `// PRELUDE`.

```js
const A = async (name, args = {}) => {
  const r = await tools["mcp__atlassian__" + name](args);
  const text = r.content.map(c => c.text ?? "").join("");
  if (r.isError) throw new Error(`${name}: ${text.slice(0, 600)}`);
  const j = JSON.parse(text.split("\n")[0]);
  return j.data ?? j;
};
const cloudId = (await A("getAccessibleAtlassianResources")).resources[0].cloudId;
const R = (name, inputs) => A("executeRead", { name, cloudId, inputs });
const W = (name, inputs) => A("executeWrite", { name, cloudId, inputs });
```

- **`A(tool, args)`** calls a listed tool and returns the parsed payload. It throws on an error, with the error text. Listed tools: `getJiraIssue`, `searchJiraIssuesUsingJql`, `createJiraIssue`, `editJiraIssue`, `transitionJiraIssue`, `addOrEditJiraIssueComment`, `listJiraIssueComments`, `atlassianUserInfo`, `discover`.
- **`R(op, inputs)` and `W(op, inputs)`** run an operation that is not a listed tool, such as `listJiraIssueTransitions` or `createJiraIssueLink`.
- **Use a recipe when one fits.** For other work, find the operation with `A("discover", { query })` and copy its input names from the result.
- **Inputs:** before the first call to a tool that has no recipe here, run `return await describeTool("mcp__atlassian__<name>")` and read the whole result. Input names changed between MCP versions, so do not guess them.
- **Reads:** pass `view: "evidence"` to `getJiraIssue` and `searchJiraIssuesUsingJql`. The default `compact` view leaves out `parent`, `issuetype`, `reporter`, links, and custom fields, even when you name them in `fields`.
- **Return a projection.** Make the script return only the fields you need, not the raw payload. An evidence search of 20 issues is about 150K characters, because it includes each description.
- **Do the whole job in one script** when the steps do not need your judgment between them: look up, change, then verify.

## "Begin work on KEY": transition first

When the user says to begin, start, pick up, or take a ticket, do these before any other work. Other work includes reading the repo, planning, and writing code.

1. Read the issue with `getJiraIssue` and show it to the user.
2. If the status is not an in-progress status, use the move recipe below to move it to one.
3. If the issue has no assignee, set `assignee` with `editJiraIssue`. Get your accountId from `atlassianUserInfo`. If another person is the assignee, ask before you change it.
4. Report the transition in one line, then start the work.

## Move issues to a status or a board column

The user can name a status, such as "Selected for Development", or a board column, such as "To Do". A column can hold more than one status, so look up the board first. The transition name can differ from the status it leads to, so match `to`.

Look up, then return the choices:

```js
// PRELUDE
const project = "ENP", target = "To Do", key = "ENP-123";
const boards = (await R("listJiraBoards", { projectKeyOrId: project })).values.filter(b => b.location?.projectKey === project);
const columns = (await R("getJiraBoardConfig", { boardId: boards[0].id })).columnConfig.columns;
const col = columns.find(c => c.name.toLowerCase() === target.toLowerCase());
const transitions = (await R("listJiraIssueTransitions", { issueIdOrKey: key })).transitions.map(t => ({ id: t.id, name: t.name, to: t.to.name }));
return { board: boards[0].name, columnStatuses: col?.statuses.map(s => s.name), transitions };
```

If the target is a column with more than one status, pick the status that the column's other issues use most, or ask the user. Then apply it:

```js
// PRELUDE
const keys = ["ENP-123", "ENP-234"], transitionId = "31";
const out = [];
for (const k of keys) out.push([k, (await A("transitionJiraIssue", { cloudId, issueIdOrKey: k, transitionId })).statusName]);
return out;
```

## Rank issues

Use `editJiraIssue` with `rankBeforeIssue` or `rankAfterIssue`. No separate rank tool exists. To put issues at the top of a column, rank the first one before the current top issue, and rank each next one after the one before it. This recipe can follow the transition loop in the same script.

```js
// PRELUDE
const keys = ["ENP-123", "ENP-234"], statuses = ["Selected for Development", "Development", "Ready For Development"];
const jql = `project = ENP AND status in (${statuses.map(s => `"${s}"`).join(",")}) ORDER BY Rank ASC`;
const top = (await A("searchJiraIssuesUsingJql", { cloudId, jql, maxResults: 1 })).issues[0]?.key;
let prev = null;
for (const k of keys) {
  if (k !== top) await A("editJiraIssue", { cloudId, issueIdOrKey: k, ...(prev ? { rankAfterIssue: prev } : { rankBeforeIssue: top }) });
  prev = k;
}
return (await A("searchJiraIssuesUsingJql", { cloudId, jql, maxResults: keys.length + 1 })).issues.map(i => i.key);
```

## Create issues

Write each description to a body file first. Then create all the issues in one script. `parent` takes the epic key as a string. The result has the new key, and the create sets `parent` when it succeeds.

```js
// PRELUDE
const items = [["tickets/a.md", "Summary A"], ["tickets/b.md", "Summary B"]];
const out = [];
for (const [path, summary] of items) {
  const description = await tools.read({ path });
  out.push([path, (await A("createJiraIssue", { cloudId, projectKey: "ENP", issueType: "Task", parent: "ENP-100", summary, description })).key]);
}
return out;
```

Verify with one JQL search, such as `parent = ENP-100 ORDER BY created DESC`. Body text cannot refer to local files, because the ticket worker cannot open them.

## Descriptions and comments: the body file

A body file holds one description or comment, such as `ENP-123-description.md`. The body file is the source of truth. Its extension sets the format: `.md` is Markdown, and `.html` is HTML.

1. Pull the body into a file with the script below. Skip this step for a new issue.
2. Change the file with the edit tool, or write a new file.
3. Push the file with the script below.
4. Pull again to verify the result.

Make each later change in the file and push again. If the user edited the issue in the web UI, pull first.

Pull. The script writes the body to disk, so the body does not pass through your output:

```js
// PRELUDE
const key = "ENP-123";
const d = await A("getJiraIssue", { cloudId, issueIdOrKey: key });
const path = `${key}-description.${d.appliedContentFormat === "html" ? "html" : "md"}`;
await tools.write({ path, content: d.fields.description ?? "" });
return path;
```

Push:

```js
// PRELUDE
const key = "ENP-123", path = "ENP-123-description.html";
const body = await tools.read({ path });
const contentFormat = path.endsWith(".html") ? "html" : "markdown";
await A("editJiraIssue", { cloudId, issueIdOrKey: key, fields: { description: body }, contentFormat });
return "ok";
```

For a comment, pass the body as `commentBody` to `addOrEditJiraIssueComment`. To change a comment, get its `commentId` from `listJiraIssueComments`, and pull with `responseContentFormat: "html"`.

### Pick the format

- **Markdown:** use it by default. It covers headings, lists, task lists, tables, code blocks, quotes, links, bold, italic, and inline code.
- **HTML:** use it when the body needs a panel, an expand, a mention, a status badge, a date, an emoji, colored text, or an image.
- **Keep the format that the pull gave you.** If the pull wrote an `.html` file, the body holds nodes that Markdown cannot hold. A Markdown push of that body deletes them.

Before you write HTML, get the element shapes and the nesting rules:

```js
// PRELUDE
return (await R("getContentFormatGuide", { toolName: "editJiraIssue" })).body;
```

The guide covers Confluence too. Column layouts (`<section data-type="layout-*">`) are Confluence only, and Jira refuses them.

## Links

Use `W("createJiraIssueLink", { linkType, inwardIssue, outwardIssue })`. With `linkType: "Blocks"`, `inwardIssue` blocks `outwardIssue`. "Spike, then implementation" is `inwardIssue: SPIKE`, `outwardIssue: IMPL`.

After you create links, verify the direction with JQL before you report:

```
issue in linkedIssues("ENP-345","blocks")         -- what ENP-345 blocks
issue in linkedIssues("ENP-345","is blocked by")  -- what blocks ENP-345
```

## Jira facts

- **An epic child uses `parent`.** Do not also create a link to the epic. Find children with `parent = KEY`. If an old project returns nothing, use `"Epic Link" = KEY`.
- **Names differ per project.** Before a bulk operation in an unfamiliar project, list the transitions, issue types, and link types.
- **Custom fields go by name** in `additional_fields`, such as `{"Story Points": 8}`.
- **To attach a file,** use `uploadAttachmentToJiraIssue`. It has two phases, and the first phase gives a shell command to run.
- **No tool deletes an issue link.** Tell the user to delete it in the web UI.
- **No tool creates issues in bulk.** Call `createJiraIssue` once for each issue.
