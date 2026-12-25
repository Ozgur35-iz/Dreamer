begin;

select no_plan();

select is(
    (select array_agg(id order by position) from public.hobbies),
    array['chess', 'guitar', 'drawing'],
    'The three catalog hobbies are in scope order'
);
select is(
    (select array_agg(hobby_id order by hobby_id) from public.curricula),
    array['chess'],
    'Chess is the only seeded curriculum'
);
select is(
    (select array_agg(id order by position) from public.skills where hobby_id = 'chess'),
    array['chess-skill-01', 'chess-skill-02', 'chess-skill-03', 'chess-skill-04', 'chess-skill-05', 'chess-skill-06'],
    'Chess has six skills in the approved order'
);
select results_eq(
    $$select skill_id, prerequisite_skill_id from public.skill_prerequisites where hobby_id = 'chess' order by skill_id$$,
    $$values ('chess-skill-02', 'chess-skill-01'), ('chess-skill-03', 'chess-skill-02'),
             ('chess-skill-04', 'chess-skill-03'), ('chess-skill-05', 'chess-skill-04'),
             ('chess-skill-06', 'chess-skill-05')$$,
    'Chess has the five approved immediate prerequisites'
);
select results_eq(
    $$select session.id, session.skill_id, session.position, session.estimated_minutes
      from public.practice_sessions as session
      join public.skills as skill on skill.id = session.skill_id
      where skill.hobby_id = 'chess'
      order by skill.position, session.position$$,
    $$values ('chess-session-01', 'chess-skill-01', 1, 15), ('chess-session-02', 'chess-skill-01', 2, 25),
             ('chess-session-03', 'chess-skill-02', 1, 20), ('chess-session-04', 'chess-skill-02', 2, 25),
             ('chess-session-05', 'chess-skill-03', 1, 25), ('chess-session-06', 'chess-skill-03', 2, 25),
             ('chess-session-07', 'chess-skill-04', 1, 20), ('chess-session-08', 'chess-skill-04', 2, 40),
             ('chess-session-09', 'chess-skill-05', 1, 30), ('chess-session-10', 'chess-skill-05', 2, 30),
             ('chess-session-11', 'chess-skill-06', 1, 40), ('chess-session-12', 'chess-skill-06', 2, 25)$$,
    'The 12 Chess sessions match the approved skill, order, and duration'
);
select is(
    (select sum(estimated_minutes) from public.practice_sessions),
    320::bigint,
    'Chess has 320 estimated practice minutes'
);
select ok(
    (select strpos(practice_instructions, 'a1' || chr(8211) || 'h1') > 0
     from public.practice_sessions where id = 'chess-session-01'),
    'Session 01 preserves the en dash in the board coordinates'
);
select is((select count(*) from public.resources where is_free), 12::bigint, 'All 12 distinct Chess resources are free');
select is((select count(*) from public.session_resources), 17::bigint, 'There are 17 session resource links');
select results_eq(
    $$select session.id, count(resource.resource_id)
      from public.practice_sessions as session
      left join public.session_resources as resource on resource.session_id = session.id
      group by session.id order by session.id$$,
    $$values ('chess-session-01', 2::bigint), ('chess-session-02', 1::bigint),
             ('chess-session-03', 2::bigint), ('chess-session-04', 1::bigint),
             ('chess-session-05', 1::bigint), ('chess-session-06', 1::bigint),
             ('chess-session-07', 1::bigint), ('chess-session-08', 2::bigint),
             ('chess-session-09', 1::bigint), ('chess-session-10', 2::bigint),
             ('chess-session-11', 2::bigint), ('chess-session-12', 1::bigint)$$,
    'Every session has its approved number of resource links'
);
select results_eq(
    $$select purpose, array_agg(id order by position) from public.equipment_options
      where hobby_id = 'chess' group by purpose order by purpose$$,
    $$values ('play', array['chess-physical-board', 'chess-free-online-platform']),
             ('replay', array['chess-paper-move-list', 'chess-platform-move-history'])$$,
    'Chess includes physical and digital alternatives for play and replay'
);
select is_empty(
    $$select id from public.equipment_options where recommendation_category is not null$$,
    'The approved Chess equipment alternatives have no purchase recommendation category'
);
select results_eq(
    $$select requirement.session_id, requirement.id, requirement.position,
             array_agg(alternative.equipment_option_id order by alternative.position)
      from public.session_equipment_requirements as requirement
      left join public.session_equipment_alternatives as alternative
        on alternative.hobby_id = requirement.hobby_id and alternative.requirement_id = requirement.id
      where requirement.hobby_id = 'chess'
      group by requirement.id order by requirement.session_id, requirement.position$$,
    $$values ('chess-session-08', 'chess-session-08-play', 1,
              array['chess-physical-board', 'chess-free-online-platform']),
             ('chess-session-11', 'chess-session-11-play', 1,
              array['chess-physical-board', 'chess-free-online-platform']),
             ('chess-session-11', 'chess-session-11-replay', 2,
              array['chess-platform-move-history', 'chess-paper-move-list']),
             ('chess-session-12', 'chess-session-12-replay', 1,
              array['chess-paper-move-list', 'chess-platform-move-history'])$$,
    'Session equipment requirements reuse the approved play and replay alternatives in order'
);
select results_eq(
    $$select kind, skill_id, passing_correct_count from public.assessments order by kind, skill_id$$,
    $$values ('placement', 'chess-skill-01', 4), ('placement', 'chess-skill-02', 4),
             ('placement', 'chess-skill-03', 4), ('skip', 'chess-skill-01', 3), ('skip', 'chess-skill-02', 3),
             ('skip', 'chess-skill-03', 3), ('skip', 'chess-skill-04', 3), ('skip', 'chess-skill-05', 3)$$,
    'Three placement and five skip assessments match the approved skills and thresholds'
);
select is((select count(*) from public.assessment_questions), 40::bigint, 'There are 40 assessment questions');
select is_empty(
    $$select assessment.id from public.assessments as assessment
      left join public.assessment_questions as question on question.assessment_id = assessment.id
      group by assessment.id
      having array_agg(question.position order by question.position) <> array[1, 2, 3, 4, 5]$$,
    'Each assessment has five ordered questions'
);
select is_empty(
    $$select question.id from public.assessment_questions as question
      left join public.assessment_options as option on option.question_id = question.id
      group by question.id
      having array_agg(option.position order by option.position) <> array[1, 2, 3, 4]$$,
    'Each question has four ordered options'
);
select is(
    (select count(*) from curriculum_private.assessment_answer_keys),
    40::bigint,
    'A privileged connection can read all 40 keys from the private seed'
);
select is_empty(
    $$select question.id from public.assessment_questions as question
      left join curriculum_private.assessment_answer_keys as answer on answer.question_id = question.id
      where answer.question_id is null or btrim(answer.explanation) = ''$$,
    'Each question has a private key with an explanation'
);

select throws_ok(
    $$insert into public.skill_prerequisites values ('chess', 'chess-skill-02', 'chess-skill-01')$$,
    '23505', null, 'Duplicate prerequisites are rejected'
);
select throws_ok(
    $$insert into public.skill_prerequisites values ('chess', 'chess-skill-01', 'chess-skill-01')$$,
    '23514', null, 'Self-referencing prerequisites are rejected'
);
select throws_ok(
    $$insert into public.skill_prerequisites values ('chess', 'chess-skill-03', 'missing-skill')$$,
    '23503', null, 'Unknown prerequisite skills are rejected'
);

insert into public.curricula (hobby_id, milestone, practice_guidance, equipment_guidance)
values ('guitar', 'Test milestone', 'Test guidance', 'Test equipment');
insert into public.skills (id, hobby_id, title, position)
values ('test-guitar-skill', 'guitar', 'Test skill', 1);
insert into public.equipment_options (id, hobby_id, purpose, description, recommendation_category, position)
values ('test-guitar-budget', 'guitar', 'play', 'Test budget option', 'budget-friendly', 1),
       ('test-guitar-value', 'guitar', 'play', 'Test best-value option', 'best-value', 2);

select throws_ok(
    $$insert into public.skill_prerequisites values ('chess', 'chess-skill-03', 'test-guitar-skill')$$,
    '23503', null, 'An existing prerequisite from another curriculum is rejected'
);
select throws_ok(
    $$insert into public.skill_prerequisites values ('guitar', 'chess-skill-03', 'test-guitar-skill')$$,
    '23503', null, 'Changing the curriculum cannot attach a prerequisite to a skill in another curriculum'
);
select throws_ok(
    $$insert into public.session_resources values ('chess-session-02', 'missing-resource', 2)$$,
    '23503', null, 'Unknown resource IDs are rejected'
);
select throws_ok(
    $$update public.practice_sessions set hobby_id = 'guitar' where id = 'chess-session-02'$$,
    '23503', null, 'A session must share its skill curriculum'
);
select throws_ok(
    $$insert into public.session_equipment_requirements (id, hobby_id, session_id, description, position)
      values ('test-requirement', 'guitar', 'chess-session-02', 'Test equipment', 1)$$,
    '23503', null, 'A requirement cannot refer to a session in another curriculum'
);
select throws_ok(
    $$insert into public.session_equipment_alternatives
      values ('chess', 'chess-session-08-play', 'test-guitar-budget', 3)$$,
    '23503', null, 'An alternative cannot refer to equipment in another curriculum'
);
select throws_ok(
    $$insert into public.session_equipment_alternatives
      values ('guitar', 'chess-session-08-play', 'test-guitar-value', 3)$$,
    '23503', null, 'Switching the curriculum cannot attach equipment to another curriculum requirement'
);
select throws_ok(
    $$insert into public.session_equipment_alternatives
      values ('chess', 'chess-session-08-play', 'chess-physical-board', 3)$$,
    '23505', null, 'An equipment option can appear only once per requirement'
);
select throws_ok(
    $$update public.session_equipment_requirements set position = 1 where id = 'chess-session-11-replay'$$,
    '23505', null, 'Requirements under one session cannot share a position'
);
select throws_ok(
    $$update public.session_equipment_alternatives set position = 1
      where requirement_id = 'chess-session-08-play' and equipment_option_id = 'chess-free-online-platform'$$,
    '23505', null, 'Alternatives under one requirement cannot share a position'
);
select throws_ok(
    $$update public.equipment_options set recommendation_category = 'premium' where id = 'test-guitar-budget'$$,
    '23514', null, 'Unsupported equipment recommendation categories are rejected'
);
select throws_ok(
    format('update public.assessments set passing_correct_count = %s where id = %L', invalid_score, id),
    '23514', null, format('%s rejects a passing score of %s', id, invalid_score)
)
from (values ('chess-placement-01', 3), ('chess-placement-01', 5),
             ('chess-skip-01', 2), ('chess-skip-01', 4)) as cases(id, invalid_score);
select throws_ok(
    $$update public.skills set position = 1 where id = 'chess-skill-02'$$,
    '23505', null, 'Skills in one curriculum cannot share a position'
);
select throws_ok(
    $$update public.practice_sessions set position = 1 where id = 'chess-session-02'$$,
    '23505', null, 'Sessions under one skill cannot share a position'
);
select throws_ok(
    $$update public.session_resources set position = 1 where session_id = 'chess-session-01' and position = 2$$,
    '23505', null, 'Resources under one session cannot share a position'
);
select throws_ok(
    $$update public.equipment_options set position = 1 where id = 'chess-free-online-platform'$$,
    '23505', null, 'Equipment options for the same purpose cannot share a position'
);
select throws_ok(
    $$update public.assessment_questions set position = 1 where id = 'chess-p02'$$,
    '23505', null, 'Questions under one assessment cannot share a position'
);
select throws_ok(
    $$update public.assessment_options set position = 1 where question_id = 'chess-p01' and position = 2$$,
    '23505', null, 'Options under one question cannot share a position'
);
select throws_ok(
    format('update public.%I set position = %s', table_name, invalid_position),
    '23514', null, format('%s rejects position %s', table_name, invalid_position)
)
from (values ('hobbies'), ('skills'), ('practice_sessions'), ('session_resources'), ('equipment_options'),
             ('session_equipment_requirements'), ('session_equipment_alternatives'),
             ('assessment_questions'), ('assessment_options')) as ordered_tables(table_name)
cross join (values (0), (-1)) as positions(invalid_position);
select throws_ok(
    $$update public.practice_sessions set estimated_minutes = 0 where id = 'chess-session-01'$$,
    '23514', null, 'Zero session durations are rejected'
);
select throws_ok(
    $$update public.practice_sessions set estimated_minutes = -1 where id = 'chess-session-01'$$,
    '23514', null, 'Negative session durations are rejected'
);
select throws_ok(
    $$update curriculum_private.assessment_answer_keys
      set correct_option_id = 'chess-p02-a' where question_id = 'chess-p01'$$,
    '23503', null, 'An existing option from another question cannot be used as a key'
);
select throws_ok(
    $$delete from public.hobbies where id = 'chess'$$,
    '23503', null, 'Deleting a hobby with a curriculum is restricted'
);
select throws_ok(
    $$delete from public.curricula where hobby_id = 'chess'$$,
    '23503', null, 'Deleting a curriculum with skills is restricted'
);
select throws_ok(
    $$delete from public.practice_sessions where id = 'chess-session-01'$$,
    '23503', null, 'Deleting a session with resource links is restricted'
);
select throws_ok(
    $$delete from public.assessment_options as option
      using curriculum_private.assessment_answer_keys as answer
      where option.question_id = answer.question_id and option.id = answer.correct_option_id
        and option.question_id = 'chess-p01'$$,
    '23503', null, 'Deleting an option referenced by an answer key is restricted'
);
select throws_ok(
    format('update public.%I set id = %L where id = %L', table_name, 'renamed-' || content_id, content_id),
    '23503', null, format('Updating referenced content ID %s is restricted', content_id)
)
from (values ('hobbies', 'chess'), ('skills', 'chess-skill-01'), ('practice_sessions', 'chess-session-08'),
             ('equipment_options', 'chess-physical-board'), ('session_equipment_requirements', 'chess-session-08-play'),
             ('assessments', 'chess-placement-01'), ('assessment_questions', 'chess-p01')) as referenced(table_name, content_id);
select throws_ok(
    $$update public.assessment_options as option set id = 'renamed-option'
      from curriculum_private.assessment_answer_keys as answer
      where option.question_id = answer.question_id and option.id = answer.correct_option_id
        and option.question_id = 'chess-p01'$$,
    '23503', null, 'Updating an option ID referenced by an answer key is restricted'
);

with curriculum_tables(relation) as (
    select unnest(array[
        'public.hobbies', 'public.curricula', 'public.skills', 'public.skill_prerequisites',
        'public.practice_sessions', 'public.resources', 'public.session_resources', 'public.equipment_options',
        'public.session_equipment_requirements', 'public.session_equipment_alternatives',
        'public.assessments', 'public.assessment_questions', 'public.assessment_options',
        'curriculum_private.assessment_answer_keys'
    ]::regclass[])
)
select ok(
    pg_class.relrowsecurity
    and not has_table_privilege(client.role_name, relation, 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER')
    and not has_any_column_privilege(client.role_name, relation, 'SELECT, INSERT, UPDATE, REFERENCES'),
    format('%s has no access to %s and RLS is enabled', client.role_name, relation)
)
from curriculum_tables
join pg_class on pg_class.oid = relation
cross join (values ('anon'), ('authenticated')) as client(role_name);

set local role anon;
select throws_ok($$select * from public.hobbies$$, '42501', null, 'An anonymous client cannot read the catalog');
select throws_ok(
    $$select * from curriculum_private.assessment_answer_keys$$,
    '42501', null, 'An anonymous client cannot read answer keys'
);
set local role authenticated;
select throws_ok(
    $$select * from public.assessment_options$$,
    '42501', null, 'An authenticated client cannot read curriculum options'
);
select throws_ok(
    $$select * from curriculum_private.assessment_answer_keys$$,
    '42501', null, 'An authenticated client cannot read answer keys'
);
reset role;

select * from finish();
rollback;
