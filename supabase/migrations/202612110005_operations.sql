begin;
-- Additive, non-statutory workflow review. Existing project access remains authoritative.
create table public.workflow_reviews(
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id),
 submitted_by uuid not null references auth.users(id), stage text not null, title text not null check(length(title) between 1 and 160),
 evidence_id uuid references public.documents(id), remarks text not null check(length(remarks) between 1 and 2000),
 status text not null default 'Pending' check(status in ('Pending','Approved','Rejected')),
 reviewer uuid references auth.users(id), decision_remarks text, created_at timestamptz not null default now(), decided_at timestamptz
);
create index workflow_reviews_project on public.workflow_reviews(project_id,created_at desc);
alter table public.workflow_reviews enable row level security;
create policy workflow_reviews_read on public.workflow_reviews for select to authenticated using(public.can_access_project(project_id));
revoke all on public.workflow_reviews from anon,authenticated;
grant select on public.workflow_reviews to authenticated;
create function public.submit_workflow_review(target uuid,subject text,evidence uuid,body text) returns uuid language plpgsql security definer set search_path='' as $$
declare st text; new_id uuid;
begin
 select stage into st from public.projects where id=target;
 if not found or not public.can_access_project(target,true) then raise exception 'Project write access required';end if;
 if evidence is not null and not exists(select 1 from public.documents where id=evidence and project_id=target) then raise exception 'Evidence must belong to project';end if;
 insert into public.workflow_reviews(project_id,submitted_by,stage,title,evidence_id,remarks) values(target,auth.uid(),st,subject,evidence,body) returning id into new_id;return new_id;
end $$;
create function public.decide_workflow_review(target uuid,decision text,body text) returns void language plpgsql security definer set search_path='' as $$
declare r public.workflow_reviews;
begin
 select * into r from public.workflow_reviews where id=target for update;
 if not found or r.submitted_by=auth.uid() or not exists(select 1 from public.projects p where p.id=r.project_id and p.owner_id=auth.uid()) then raise exception 'Independent owner review required';end if;
 if r.status<>'Pending' or decision not in ('Approved','Rejected') or length(trim(coalesce(body,''))) not between 1 and 2000 then raise exception 'Invalid decision or remarks';end if;
 update public.workflow_reviews set status=decision,reviewer=auth.uid(),decision_remarks=body,decided_at=now() where id=target;
end $$;
revoke all on function public.submit_workflow_review(uuid,text,uuid,text),public.decide_workflow_review(uuid,text,text) from public;
grant execute on function public.submit_workflow_review(uuid,text,uuid,text),public.decide_workflow_review(uuid,text,text) to authenticated;
create trigger audit_workflow_review after insert or update on public.workflow_reviews for each row execute function public.capture_project_event();
-- Budget allocation is an internal planning value, never a payment instruction.
create table public.project_budgets(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id) unique,
 allocation numeric(20,2) not null check(allocation>=0),remarks text not null check(length(remarks) between 1 and 1000),
 updated_by uuid not null references auth.users(id),updated_at timestamptz not null default now()
);
alter table public.project_budgets enable row level security;
create policy budgets_read on public.project_budgets for select to authenticated using(public.can_access_project(project_id));
revoke all on public.project_budgets from anon,authenticated;
grant select on public.project_budgets to authenticated;
create function public.set_project_budget(target uuid,amount numeric,body text) returns void language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.projects where id=target and owner_id=auth.uid()) then raise exception 'Project owner required';end if;
 insert into public.project_budgets(project_id,allocation,remarks,updated_by) values(target,amount,body,auth.uid())
 on conflict(project_id) do update set allocation=excluded.allocation,remarks=excluded.remarks,updated_by=excluded.updated_by,updated_at=now();
end $$;
revoke all on function public.set_project_budget(uuid,numeric,text) from public;
grant execute on function public.set_project_budget(uuid,numeric,text) to authenticated;
create trigger audit_budget after insert or update on public.project_budgets for each row execute function public.capture_project_event();
-- Version metadata links an existing private uploaded document to a version series.
create table public.evidence_versions(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id),
 document_id uuid not null unique references public.documents(id),series text not null check(length(series) between 1 and 120),
 category text not null check(category in ('Survey','Notice','Award','Finance','Rehabilitation','Other')),
 version integer not null check(version>0),sha256 text not null check(sha256 ~ '^[a-f0-9]{64}$'),
 created_by uuid not null references auth.users(id),created_at timestamptz not null default now(),unique(project_id,series,version)
);
alter table public.evidence_versions enable row level security;
create policy evidence_read on public.evidence_versions for select to authenticated using(public.can_access_project(project_id));
revoke all on public.evidence_versions from anon,authenticated;
grant select on public.evidence_versions to authenticated;
create function public.register_evidence_version(target uuid,series_name text,kind text,digest text) returns void language plpgsql security definer set search_path='' as $$
declare d public.documents; v integer;
begin
 select * into d from public.documents where id=target;
 if not found or not public.can_access_project(d.project_id,true) then raise exception 'Project write access required';end if;
 perform pg_advisory_xact_lock(hashtextextended(d.project_id::text||':'||series_name,0));
 select coalesce(max(version),0)+1 into v from public.evidence_versions where project_id=d.project_id and series=series_name;
 insert into public.evidence_versions(project_id,document_id,series,category,version,sha256,created_by) values(d.project_id,d.id,series_name,kind,v,digest,auth.uid());
end $$;
revoke all on function public.register_evidence_version(uuid,text,text,text) from public;
grant execute on function public.register_evidence_version(uuid,text,text,text) to authenticated;
create trigger audit_evidence after insert on public.evidence_versions for each row execute function public.capture_project_event();
-- Spatial overlap is restricted to accessible projects to avoid leaking hidden parcels.
create function public.find_parcel_overlaps(target uuid) returns table(parcel_id uuid,overlap_ha numeric) language sql stable security definer set search_path='' as $$
 select b.parcel_id,round((extensions.st_area(extensions.st_intersection(a.geom,b.geom)::extensions.geography)/10000)::numeric,4)
 from public.parcel_boundaries a join public.parcel_boundaries b on a.parcel_id<>b.parcel_id and extensions.st_intersects(a.geom,b.geom)
 where a.parcel_id=target and public.can_access_project(a.project_id) and public.can_access_project(b.project_id)
 and extensions.st_area(extensions.st_intersection(a.geom,b.geom)::extensions.geography)>0
 limit 200
$$;
revoke all on function public.find_parcel_overlaps(uuid) from public;
grant execute on function public.find_parcel_overlaps(uuid) to authenticated;
-- In-app notification inbox scoped to the recipient, generated from review decisions.
create table public.inbox_events(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,
 title text not null,body text not null,read_at timestamptz,created_at timestamptz not null default now());
create index inbox_user_time on public.inbox_events(user_id,created_at desc);
alter table public.inbox_events enable row level security;
create policy inbox_read on public.inbox_events for select to authenticated using(user_id=auth.uid());
create policy inbox_update on public.inbox_events for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
revoke all on public.inbox_events from anon,authenticated;
grant select,update(read_at) on public.inbox_events to authenticated;
create function public.notify_workflow_decision() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if old.status is distinct from new.status then
 insert into public.inbox_events(user_id,title,body) values(new.submitted_by,'Workflow review updated','Your review status is now '||new.status||'. Open Workflow reviews for details.');
 end if;return new;
end $$;
revoke all on function public.notify_workflow_decision() from public;
create trigger notify_review after update on public.workflow_reviews for each row execute function public.notify_workflow_decision();
-- Enable Realtime for recipient-only inbox and existing scoped audit events if publication exists.
do $$ begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime') then
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='inbox_events') then alter publication supabase_realtime add table public.inbox_events;end if;
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='audit_events') then alter publication supabase_realtime add table public.audit_events;end if;
 end if;
end $$;
commit;
