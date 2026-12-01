# Working with ZFIN Jira from the host (`acli`)

How the supervisor reads, creates and grooms ZFIN tickets. `acli` runs on the host only; the
sidecar containers have no Jira access, so the supervisor fetches what a crewmate needs into
`.sidecar/data/` (`fleet intake` does this for a ticket).

**Outward actions need the developer's yes:** creating a ticket, commenting, transitioning or
resolving, and editing a field. Show the draft first. Reading is always fine.

## Reading
- `acli jira workitem view ZFIN-1234` prints the summary, status and description, but **not**
  comments, links, attachments, dates, sprint or points. For those, use
  `acli jira workitem view ZFIN-1234 --json --fields '*all'` and read the JSON
  (`.claude/skills/zfin-fleet/bin/adf2md.py` turns it into a readable brief).
- Read the comments: they often supersede the description. Check linked tickets too, since a
  clone (link type "Cloners") may already have done the work.
- Attachments: the JSON lists their names only. Ask the developer for the file.

## Fields
| Field | Where | Values seen |
|---|---|---|
| Components | `components: [{"name": "Infrastructure"}]` | Infrastructure, … |
| Sprint | `customfield_10020` | `68` = "Product Backlog" (where new tickets go unless told otherwise) |
| Story points | `customfield_10026` | a number |
| Status | | new tickets start as "New Request" |
| Type | | Task, Story, Bug |
| Link types | | `1 - Relates`, `Cloners` |

## Creating a ticket
Descriptions must be ADF, not Markdown. Write Markdown, convert it with
`.claude/skills/zfin-fleet/bin/md2adf.py`, and wrap it:

```json
{"projectKey": "ZFIN", "type": "Task", "summary": "…",
 "description": <md2adf output>,
 "additionalAttributes": {"components": [{"name": "Infrastructure"}],
                          "customfield_10020": 68, "customfield_10026": 3}}
```

`acli jira workitem create --from-json ticket.json --json` returns the new key in `.key`. Then
link it: `acli jira workitem link create --out ZFIN-NEW --in ZFIN-OLD --type "1 - Relates"`.
Re-read the ticket with `--json --fields '*all'` to check the component, sprint, points and link
took.

## Commenting
Convert the Markdown with `md2adf.py` too, then
`acli jira workitem comment create --key ZFIN-1234 --body-file comment.adf.json`. To fix your
own comment, add `--edit-last` (it replaces the body instead of adding a second comment).

`md2adf.py` handles Markdown tables (first row is the header). It doesn't nest marks: inline code inside `**bold**` stays as literal backticks. Write
`**Label:** text with `code`` instead.

## Conventions the developer uses
- **Splitting a large ticket:** separate Tasks in the Product Backlog, each linked "1 - Relates"
  to the original, rather than subtasks. Propose the whole breakdown (summary, scope, points,
  dependencies) first; the developer may create them one at a time. Then comment on the
  original with the breakdown. **Leave the original open** until every ticket split from it is
  finished; only then resolve it.
- **A comment that should be its own ticket:** create the ticket, link it to the one with the
  comment, and leave the comment alone (the developer edits it if needed).
- **Grooming an old ticket:** check its claims against current code and the latest production
  dump (e.g. which listed tables still exist), look for linked clones that did the work, then
  propose a resolution with a ready-to-paste comment. The developer usually posts it.
- **Write-ups for a later ticket:** give the developer paste-ready text and save a copy in the
  stack's `.sidecar/deliverables/` so it is archived at teardown.
- Story points: offer an estimate when asked; the developer adjusts.
- **Keep descriptions short.** Give what's needed to do the work and point to the source ticket
  for history; don't retell linked tickets. Detail (per-table stats, investigations) belongs in a
  comment or a deliverable, not the description.
- **Database cleanup tickets:** don't make separate archives of dropped tables. The daily
  production snapshots (`/research/zunloads/databases/zfindb/<YYYY.MM.DD.N>/`) already hold them;
  say which snapshot date has the data. The ticket is the record: no tombstone file in the repo.
  Have the work name the drop migration after the ticket (`ZFIN-NNNN.sql`), so a grep for a table
  name finds the `drop table` and leads to the ticket. Only data worth keeping on its own (e.g. the
  Thisse imports) gets a separate dump.
- **Ask before every description edit**, including small follow-up fixes: show the before and
  after, then wait for a y. An earlier y covers only the change it was given for.
