alter table public.assessments
    add constraint assessments_attempt_reference_key unique (id, skill_id, passing_correct_count);

create table public.assessment_attempts (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null,
    hobby_id text not null,
    assessment_id text not null,
    skill_id text not null,
    passing_correct_count integer not null,
    score integer not null check (score between 0 and 5),
    passed boolean not null check (passed = (score >= passing_correct_count)),
    attempted_at timestamptz not null default now(),
    foreign key (user_id, hobby_id)
        references public.learner_hobbies (user_id, hobby_id) on delete cascade on update restrict,
    foreign key (hobby_id, skill_id)
        references public.skills (hobby_id, id) on delete restrict on update restrict,
    foreign key (assessment_id, skill_id, passing_correct_count)
        references public.assessments (id, skill_id, passing_correct_count) on delete restrict on update restrict
);

create table public.skill_completions (
    user_id uuid not null,
    hobby_id text not null,
    skill_id text not null,
    completion_method text not null check (completion_method in ('practice', 'placement', 'skip')),
    primary key (user_id, hobby_id, skill_id),
    foreign key (user_id, hobby_id)
        references public.learner_hobbies (user_id, hobby_id) on delete cascade on update restrict,
    foreign key (hobby_id, skill_id)
        references public.skills (hobby_id, id) on delete restrict on update restrict
);

create table public.session_progress (
    user_id uuid not null,
    hobby_id text not null,
    session_id text not null,
    completion_method text not null check (completion_method in ('practice', 'placement', 'skip')),
    primary key (user_id, hobby_id, session_id),
    foreign key (user_id, hobby_id)
        references public.learner_hobbies (user_id, hobby_id) on delete cascade on update restrict,
    foreign key (hobby_id, session_id)
        references public.practice_sessions (hobby_id, id) on delete restrict on update restrict
);

alter table public.assessment_attempts enable row level security;
alter table public.skill_completions enable row level security;
alter table public.session_progress enable row level security;

revoke all on table public.assessment_attempts, public.skill_completions, public.session_progress
from public, anon, authenticated, service_role;
