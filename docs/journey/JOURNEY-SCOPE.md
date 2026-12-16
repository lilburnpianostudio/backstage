# Journey — Scope (v0.1, draft)

> **⚠️ ON HOLD (2026-12-16): this draft was written without the studio's existing
> canon and conflicts with it.** Read these first (OneDrive `PKA-Business/`):
> - `prds/tech-design-learning-ecosystem.md` — CANONICAL, signed off 2026-07-07
>   (data plane = MS Lists + files; Wix/experience stores nothing canonical;
>   no custom auth in MVP; parent MVP = curated delivery)
> - `lessons/learning-path/catalog/` — `canonical-catalog.json`, `ID-SCHEME.md`
>   (162 concepts, IDs like `F-07`, `P-23`), `PORTAL-SCHEMA.md`
> - `lessons/learning-path/BUILDING-BLOCKS.html` — 8 strands; placement is per strand
> - `website/journey/` — existing generator (build/update/add/publish.mjs),
>   `THIN-LOADER.md` hosting plan, 4 live student pages
>
> The tracks → levels → single `current_level` model below is wrong for this
> curriculum (placement is per strand). Do not apply `schema.sql` as-is.
> Direction is pending Ben's choice between options A/B/C in chat.

Student-facing dashboard for Thomas Music Studio: progress, goals, exercises,
rewards, and a skill path to unlock. Replaces the Journey page on Wix.

Status: **scoping** (v0.2: studio iPad mode dropped). Nothing here is built or deployed yet.

---

## 1. Decisions locked

| Decision | Choice | Why |
|---|---|---|
| Platform | Installable web app (PWA), browser-first, iPad landscape primary | Works in any browser; same free GitHub Pages pattern as Backstage |
| Backend | Supabase (Postgres + Auth + Row Level Security) | Real per-family privacy enforced in the database, not the UI |
| Who uses it | Families on their own devices; teacher on own device | No studio iPads; see §3 |
| Curriculum | One shared path; students sit at different levels | Modelled as **tracks → levels → skills** so new tracks later need no rebuild |
| Teacher editing | Separate from what families see | Families never get edit controls |

## 2. Open items

| # | Question | Blocks | How to resolve |
|---|---|---|---|
| O1 | Where does Journey data live on Wix today? | J3 (migration) only | Discovery checklist in §8 (10 min) |
| O2 | ~~How many students?~~ **~20** (resolved) | — | Manual re-entry is viable for J3 regardless of Wix source; free tiers are ample |
| O3 | ~~Skill list~~ Already exists: `canonical-catalog.json` (resolved) | — | Import, don't retype |
| O4 | Do parents/students ever write (check off practice)? | Post-J2 | Decide after families use J1 |

## 3. Who uses it

### Families (home iPad / phone / any browser)
- Parent is the account holder (COPPA: no child accounts; see §7).
- Sign in with **email + 6-digit code** (not a magic link — see Risk R1).
- Sees only their own children. Multiple kids → student picker.
- Read-only in v1.

### Teacher (own phone / iPad / laptop)
- Teacher account sees and edits every student.
- **Student view**: open any student's dashboard exactly as the family sees
  it (no edit controls) to walk through it together in a lesson or to check
  what a parent will see.
- No studio iPads, so no shared-device lock is needed. If shared studio
  devices ever appear, add a read-only `studio` role rather than sharing the
  teacher login.

## 4. Data model

```
tracks ─┬─ levels ── skills              ← curriculum, defined once
        │
families ── students ── enrollments (student × track, current level)
                     ├─ skill_progress (locked | unlocked | mastered)
                     ├─ goals
                     ├─ exercises (optionally tied to a skill)
                     └─ rewards
profiles (auth user → role: parent | teacher, family)
```

- **Tracks** exist from day one with a single row (e.g. "Core Piano").
  Adding a track later = insert rows, no schema change.
- **Levels** are ordered stages within a track; a student's place on the path
  is `enrollments.current_level_id`.
- **Skills** belong to a level and are ordered within it. No prerequisite graph
  in v1 — order within level is enough. Add `skill_prereqs` only if a real
  branching path appears.

Full draft SQL with RLS: [`schema.sql`](schema.sql).

## 5. Screens (iPad landscape first, scales down to phone)

1. **Sign in** — email → 6-digit code.
2. **Student picker** — family with >1 child, or teacher (searchable list).
3. **Dashboard**
   - Header: name, track, level, progress ring (skills mastered / total in level)
   - Goals (current, with target dates)
   - This week's exercises
   - Skill path: current level expanded, past levels collapsed, next level previewed (locked)
   - Rewards shelf
4. **Teacher edit** (teacher only) — per student: assign exercise, set skill
   state, add goal, give reward, move level. Target: < 1 min after a lesson.
   Toggle to **Student view** = the family's dashboard, read-only.

## 6. Phases

| Phase | Deliverable | Done when |
|---|---|---|
| **J0** | Supabase project, `schema.sql` applied, seed track + 2 fake families | Test parent A cannot see family B's child (verified by query, not UI) |
| **J1** | Read-only dashboard PWA | A real student's data renders in iPad Safari **and** from the home-screen icon |
| **J2** | Teacher edit + Student view | Ben updates a student after a lesson in < 1 min |
| **J3** | Migrate from Wix, cut over | Wix Journey page links to the new app; Wix copy frozen |
| Later | Parent/student check-offs, streaks, notifications, second track | Only if J1–J3 get used |

## 7. Risks

| # | Risk | Confidence | Mitigation |
|---|---|---|---|
| R1 | iOS home-screen PWAs have separate storage from Safari, so magic-link emails sign in the wrong context | Likely | Email OTP (6-digit code) typed into the app |
| R2 | Supabase Free pauses projects after ~1 week of low activity | Certain | Weekly lessons usually keep it alive; add a weekly keep-alive ping before summer, or Pro plan |
| R3 | COPPA (US, under-13s) | Likely applies | Parent is account holder; store first name + progress only; no DOB, photos, school |
| R4 | Two identity systems (Microsoft for Backstage, Supabase for Journey) | Certain | Accept for v1. Teacher has a Supabase teacher account. Revisit if it hurts |
| R5 | Wix data source unknown → J3 effort unknown | Certain | §8 discovery before J3 planning |
| R6 | Running Wix + Journey in parallel indefinitely | Likely | Set a cutover date at J3 start |

## 8. Wix discovery checklist (resolves O1)

Do this in the Wix dashboard (menu names may differ slightly):

1. Dashboard → **CMS** (sometimes "Content Manager" / "Databases").
   Any collections like *Students*, *Progress*, *Goals*, *Skills*?
   → If yes, note collection names + columns. Export each to CSV.
2. Open the **Editor** → Journey page → click a progress/goal element.
   Does it show **Connect to data** / a dataset icon?
   → Yes = CMS-driven. No = typed by hand.
3. Is there a **Dev Mode / Velo** code panel on that page with code in it?
   → Screenshot it; it may reveal where data comes from.
4. Is the page behind **Members** login, and is it one page per student or one
   dynamic page?

Outcome → J3 approach:

| Finding | Migration |
|---|---|
| CMS collections | CSV export → import script into Supabase |
| Hand-typed pages | Manual re-entry via the J2 teacher screen (fine at small student counts) |
| Third-party app | Check its export; otherwise manual |
