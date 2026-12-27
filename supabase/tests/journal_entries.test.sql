begin;

select no_plan();

insert into auth.users (id, email) values
    ('00000000-0000-4000-8000-000000000021', 'journal-one@example.test'),
    ('00000000-0000-4000-8000-000000000022', 'journal-two@example.test');

insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience) values
    ('00000000-0000-4000-8000-000000000021', 'chess', true),
    ('00000000-0000-4000-8000-000000000021', 'guitar', false),
    ('00000000-0000-4000-8000-000000000022', 'chess', false);

insert into public.session_progress (user_id, hobby_id, session_id, completion_method) values
    ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-01', 'practice'),
    ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-02', 'practice'),
    ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-03', 'placement'),
    ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-04', 'skip'),
    ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-07', 'practice'),
    ('00000000-0000-4000-8000-000000000022', 'chess', 'chess-session-01', 'practice'),
    ('00000000-0000-4000-8000-000000000022', 'chess', 'chess-session-06', 'practice');

insert into public.journal_entries (user_id, hobby_id, session_id, actual_practice_minutes, difficulty, notes) values
    ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-01', 19, 1, 'Reviewed the board coordinates.'),
    ('00000000-0000-4000-8000-000000000022', 'chess', 'chess-session-01', 30, 3, 'Practiced without a guide.');

insert into public.journal_entries (user_id, hobby_id, session_id, actual_practice_minutes, difficulty)
values ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-02', 1, 5);

select results_eq(
    $$select session_id, actual_practice_minutes, difficulty, notes from public.journal_entries
      where user_id = '00000000-0000-4000-8000-000000000021' order by session_id$$,
    $$values ('chess-session-01', 19, 1, 'Reviewed the board coordinates.'), ('chess-session-02', 1, 5, null)$$,
    'The journal keeps actual minutes, both difficulty boundaries, and optional notes'
);
select is(
    (select recorded_at from public.journal_entries
     where user_id = '00000000-0000-4000-8000-000000000021' and session_id = 'chess-session-01'),
    now(), 'A journal entry records a timestamp by default'
);
select throws_ok(
    $$insert into public.journal_entries (user_id, hobby_id, session_id, actual_practice_minutes, difficulty, recorded_at)
      values ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-07', 15, 3, null)$$,
    '23502', null, 'A journal timestamp cannot be set explicitly to null'
);
select throws_ok(
    $$insert into public.journal_entries (user_id, hobby_id, session_id, actual_practice_minutes, difficulty)
      values ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-01', 20, 2)$$,
    '23505', null, 'A learner cannot log a second entry for the same session'
);

select throws_ok(
    format($$insert into public.journal_entries (user_id, hobby_id, session_id, actual_practice_minutes, difficulty)
      values ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-07', %L, %L)$$, minutes, difficulty),
    '23514', null, description
)
from (values
    (0, 3, 'Actual practice duration cannot be zero'),
    (-1, 3, 'Actual practice duration cannot be negative'),
    (15, 0, 'Difficulty cannot be less than one'),
    (15, 6, 'Difficulty cannot be greater than five')
) as invalid_values(minutes, difficulty, description);

select throws_ok(
    format($$insert into public.journal_entries (user_id, hobby_id, session_id, actual_practice_minutes, difficulty)
      values ('00000000-0000-4000-8000-000000000021', %L, %L, 15, 3)$$, hobby_id, session_id),
    '23503', null, description
)
from (values
    ('chess', 'chess-session-03', 'A session skipped by placement cannot have a journal entry'),
    ('chess', 'chess-session-04', 'A session skipped by a skip assessment cannot have a journal entry'),
    ('chess', 'chess-session-05', 'A session without progress cannot have a journal entry'),
    ('chess', 'chess-session-06', 'Another learner’s practice completion cannot support a journal entry'),
    ('guitar', 'chess-session-01', 'A practice completion in a different hobby cannot support a journal entry'),
    ('chess', 'missing-session', 'A journal entry requires an existing session')
) as invalid_references(hobby_id, session_id, description);

select throws_ok(
    $$update public.session_progress set completion_method = 'skip'
      where user_id = '00000000-0000-4000-8000-000000000021' and hobby_id = 'chess' and session_id = 'chess-session-01'$$,
    '23503', null, 'A practice completion with a journal entry cannot be changed to a skip'
);

select ok(
    (select relrowsecurity from pg_class where oid = 'public.journal_entries'::regclass),
    'Row-level security is enabled for journal entries'
);
select ok(
    not has_table_privilege(
        client.role_name, 'public.journal_entries', 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN'
    )
    and not has_any_column_privilege(client.role_name, 'public.journal_entries', 'SELECT, INSERT, UPDATE, REFERENCES'),
    format('%s has no table or column privileges on journal entries', client.role_name)
)
from (values ('anon'), ('authenticated'), ('service_role')) as client(role_name);

set local role anon;
select throws_ok($$select * from public.journal_entries$$, '42501', null, 'Anonymous clients cannot read journal entries');
select throws_ok(
    $$insert into public.journal_entries (user_id, hobby_id, session_id, actual_practice_minutes, difficulty)
      values ('00000000-0000-4000-8000-000000000021', 'chess', 'chess-session-07', 15, 3)$$,
    '42501', null, 'Anonymous clients cannot write journal entries'
);
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-4000-8000-000000000021","role":"authenticated"}';
select is(auth.uid(), '00000000-0000-4000-8000-000000000021'::uuid, 'The authenticated test client represents a journal owner');
select throws_ok(
    $$select * from public.journal_entries where user_id = auth.uid()$$,
    '42501', null, 'Authenticated clients cannot read their own journal entries before owner policies are added'
);
select throws_ok(
    $$insert into public.journal_entries (user_id, hobby_id, session_id, actual_practice_minutes, difficulty)
      values (auth.uid(), 'chess', 'chess-session-07', 15, 3)$$,
    '42501', null, 'Authenticated clients cannot create their own journal entries before owner policies are added'
);
reset role;

delete from public.session_progress
where user_id = '00000000-0000-4000-8000-000000000021' and hobby_id = 'chess' and session_id = 'chess-session-02';

select results_eq(
    $$select session_id from public.journal_entries where user_id = '00000000-0000-4000-8000-000000000021'$$,
    $$values ('chess-session-01')$$,
    'Deleting session progress removes only the associated journal entry'
);

delete from public.learner_hobbies where user_id = '00000000-0000-4000-8000-000000000021' and hobby_id = 'chess';

select is_empty(
    $$select session_id from public.journal_entries where user_id = '00000000-0000-4000-8000-000000000021'$$,
    'Hard-deleting the hobby selection also removes its journal entries'
);
select results_eq(
    $$select actual_practice_minutes, notes from public.journal_entries
      where user_id = '00000000-0000-4000-8000-000000000022' and session_id = 'chess-session-01'$$,
    $$values (30, 'Practiced without a guide.')$$,
    'Hard-deleting one learner’s selection preserves the other learner’s journal for the same session'
);

select * from finish();
rollback;
