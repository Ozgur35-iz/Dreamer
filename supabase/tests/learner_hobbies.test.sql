begin;

select no_plan();

insert into auth.users (id, email) values
    ('00000000-0000-4000-8000-000000000001', 'learner-one@example.test'),
    ('00000000-0000-4000-8000-000000000002', 'learner-two@example.test');

insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience, available_practice_minutes) values
    ('00000000-0000-4000-8000-000000000001', 'chess', false, 20),
    ('00000000-0000-4000-8000-000000000001', 'drawing', true, 1),
    ('00000000-0000-4000-8000-000000000002', 'chess', true, 45);

insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience) values
    ('00000000-0000-4000-8000-000000000001', 'guitar', false);

select results_eq(
    $$select hobby_id, has_previous_experience, available_practice_minutes
      from public.learner_hobbies where user_id = '00000000-0000-4000-8000-000000000001'
      order by hobby_id$$,
    $$values ('chess', false, 20), ('drawing', true, 1), ('guitar', false, null)$$,
    'One learner can select all three catalog hobbies with independent preferences and unset practice time'
);
select results_eq(
    $$select hobby_id, has_previous_experience, available_practice_minutes
      from public.learner_hobbies where user_id = '00000000-0000-4000-8000-000000000002'$$,
    $$values ('chess', true, 45)$$,
    'Another learner can select the same hobby with different preferences'
);

select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience)
      values ('00000000-0000-4000-8000-000000000001', 'chess', true)$$,
    '23505', null, 'A learner cannot select the same hobby twice'
);
select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience)
      values ('00000000-0000-4000-8000-000000000099', 'chess', false)$$,
    '23503', null, 'The selection must belong to an existing Auth user'
);
select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience)
      values ('00000000-0000-4000-8000-000000000001', 'missing-hobby', false)$$,
    '23503', null, 'The selection must reference an existing catalog hobby'
);
select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience)
      values (null, 'drawing', false)$$,
    '23502', null, 'A selection requires an owner'
);
select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience)
      values ('00000000-0000-4000-8000-000000000002', null, false)$$,
    '23502', null, 'A selection requires a hobby'
);
select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id)
      values ('00000000-0000-4000-8000-000000000002', 'drawing')$$,
    '23502', null, 'A selection requires the learner to indicate previous experience'
);
select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience, available_practice_minutes)
      values ('00000000-0000-4000-8000-000000000002', 'drawing', false, 0)$$,
    '23514', null, 'Available practice time cannot be zero'
);
select throws_ok(
    $$update public.learner_hobbies set available_practice_minutes = -1
      where user_id = '00000000-0000-4000-8000-000000000001' and hobby_id = 'drawing'$$,
    '23514', null, 'Available practice time cannot be changed to a negative value'
);
select throws_ok(
    $$delete from public.hobbies where id = 'drawing'$$,
    '23503', null, 'A referenced hobby cannot be deleted'
);
select throws_ok(
    $$update public.hobbies set id = 'renamed-drawing' where id = 'drawing'$$,
    '23503', null, 'A referenced hobby ID cannot change'
);
select throws_ok(
    $$update auth.users set id = '00000000-0000-4000-8000-000000000099'
      where id = '00000000-0000-4000-8000-000000000001'$$,
    '23503', null, 'A referenced Auth user ID cannot change'
);

select ok(
    (select relrowsecurity from pg_class where oid = 'public.learner_hobbies'::regclass),
    'Row-level security is enabled for learner selections'
);
select ok(
    not has_table_privilege(
        client.role_name, 'public.learner_hobbies', 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN'
    )
    and not has_any_column_privilege(client.role_name, 'public.learner_hobbies', 'SELECT, INSERT, UPDATE, REFERENCES'),
    format('%s has no table or column privileges on learner selections', client.role_name)
)
from (values ('anon'), ('authenticated'), ('service_role')) as client(role_name);

set local role anon;
select throws_ok($$select * from public.learner_hobbies$$, '42501', null, 'Anonymous clients cannot read selections');
select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience)
      values ('00000000-0000-4000-8000-000000000002', 'drawing', true)$$,
    '42501', null, 'Anonymous clients cannot write selections'
);
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-4000-8000-000000000002","role":"authenticated"}';
select is(auth.uid(), '00000000-0000-4000-8000-000000000002'::uuid, 'The authenticated test client represents the second learner');
select throws_ok(
    $$select * from public.learner_hobbies where user_id = auth.uid()$$,
    '42501', null, 'Authenticated clients cannot read even their own selections before owner policies are added'
);
select throws_ok(
    $$insert into public.learner_hobbies (user_id, hobby_id, has_previous_experience)
      values (auth.uid(), 'drawing', true)$$,
    '42501', null, 'Authenticated clients cannot create their own selections before owner policies are added'
);
select throws_ok(
    $$update public.learner_hobbies set available_practice_minutes = 25 where user_id = auth.uid() and hobby_id = 'chess'$$,
    '42501', null, 'Authenticated clients cannot update their own preferences before owner policies are added'
);
select throws_ok(
    $$delete from public.learner_hobbies where user_id = auth.uid() and hobby_id = 'chess'$$,
    '42501', null, 'Authenticated clients cannot delete their own selections before owner policies are added'
);
reset role;

delete from auth.users where id = '00000000-0000-4000-8000-000000000001';

select is_empty(
    $$select hobby_id from public.learner_hobbies where user_id = '00000000-0000-4000-8000-000000000001'$$,
    'Deleting an Auth user removes all of their selections'
);
select results_eq(
    $$select hobby_id, has_previous_experience, available_practice_minutes
      from public.learner_hobbies where user_id = '00000000-0000-4000-8000-000000000002'$$,
    $$values ('chess', true, 45)$$,
    'Deleting an Auth user preserves another learner’s selection and preferences'
);
select ok(exists(select from public.hobbies where id = 'drawing'), 'Deleting an Auth user preserves the catalog hobby');

select * from finish();
rollback;
