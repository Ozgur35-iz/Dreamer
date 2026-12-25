create schema curriculum_private;

create table public.hobbies (
    id text primary key,
    name text not null,
    milestone text not null,
    position integer not null unique check (position > 0)
);

create table public.curricula (
    hobby_id text primary key references public.hobbies (id) on delete restrict on update restrict,
    milestone text not null,
    practice_guidance text not null,
    equipment_guidance text not null
);

create table public.skills (
    id text primary key,
    hobby_id text not null references public.curricula (hobby_id) on delete restrict on update restrict,
    title text not null,
    position integer not null check (position > 0),
    unique (hobby_id, position),
    unique (hobby_id, id)
);

create table public.skill_prerequisites (
    hobby_id text not null,
    skill_id text not null,
    prerequisite_skill_id text not null,
    primary key (hobby_id, skill_id, prerequisite_skill_id),
    constraint skill_prerequisites_no_self_reference check (skill_id <> prerequisite_skill_id),
    constraint skill_prerequisites_skill_fk
        foreign key (hobby_id, skill_id) references public.skills (hobby_id, id) on delete restrict on update restrict,
    constraint skill_prerequisites_prerequisite_fk
        foreign key (hobby_id, prerequisite_skill_id) references public.skills (hobby_id, id) on delete restrict on update restrict
);

create table public.practice_sessions (
    id text primary key,
    hobby_id text not null,
    skill_id text not null,
    title text not null,
    position integer not null check (position > 0),
    estimated_minutes integer not null constraint practice_sessions_positive_duration check (estimated_minutes > 0),
    practice_type text not null check (practice_type in ('guided-learning', 'structured-practice', 'independent-practice', 'review')),
    objective text not null,
    practice_instructions text not null,
    completion_confirmation text not null,
    unique (skill_id, position),
    unique (hobby_id, id),
    foreign key (hobby_id, skill_id)
        references public.skills (hobby_id, id) on delete restrict on update restrict
);

create table public.resources (
    id text primary key,
    title text not null,
    url text not null unique,
    resource_type text not null check (resource_type in ('video', 'article-guide', 'interactive-lesson', 'practice-exercise')),
    is_free boolean not null
);

create table public.session_resources (
    session_id text not null references public.practice_sessions (id) on delete restrict on update restrict,
    resource_id text not null references public.resources (id) on delete restrict on update restrict,
    position integer not null check (position > 0),
    primary key (session_id, resource_id),
    unique (session_id, position)
);

create table public.equipment_options (
    id text primary key,
    hobby_id text not null references public.curricula (hobby_id) on delete restrict on update restrict,
    purpose text not null,
    description text not null,
    recommendation_category text check (recommendation_category in ('budget-friendly', 'best-value')),
    position integer not null check (position > 0),
    unique (hobby_id, purpose, position),
    unique (hobby_id, id)
);

create table public.session_equipment_requirements (
    id text primary key,
    hobby_id text not null,
    session_id text not null,
    description text not null,
    position integer not null check (position > 0),
    unique (session_id, position),
    unique (hobby_id, id),
    foreign key (hobby_id, session_id)
        references public.practice_sessions (hobby_id, id) on delete restrict on update restrict
);

create table public.session_equipment_alternatives (
    hobby_id text not null,
    requirement_id text not null,
    equipment_option_id text not null,
    position integer not null check (position > 0),
    primary key (hobby_id, requirement_id, equipment_option_id),
    unique (requirement_id, position),
    foreign key (hobby_id, requirement_id)
        references public.session_equipment_requirements (hobby_id, id) on delete restrict on update restrict,
    foreign key (hobby_id, equipment_option_id)
        references public.equipment_options (hobby_id, id) on delete restrict on update restrict
);

create table public.assessments (
    id text primary key,
    skill_id text not null references public.skills (id) on delete restrict on update restrict,
    kind text not null check (kind in ('placement', 'skip')),
    passing_correct_count integer not null,
    constraint assessments_passing_score_check check (
        (kind = 'placement' and passing_correct_count = 4)
        or (kind = 'skip' and passing_correct_count = 3)
    ),
    unique (skill_id, kind)
);

create table public.assessment_questions (
    id text primary key,
    assessment_id text not null references public.assessments (id) on delete restrict on update restrict,
    position integer not null check (position > 0),
    prompt text not null,
    unique (assessment_id, position)
);

create table public.assessment_options (
    question_id text not null references public.assessment_questions (id) on delete restrict on update restrict,
    id text not null,
    position integer not null check (position > 0),
    option_text text not null,
    primary key (question_id, id),
    unique (question_id, position)
);

create table curriculum_private.assessment_answer_keys (
    question_id text primary key,
    correct_option_id text not null,
    explanation text not null,
    constraint assessment_answer_keys_question_option_fk
        foreign key (question_id, correct_option_id)
        references public.assessment_options (question_id, id) on delete restrict on update restrict
);

alter table public.hobbies enable row level security;
alter table public.curricula enable row level security;
alter table public.skills enable row level security;
alter table public.skill_prerequisites enable row level security;
alter table public.practice_sessions enable row level security;
alter table public.resources enable row level security;
alter table public.session_resources enable row level security;
alter table public.equipment_options enable row level security;
alter table public.session_equipment_requirements enable row level security;
alter table public.session_equipment_alternatives enable row level security;
alter table public.assessments enable row level security;
alter table public.assessment_questions enable row level security;
alter table public.assessment_options enable row level security;
alter table curriculum_private.assessment_answer_keys enable row level security;

revoke all on table
    public.hobbies, public.curricula, public.skills, public.skill_prerequisites,
    public.practice_sessions, public.resources, public.session_resources, public.equipment_options,
    public.session_equipment_requirements, public.session_equipment_alternatives,
    public.assessments, public.assessment_questions, public.assessment_options
from public, anon, authenticated, service_role;

revoke all on schema curriculum_private from public, anon, authenticated, service_role;
revoke all on table curriculum_private.assessment_answer_keys from public, anon, authenticated, service_role;
