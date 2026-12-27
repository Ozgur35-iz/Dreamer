# Supabase

This directory holds the local configuration for your Supabase project, along with the migrations, functions, and seed data you add over time. Commit it to version control, but leave out local CLI state such as `.temp/` and any file with secrets, like `functions/.env`.

Run `supabase --help` to see what the CLI can do, or read the [local development guide](https://supabase.com/docs/guides/local-development).

[Supabase](https://supabase.com) is an open source Postgres development platform.

## Local curriculum setup

Place the private answer-key seed supplied by the project maintainers at `supabase/seed.private.sql`. Maintainers with access to the approved Chess curriculum can prepare this file from its placement and skip answer-key tables. The file inserts one row per question into `curriculum_private.assessment_answer_keys (question_id, correct_option_id, explanation)`. For example, question `P01` uses `chess-p01` as its question ID. An option ID is the question ID followed by a hyphen and the lowercase option letter.

Run `git check-ignore supabase/seed.private.sql` to confirm Git ignores the file. Keep it out of commits and share it privately. The complete seed and database tests require all 40 keys.

1. Start Docker and run `npx supabase start`. The Dreamer API uses port `55421`, PostgreSQL uses `55422`, Studio uses `55423`, and Mailpit uses `55424`.
2. Run `npx supabase db reset --local` against the disposable local database. This deletes its current contents, applies the migrations, and loads `seed.sql` followed by `seed.private.sql`.
3. Run `npx supabase test db --local` to verify the seed, constraints, and client access restrictions.

## Learner hobby deletion

Hard-deleting a learner hobby selection permanently removes its assessment history, skill completions, session progress, and journal entries. Normal hobby switching and temporary deselection must preserve the selection row and its records.
