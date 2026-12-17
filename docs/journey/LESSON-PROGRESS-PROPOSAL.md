# Journey Option A — Lesson_Progress proposal (DRAFT for Ben)

_2026-12-16 · Status: **proposal, nothing changed in Lists or the vault**._
_Copies: `PKA-Business/prds/journey-lesson-progress-proposal-DRAFT.md` (vault) and
`backstage` repo `docs/journey/`. The vault copy is the one to edit; the strand map draft
sits beside it in `prds/` until approved (it moves to `lessons/learning-path/catalog/`
only then, so `validate.js` never sees an unapproved file)._

Defers to, and does not override:
`prds/tech-design-learning-ecosystem.md` (CANONICAL) ·
`prds/ms-lists-build-handoff.md` (CANONICAL, v2 two-list model + v3 status) ·
`lessons/learning-path/catalog/ID-SCHEME.md` ·
`lessons/learning-path/BUILDING-BLOCKS.html` ·
`studio-tools/crm/README.md` · `website/journey/README.md`.

---

## 1. What Option A is

Finish what is already built. No new platform, no new auth.

```
CURRICULUM (files)            PROGRESS (MS Lists)             JOURNEY PAGE (generated)
canonical-catalog.json  ─┐    Student_Master  ─┐
strand-map.json (NEW)   ─┼──► Lesson_Progress ─┼─► export ─► data/<slug>.progress.json ─► build.mjs ─► page
badges.json             ─┘    (exists, empty)  ┘    (NEW)       (snapshot, read-only)        (+ "path" block)
                                                                           │
                                         hosted via THIN-LOADER, gated by Wix Members (unchanged)
```

Gap it closes: today the Journey page shows *this week* (focus, practice,
recordings) but not *the path* — which skills are passed, per strand, and
what's next. That record has a home (`Lesson_Progress`) that has never been used.

## 2. Ground truth found (2026-12-16)

| Fact | Source | Confidence |
|---|---|---|
| `Lesson_Progress` exists, list id `e0047171-…d410`, OneDrive personal site | `studio-tools/dashboard/lists_config.json` | Certain |
| It is **empty** | `crm/README.md` ("The list is empty today") | Likely (as of 2026-08-18) |
| Known columns: `Title`, `BadgeAwarded`, `DateAwarded` | crm validator checks | Certain these exist; **full column set unverified** |
| `crm.py` refuses writes to it until "an explicit write contract exists" | `crm/README.md` | Certain |
| Catalog concepts have **no strand field** | `canonical-catalog.json` keys | Certain |
| A concept can sit in **two strands** (e.g. 04 = Geography + Ear, 06 = Ear + Technique) | `BUILDING-BLOCKS.html` | Certain |
| Students progress **unevenly across strands** by design | BUILDING-BLOCKS header, tech-design §2 | Certain |

**First action for Larry:** dump `Lesson_Progress`'s live columns (Graph
`GET /sites/{site}/lists/{id}/columns`) before anyone adds columns, so §3 is
reconciled against reality, not against this doc.

## 3. Lesson_Progress — proposed columns

**Model: append-only event log.** One row = "on date D, student S reached
state X on concept C." Current state = the latest row per student × concept.

Why a log, not one-row-per-skill-updated-in-place:
- Adding a row from the Lists app on a phone after a lesson is one form; finding and editing the right row is not.
- History is free (when was it introduced, when passed), and the audit trail matches the `crm.py` philosophy.
- Scale is a non-issue: 20 students × ~60 real-student concepts × ~3 events ≈ 3,600 rows, far under the 5,000-item view threshold. Revisit if it nears that (index `StudentID`).

| Column | Type | Required | Notes |
|---|---|---|---|
| `Title` | text | ✅ | `PROG-####`, same convention as `STU-`/`BILL-` |
| `Student` | lookup → Student_Master | ✅ | Same pattern as Billing_Ledger |
| `StudentID` | text | ✅ | `STU-####`. Kept alongside the lookup, per the Billing_Ledger rule |
| `ConceptID` | text | ✅ | Canonical ID (`F-07`, `P-23`, `LH-03`). **Text, not a lookup** — the catalog is a file, not a list. Validator enforces it exists |
| `State` | choice | ✅ | `Introduced` · `Practicing` · `Checkpoint Passed` |
| `EventDate` | date | ✅ | Lesson date, not entry date |
| `AwardedBy` | text | ✅ | Default `Ben`. Tech-design §6 says multi-teacher = this one column; add it now, it costs nothing |
| `BadgeAwarded` | text | — | **Exists.** Achievement id from `badges.json`, only on the row that earned it |
| `DateAwarded` | date | — | **Exists.** Required when `BadgeAwarded` is set (validator already checks) |
| `Notes` | text | — | Free text: "passed with LH only", "re-check next week" |

Deliberately **not** columns:
- **Strand / Level** — derived from `ConceptID` via `strand-map.json`. Storing them would drift.
- **Placement per strand** — derived (§5). Stored placements are the `BalanceAfter` mistake again.
- **Goals, exercises** — already live in the Journey data file (`focus`, `practice`, `assignments`). Moving them to Lists is a later decision, not part of A.

## 4. strand-map.json (NEW curriculum file)

Lives beside the catalog: `lessons/learning-path/catalog/strand-map.json`.
Maps strand × level → concept IDs. Draft generated from BUILDING-BLOCKS v1
in this folder: [`journey-strand-map-DRAFT.json`](journey-strand-map-DRAFT.json).

**Needs Ben's editorial pass** (ID-SCHEME already says placement is "an
editorial call, not a mechanical one"):
- `LH-01..LH-10`: the map pins all of L0 to "Vol 6" — which LH concept goes in which strand?
- Players "Landmarks in common keys (Vol 2/5 touch)" and "Lead sheets (Vol 5 charts)": which P-IDs, if any?
- Bridge (Vol 11) and the adult volumes: unmapped. Fine to leave out of Journey for now (Option A is real-student tier).
- BUILDING-BLOCKS and PATH-MAP are flagged stale (v1, 2026-07-03). This file becomes the machine-readable successor; the HTML map can later be generated from it.

## 5. Derived placement (how "where am I on my Journey" is computed)

Per student, per strand:
- **Passed** concepts = latest state `Checkpoint Passed`.
- **Strand level** = highest level in that strand where every mapped concept is passed. (Levels with zero mapped concepts are skipped, not counted as passed.)
- **Next up** = the lowest-numbered unpassed concept in the next level of that strand.
- **Promotion moment** (PATH-MAP: "all 10 checkpoints signed by Ben → promotion") = all concepts of a track passed. Surfaced to Ben as a prompt; Ben awards, nothing auto-unlocks (tech-design §4: "auto skill-unlocking — Ben awards; automation later").

Override: `Student_Master.AssignedPath` + `PathNotes` already exist for
individual adjustments. No new override column.

## 6. Write contract (required by `crm.py` before any agent writes)

| Rule | Why |
|---|---|
| **Add only.** No `set`, no delete, on Lesson_Progress | Append-only log; corrections are a new row with a `Notes` reason |
| `StudentID` must resolve to a Student_Master row with `StudentStatus` in Active/Trial | No progress for leads or tests |
| `ConceptID` must exist in `canonical-catalog.json` | Typos become orphan rows otherwise |
| `State` choice enforced from the live column | Same as existing choice guard |
| `EventDate` not in the future | Same as ledger check #13 |
| `--reason` ≥ 8 chars, dry run unless `--apply`, logged to `students/CRM-AUDIT.md` | Existing guard rails, unchanged |
| Larry writes only from a recap Ben has approved | THE NOTE RULE spirit: progress is Ben's judgment, never generated |

Ben entering rows by hand in the Lists app needs no contract — that is the
expected path at first (OPUS-21: "Lesson_Progress manually at first").

## 7. Validator additions (`crm.py validate --list lesson_progress`)

1. `ConceptID` exists in the catalog — **HIGH**
2. `StudentID` resolves; lookup and text agree — **HIGH**
3. `EventDate` present, not future — **MED**
4. State regression (Passed → Practicing) without a `Notes` reason — **LOW**
5. `BadgeAwarded` id exists in `badges.json` — **MED**
6. Concept not in `strand-map.json` (won't appear on the path) — **LOW**

## 8. Journey page changes

1. **Exporter** (new, Python, reuses `crm.py`'s Graph auth): reads Lesson_Progress
   + catalog + strand map → writes `website/journey/data/<slug>.progress.json`
   (per-strand levels, passed list, next-up, recent achievements). Read-only
   against Lists.
2. **Data file:** each `data/<slug>.json` gains `student.studentId` (`STU-####`)
   to join page ↔ list. Today the join is by name only.
3. **`build.mjs`:** new optional `path` block — 8 strands × levels, passed /
   current / next. Stays zero-dependency: it reads the snapshot file, never
   calls Graph. Absent snapshot → block dropped with a warning (same pattern as
   THE NOTE RULE).
4. **Privacy gate unchanged:** the snapshot carries concept IDs/titles and
   dates only — no email, last name, or phone, so `--hosted` still passes.

## 9. Order of work

| Step | Who | Done when |
|---|---|---|
| 1 | Larry | Live Lesson_Progress columns dumped; §3 reconciled |
| 2 | **Ben** | Approves §3 columns + §6 contract; edits `journey-strand-map-DRAFT.json` (§4 questions) |
| 3 | Ben (Lists UI) | Columns added; 3 real rows entered for one student (suggest Steven: uneven strands, the canon's own example) |
| 4 | Larry | Validator additions (§7) green on those rows |
| 5 | Larry | Exporter + `path` block; Steven's page rebuilt and reviewed locally |
| 6 | Ben | Approves; publish via the existing `publish.mjs` / Wix path |
| 7 | Ben | Backfill the other students' passed checkpoints from recaps (≈ 1 hr at 20 students) |

## 10. Automatic updates (later — Ben, 2026-12-17: "we need to figure out how to automatically update it")

Two separate things get automated. Keep them separate: one is Ben's
judgment, the other is plumbing.

**A. Getting progress INTO the list** (judgment stays with Ben)

| Option | How | Effort | Notes |
|---|---|---|---|
| A1. Recap → proposed rows | After a recap is approved, Larry reads it and drafts Lesson_Progress rows as a dry run; Ben ticks an `Approve:` card; rows written under the §6 contract | Low, fits the existing recap → award loop | **Recommended first.** No new UI; uses the approval pattern already in use for publishing |
| A2. "Mark passed" in Backstage | Student picker → concept picker → one tap writes the row via Graph | Medium | Backstage already signs in with MSAL and calls Graph; needs a Lists write scope added to the Larry Tools app registration. Best for in-lesson capture on the phone |
| A3. Lab practice → "Practicing" | Play Well Lab activity marks a concept as Practicing | High | Needs cross-device practice data (THIN-LOADER option 3 / Option C). Never auto-marks Passed: checkpoints are Ben-signed |

**B. Getting the list ONTO the page** (pure plumbing, safe to fully automate)

| Option | How | Notes |
|---|---|---|
| B1. Scheduled run | Nightly: exporter → `build.mjs --hosted` → `publish.mjs --apply` | Simplest. Pages are at most a day stale. Runs where Larry's Graph auth lives today |
| B2. On change | Power Automate "when an item is created" on Lesson_Progress → triggers the same pipeline | Same-minute updates, but needs somewhere for the flow to call (a GitHub Action with an app-registration secret). [Likely] the GitHub/HTTP connectors are Premium — check licence before choosing |

Guard rails that stay true under automation: `publish.mjs` still refuses
first-time pages without Ben's approval entry; THE NOTE RULE still applies; the
privacy gate still runs; the exporter is read-only against Lists.

**Suggested path:** A1 + B1 together once §9 step 6 is done. Add A2 when the
Lists app on the phone feels slow. A3/B2 only if real usage asks for them.

## 11. Risks

| Risk | Confidence | Mitigation |
|---|---|---|
| Live columns differ from this doc | Likely | Step 1 before anything |
| Entry tax kills it (the June normalized model "stalled at audited but never used") | Likely | One form, 4 required fields, phone-friendly; event log means no row-hunting. Later: a "mark passed" button in Backstage |
| Strand map editorial work stalls step 2 | Likely | Ship with F + P only (already mapped); LH and adult volumes later |
| Practice streaks stay single-device | Certain | Known limit (THIN-LOADER option 1). Not in Option A's scope; that is the Option C trigger |
| Second source of truth for goals/practice (JSON) vs progress (Lists) | Certain | Accepted: different jobs. Progress = durable record; JSON = this week's page content |
