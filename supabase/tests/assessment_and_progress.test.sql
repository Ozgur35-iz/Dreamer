begin;

select no_plan();

insert into auth.users (id, email) values
    ('00000000-0000-4000-8000-000000000011', 'progress-one@example.test'),
    ('00000000-0000-4000-8000-000000000012', 'progress-two@example.test');

insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience) values
    ('00000000-0000-4000-8000-000000000011', 'chess', true),
    ('00000000-0000-4000-8000-000000000011', 'guitar', false),
    ('00000000-0000-4000-8000-000000000012', 'chess', false);

insert into public.curricula (hobby_id, milestone, practice_guidance, equipment_guidance)
values ('guitar', 'Test milestone', 'Test guidance', 'Test equipment');
insert into public.skills (id, hobby_id, title, position)
values ('test-guitar-skill', 'guitar', 'Test skill', 1);
insert into public.assessments (id, skill_id, kind, passing_correct_count)
values ('test-guitar-skip', 'test-guitar-skill', 'skip', 3);
insert into public.practice_sessions (
    id, hobby_id, skill_id, title, position, estimated_minutes, practice_type,
    objective, practice_instructions, completion_confirmation
) values (
    'test-guitar-session', 'guitar', 'test-guitar-skill', 'Test session', 1, 15, 'guided-learning',
    'Test objective', 'Test instructions', 'Test confirmation'
);

insert into public.assessment_attempts (user_id, hobby_id, assessment_id, skill_id, passing_correct_count, score, passed)
select '00000000-0000-4000-8000-000000000011', 'chess', assessment_id, 'chess-skill-01', threshold, score, passed
from (values
    ('chess-placement-01', 4, 0, false),
    ('chess-placement-01', 4, 3, false),
    ('chess-placement-01', 4, 3, false),
    ('chess-placement-01', 4, 4, true),
    ('chess-placement-01', 4, 5, true),
    ('chess-skip-01', 3, 2, false),
    ('chess-skip-01', 3, 3, true)
) as attempts(assessment_id, threshold, score, passed);

insert into public.assessment_attempts (
    user_id, hobby_id, assessment_id, skill_id, passing_correct_count, score, passed, attempted_at
) values
    ('00000000-0000-4000-8000-000000000011', 'guitar', 'test-guitar-skip', 'test-guitar-skill', 3, 3, true, '2026-06-01 14:00:00+00'),
    ('00000000-0000-4000-8000-000000000012', 'chess', 'chess-skip-01', 'chess-skill-01', 3, 2, false, '2026-06-02 14:00:00+00');

select results_eq(
    $$select assessment_id, score, passed from public.assessment_attempts
      where user_id = '00000000-0000-4000-8000-000000000011' and hobby_id = 'chess'
      order by assessment_id, score$$,
    $$values ('chess-placement-01', 0, false), ('chess-placement-01', 3, false), ('chess-placement-01', 3, false),
             ('chess-placement-01', 4, true), ('chess-placement-01', 5, true),
             ('chess-skip-01', 2, false), ('chess-skip-01', 3, true)$$,
    'History preserves both placement and skip boundaries and both copies of a repeated attempt'
);
select is(
    (select count(distinct id) from public.assessment_attempts
     where user_id = '00000000-0000-4000-8000-000000000011' and assessment_id = 'chess-placement-01' and score = 3),
    2::bigint, 'Repeated attempts receive distinct UUIDs'
);
select is(
    (select attempted_at from public.assessment_attempts
     where user_id = '00000000-0000-4000-8000-000000000011' and assessment_id = 'chess-placement-01' and score = 4),
    now(), 'An attempt records a timestamp by default'
);
select is(
    (select attempted_at from public.assessment_attempts
     where user_id = '00000000-0000-4000-8000-000000000011' and assessment_id = 'test-guitar-skip'),
    '2026-06-01 14:00:00+00'::timestamptz, 'An explicit attempt timestamp is preserved'
);

select throws_ok(
    format($$insert into public.assessment_attempts
      (user_id, hobby_id, assessment_id, skill_id, passing_correct_count, score, passed)
      values ('00000000-0000-4000-8000-000000000011', 'chess', %L, 'chess-skill-01', %L, %L, %L)$$,
      assessment_id, threshold, score, passed),
    sqlstate, null, description
)
from (values
    ('chess-placement-01', 4, -1, false, '23514', 'Scores below zero are rejected'),
    ('chess-placement-01', 4, 6, true, '23514', 'Scores above five are rejected'),
    ('chess-placement-01', 4, 3, true, '23514', 'A placement score below the threshold cannot pass'),
    ('chess-placement-01', 4, 4, false, '23514', 'A passing placement score cannot fail'),
    ('chess-skip-01', 3, 2, true, '23514', 'A skip score below the threshold cannot pass'),
    ('chess-skip-01', 3, 3, false, '23514', 'A passing skip score cannot fail'),
    ('chess-placement-01', 3, 3, true, '23503', 'An attempt cannot use a different threshold from its assessment'),
    ('chess-placement-02', 4, 4, true, '23503', 'An assessment must belong to the attempted skill'),
    ('missing-assessment', 4, 4, true, '23503', 'An attempt requires an existing assessment')
) as invalid_attempts(assessment_id, threshold, score, passed, sqlstate, description);

insert into public.skill_completions (user_id, hobby_id, skill_id, completion_method) values
    ('00000000-0000-4000-8000-000000000011', 'chess', 'chess-skill-01', 'placement'),
    ('00000000-0000-4000-8000-000000000011', 'chess', 'chess-skill-02', 'practice'),
    ('00000000-0000-4000-8000-000000000011', 'chess', 'chess-skill-03', 'skip'),
    ('00000000-0000-4000-8000-000000000011', 'guitar', 'test-guitar-skill', 'practice'),
    ('00000000-0000-4000-8000-000000000012', 'chess', 'chess-skill-01', 'practice');

insert into public.session_progress (user_id, hobby_id, session_id, completion_method) values
    ('00000000-0000-4000-8000-000000000011', 'chess', 'chess-session-01', 'placement'),
    ('00000000-0000-4000-8000-000000000011', 'chess', 'chess-session-03', 'practice'),
    ('00000000-0000-4000-8000-000000000011', 'chess', 'chess-session-05', 'skip'),
    ('00000000-0000-4000-8000-000000000011', 'guitar', 'test-guitar-session', 'practice'),
    ('00000000-0000-4000-8000-000000000012', 'chess', 'chess-session-01', 'practice');

select results_eq(
    $$select completion_method from public.skill_completions
      where user_id = '00000000-0000-4000-8000-000000000011' and hobby_id = 'chess' order by skill_id$$,
    $$values ('placement'), ('practice'), ('skip')$$,
    'Skill completions preserve each completion method without requiring an individual attempt'
);
select results_eq(
    $$select completion_method from public.session_progress
      where user_id = '00000000-0000-4000-8000-000000000011' and hobby_id = 'chess' order by session_id$$,
    $$values ('placement'), ('practice'), ('skip')$$,
    'Session progress distinguishes manual completion from skips through either assessment type'
);

select throws_ok(
    format($$insert into public.%I (user_id, hobby_id, %I, completion_method)
      values (%L, %L, %L, %L)$$, table_name, item_column, user_id, hobby_id, item_id, method),
    sqlstate, null, description
)
from (values
    ('skill_completions', 'skill_id', '00000000-0000-4000-8000-000000000011', 'chess', 'chess-skill-01', 'practice', '23505',
     'A different method cannot create a duplicate skill completion'),
    ('session_progress', 'session_id', '00000000-0000-4000-8000-000000000011', 'chess', 'chess-session-01', 'practice', '23505',
     'A different method cannot create duplicate session progress'),
    ('skill_completions', 'skill_id', '00000000-0000-4000-8000-000000000011', 'chess', 'chess-skill-04', 'locked', '23514',
     'A skill completion cannot store a derived state as its method'),
    ('session_progress', 'session_id', '00000000-0000-4000-8000-000000000011', 'chess', 'chess-session-02', 'available', '23514',
     'Session progress cannot store availability as its method'),
    ('skill_completions', 'skill_id', '00000000-0000-4000-8000-000000000011', 'guitar', 'chess-skill-01', 'practice', '23503',
     'A skill completion must match the selected hobby'),
    ('session_progress', 'session_id', '00000000-0000-4000-8000-000000000011', 'guitar', 'chess-session-01', 'practice', '23503',
     'A session progress record must match the selected hobby'),
    ('skill_completions', 'skill_id', '00000000-0000-4000-8000-000000000012', 'guitar', 'test-guitar-skill', 'practice', '23503',
     'A skill completion requires the same learner to have selected the hobby'),
    ('session_progress', 'session_id', '00000000-0000-4000-8000-000000000012', 'guitar', 'test-guitar-session', 'practice', '23503',
     'Session progress requires the same learner to have selected the hobby')
) as invalid_progress(table_name, item_column, user_id, hobby_id, item_id, method, sqlstate, description);

select throws_ok(
    $$insert into public.assessment_attempts (user_id, hobby_id, assessment_id, skill_id, passing_correct_count, score, passed)
      values ('00000000-0000-4000-8000-000000000011', 'guitar', 'chess-skip-01', 'chess-skill-01', 3, 3, true)$$,
    '23503', null, 'An attempted skill must match the selected hobby'
);
select throws_ok(
    $$insert into public.assessment_attempts (user_id, hobby_id, assessment_id, skill_id, passing_correct_count, score, passed)
      values ('00000000-0000-4000-8000-000000000012', 'guitar', 'test-guitar-skip', 'test-guitar-skill', 3, 3, true)$$,
    '23503', null, 'An attempt requires the same learner to have selected the hobby'
);

select ok(
    pg_class.relrowsecurity
    and not has_table_privilege(client.role_name, relation, 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN')
    and not has_any_column_privilege(client.role_name, relation, 'SELECT, INSERT, UPDATE, REFERENCES'),
    format('%s has no access to %s and RLS is enabled', client.role_name, relation)
)
from (values ('public.assessment_attempts'::regclass), ('public.skill_completions'), ('public.session_progress')) as learner_tables(relation)
join pg_class on pg_class.oid = relation
cross join (values ('anon'), ('authenticated'), ('service_role')) as client(role_name);

set local role anon;
select throws_ok(format('select * from public.%I', table_name), '42501', null, format('Anonymous clients cannot read %s', table_name))
from (values ('assessment_attempts'), ('skill_completions'), ('session_progress')) as learner_tables(table_name);
select throws_ok(format('delete from public.%I', table_name), '42501', null, format('Anonymous clients cannot delete from %s', table_name))
from (values ('assessment_attempts'), ('skill_completions'), ('session_progress')) as learner_tables(table_name);
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-4000-8000-000000000011","role":"authenticated"}';
select is(auth.uid(), '00000000-0000-4000-8000-000000000011'::uuid, 'The authenticated test client owns progress records');
select throws_ok(
    format('select * from public.%I where user_id = auth.uid()', table_name),
    '42501', null, format('Authenticated clients cannot read their own %s yet', table_name)
)
from (values ('assessment_attempts'), ('skill_completions'), ('session_progress')) as learner_tables(table_name);
select throws_ok(
    format('delete from public.%I where user_id = auth.uid()', table_name),
    '42501', null, format('Authenticated clients cannot delete their own %s yet', table_name)
)
from (values ('assessment_attempts'), ('skill_completions'), ('session_progress')) as learner_tables(table_name);
reset role;

delete from public.learner_hobbies where user_id = '00000000-0000-4000-8000-000000000011' and hobby_id = 'chess';

select is_empty(
    format($$select * from public.%I where user_id = '00000000-0000-4000-8000-000000000011' and hobby_id = 'chess'$$, table_name),
    format('Hard-deleting a selection removes its %s records', table_name)
)
from (values ('assessment_attempts'), ('skill_completions'), ('session_progress')) as learner_tables(table_name);
select results_eq(
    format($$select user_id, hobby_id from public.%I
      where user_id in ('00000000-0000-4000-8000-000000000011', '00000000-0000-4000-8000-000000000012') order by user_id$$, table_name),
    $$values ('00000000-0000-4000-8000-000000000011'::uuid, 'guitar'), ('00000000-0000-4000-8000-000000000012'::uuid, 'chess')$$,
    format('Hard-deleting a selection preserves %s for other hobbies and learners', table_name)
)
from (values ('assessment_attempts'), ('skill_completions'), ('session_progress')) as learner_tables(table_name);

select * from finish();
rollback;
