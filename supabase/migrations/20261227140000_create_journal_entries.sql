alter table public.session_progress
    add constraint session_progress_journal_reference_key unique (user_id, hobby_id, session_id, completion_method);

create table public.journal_entries (
    user_id uuid not null,
    hobby_id text not null,
    session_id text not null,
    completion_method text generated always as ('practice'::text) stored not null,
    actual_practice_minutes integer not null check (actual_practice_minutes > 0),
    difficulty integer not null check (difficulty between 1 and 5),
    notes text,
    recorded_at timestamptz not null default now(),
    primary key (user_id, hobby_id, session_id),
    foreign key (user_id, hobby_id, session_id, completion_method)
        references public.session_progress (user_id, hobby_id, session_id, completion_method)
        on delete cascade on update restrict
);

alter table public.journal_entries enable row level security;

revoke all on table public.journal_entries from public, anon, authenticated, service_role;
