create table public.learner_hobbies (
    user_id uuid not null references auth.users (id) on delete cascade on update restrict,
    hobby_id text not null references public.hobbies (id) on delete restrict on update restrict,
    has_previous_experience boolean not null,
    available_practice_minutes integer check (available_practice_minutes > 0),
    primary key (user_id, hobby_id)
);

alter table public.learner_hobbies enable row level security;

revoke all on table public.learner_hobbies from public, anon, authenticated, service_role;
