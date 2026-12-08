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
| Site | `customfield_10028` | `TRUNK`, `TEST`, `PROD`: which VM a "Ready To Build" / "Ready To Test" ticket is at |
| Fix versions | `fixVersions` | a release, e.g. `1188` ("malachite") |
| Special Attention | (field id not checked) | manual steps needed to build the ticket on TEST |

## Status flow
Board columns are statuses. From "Ready To Build" on, the **Site** field says which VM the
ticket is at, and the ticket goes through build and test once per site:

| Step | Status | Site | Meaning |
|---|---|---|---|
| 1 | New Request | | not started |
| 2 | In Development | | being worked on |
| 3 | Code Review | | PR open for review |
| 4 | Ready To Build | TRUNK | waiting for the next trunk build (trunk: the CI-built VM developers test on) |
| 5 | Ready To Test | TRUNK | built on trunk; developers test it there |
| 6 | Ready To Build | TEST | passed on trunk; waiting for the TEST build (TEST: the staging VM, more stable than trunk, where the internal team tests) |
| 7 | Ready To Test | TEST | built on TEST; the team tests it there |
| 8 | Ready To Build | PROD | passed on TEST; waiting for the production release |
| 9 | Ready To Test | PROD | released; checked on production |
| 10 | Resolved | | done |

- **Need Reqts** is outside the numbered flow: the ticket is waiting for requirements before
  work can start.
- **A failed test, at any site, sends the ticket back to In Development.** It then goes through
  Code Review and every site again.
- Moving to the next site means going from "Ready To Test" back to "Ready To Build" with a new
  Site. That is the one place a ticket moves left on the board without having failed.
- In a hand-off, say where the ticket stands in these terms, e.g. "PR approved: ready for
  Ready To Build, Site TRUNK".

## Sprint cycle
Sprints usually last 4 weeks.

1. **Sprint start:** the team pulls in enough tickets to fill its time, usually 11 story points
   per developer per week, so about 44 per developer per sprint.
2. **During the sprint:** each developer works through tickets as they have bandwidth. The aim
   is to get each ticket to Ready To Build, Site TEST, as soon as possible.
3. **Sprint end:** TEST is built with the release candidate, and its tickets move to Ready to
   Test, Site TEST. A ticket that needs manual steps for the TEST build has them in the
   **Special Attention** field.
4. **Bailing:** the TEST staging environment is handed to the **Bailers**, a rotating group who
   test each ticket. It passes to Ready To Build, Site PROD, or fails back to In Development.

When planning a crewmate's work, aim for it to reach Ready To Build, Site TEST, before the
sprint ends. A ticket that needs manual deploy steps should come with paste-ready text for
Special Attention.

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
