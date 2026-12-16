# Journey — Scope (v0.1, draft)

Student-facing dashboard for Thomas Music Studio: progress, goals, exercises,
rewards, and a skill path to unlock. Replaces the Journey page on Wix.

Status: **scoping**. Nothing here is built or deployed yet.

---

## 1. Decisions locked

| Decision | Choice | Why |
|---|---|---|
| Platform | Installable web app (PWA), browser-first, iPad landscape primary | Works in any browser; same free GitHub Pages pattern as Backstage |
| Backend | Supabase (Postgres + Auth + Row Level Security) | Real per-family privacy enforced in the database, not the UI |
| Who uses it | **Both** families (home) and studio (lesson iPad) | See §3 for how the two modes differ |
| Curriculum | One shared path; students sit at different levels | Modelled as **tracks → levels → skills** so new tracks later need no rebuild |
| Teacher editing | Separate from what families see | Families never get edit controls |

## 2. Open items

| # | Question | Blocks | How to resolve |
|---|---|---|---|
| O1 | Where does Journey data live on Wix today? | J3 (migration) only | Discovery checklist in §8 (10 min) |
| O2 | Roughly how many students / families? | Nothing yet; sizes J3 effort | Ben |
| O3 | Skill list for the first track (names, order, levels) | J0 seed data | Ben drafts; Claude structures |
| O4 | Do parents/students ever write (check off practice)? | Post-J2 | Decide after families use J1 |

## 3. The two modes

### Family mode (home iPad / phone / any browser)
- Parent is the account holder (COPPA: no child accounts; see §7).
- Sign in with **email + 6-digit code** (not a magic link — see Risk R1).
- Sees only their own children. Multiple kids → student picker.
- Read-only in v1.

### Studio mode (lesson iPad)
- The **teacher** account is signed in on the studio iPad.
- Teacher picks a student → app enters **Lesson Lock**: only that student is
  shown, picker and edit controls hidden, exit requires a teacher PIN.
- Teacher edits (assign exercise, unlock skill, award reward) happen from the
  teacher screen, not while a student is looking.

> Lesson Lock is a **UI guard, not a security boundary**: the session itself
> can read every student. Acceptable for a supervised studio iPad. If the iPad
> is ever left with students unsupervised, use option B below instead.

| Studio option | How | Tradeoff |
|---|---|---|
| **A. Teacher account + Lesson Lock** (recommended for v1) | One login, PIN to exit | Simplest; relies on supervision |
| B. Separate `studio` role, read-only | Studio iPad can view all, edit none; teacher edits on own device | Safer; two devices in lessons |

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
2. **Student picker** — family with >1 child, or teacher.
3. **Dashboard**
   - Header: name, track, level, progress ring (skills mastered / total in level)
   - Goals (current, with target dates)
   - This week's exercises
   - Skill path: current level expanded, past levels collapsed, next level previewed (locked)
   - Rewards shelf
4. **Teacher edit** (teacher only) — per student: assign exercise, set skill
   state, add goal, give reward, move level. Target: < 1 min after a lesson.
5. **Lesson Lock** overlay + PIN exit.

## 6. Phases

| Phase | Deliverable | Done when |
|---|---|---|
| **J0** | Supabase project, `schema.sql` applied, seed track + 2 fake families | Test parent A cannot see family B's child (verified by query, not UI) |
| **J1** | Read-only dashboard PWA | A real student's data renders in iPad Safari **and** from the home-screen icon |
| **J2** | Teacher edit + Lesson Lock | Ben updates a student after a lesson in < 1 min |
| **J3** | Migrate from Wix, cut over | Wix Journey page links to the new app; Wix copy frozen |
| Later | Parent/student check-offs, streaks, notifications, second track | Only if J1–J3 get used |

## 7. Risks

| # | Risk | Confidence | Mitigation |
|---|---|---|---|
| R1 | iOS home-screen PWAs have separate storage from Safari, so magic-link emails sign in the wrong context | Likely | Email OTP (6-digit code) typed into the app |
| R2 | Supabase Free pauses projects after ~1 week of low activity | Certain | Weekly lessons usually keep it alive; add a weekly keep-alive ping before summer, or Pro plan |
| R3 | COPPA (US, under-13s) | Likely applies | Parent is account holder; store first name + progress only; no DOB, photos, school |
| R4 | Two identity systems (Microsoft for Backstage, Supabase for Journey) | Certain | Accept for v1. Teacher has a Supabase teacher account. Revisit if it hurts |
| R5 | Lesson Lock bypass on studio iPad | Certain (by design) | Supervision, or studio option B |
| R6 | Wix data source unknown → J3 effort unknown | Certain | §8 discovery before J3 planning |
| R7 | Running Wix + Journey in parallel indefinitely | Likely | Set a cutover date at J3 start |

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
