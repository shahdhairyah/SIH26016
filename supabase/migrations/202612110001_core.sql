begin;
create extension if not exists postgis with schema extensions;
create table public.projects (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null default auth.uid() references auth.users(id),
 name text not null check(length(name) between 1 and 160), state text not null, district text not null, category text not null,
 area numeric(14,2) not null check(area>0), stage text not null default 'Draft' check(stage in ('Draft','Submitted','Scrutiny','Survey','Approved','Notification','Award','Compensation','Rehabilitation','Possession','Closed')),
 deadline date, created_at timestamptz not null default now()
);
create table public.project_members (
 project_id uuid references public.projects(id) on delete cascade, user_id uuid references auth.users(id) on delete cascade,
 role text not null check(role in ('editor','viewer')), primary key(project_id,user_id)
);
create function public.can_access_project(target uuid, write_access boolean default false) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.projects p where p.id=target and p.owner_id=auth.uid()) or exists(select 1 from public.project_members m where m.project_id=target and m.user_id=auth.uid() and (not write_access or m.role='editor'))
$$;
revoke all on function public.can_access_project(uuid,boolean) from public;
grant execute on function public.can_access_project(uuid,boolean) to authenticated;
create table public.land_parcels (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 survey_no text not null, area numeric(14,2) not null check(area>0), latitude double precision not null check(latitude between -90 and 90), longitude double precision not null check(longitude between -180 and 180),
 status text not null default 'Proposed' check(status in ('Proposed','Verified','Acquired')),
 location extensions.geometry(Point,4326) generated always as (extensions.st_setsrid(extensions.st_makepoint(longitude,latitude),4326)) stored,
 unique(project_id,survey_no)
);
create index parcels_location on public.land_parcels using gist(location);
create table public.case_records (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 kind text not null check(kind in ('Notices','Objections','Awards','Compensation','Rehabilitation','Possession','Inspections','Grievances','Milestones')),
 title text not null check(length(title) between 1 and 160), status text not null default 'Pending' check(status in ('Pending','In review','Completed')),
 amount numeric(16,2) not null default 0 check(amount>=0), notes text not null default '' check(length(notes)<=4000), due_date date
);
create table public.documents (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 name text not null, path text not null unique, created_at timestamptz not null default now()
);
create table public.stage_history (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id),
 actor uuid not null references auth.users(id), old_stage text not null, new_stage text not null, created_at timestamptz not null default now()
);
alter table public.projects enable row level security;
alter table public.project_members enable row level security;
alter table public.land_parcels enable row level security;
alter table public.case_records enable row level security;
alter table public.documents enable row level security;
alter table public.stage_history enable row level security;
create policy projects_read on public.projects for select to authenticated using(public.can_access_project(id));
create policy projects_create on public.projects for insert to authenticated with check(owner_id=auth.uid() and stage='Draft');
create policy membership_read on public.project_members for select to authenticated using(user_id=auth.uid());
create policy parcels_read on public.land_parcels for select to authenticated using(public.can_access_project(project_id));
create policy parcels_insert on public.land_parcels for insert to authenticated with check(public.can_access_project(project_id,true));
create policy records_read on public.case_records for select to authenticated using(public.can_access_project(project_id));
create policy records_insert on public.case_records for insert to authenticated with check(public.can_access_project(project_id,true));
create policy records_update on public.case_records for update to authenticated using(public.can_access_project(project_id,true)) with check(public.can_access_project(project_id,true));
create policy documents_read on public.documents for select to authenticated using(public.can_access_project(project_id));
create policy documents_insert on public.documents for insert to authenticated with check(public.can_access_project(project_id,true) and split_part(path,'/',1)=auth.uid()::text);
create policy history_read on public.stage_history for select to authenticated using(public.can_access_project(project_id));
revoke all on public.projects,public.project_members,public.land_parcels,public.case_records,public.documents,public.stage_history from anon,authenticated;
grant select,insert on public.projects,public.land_parcels,public.case_records,public.documents to authenticated;
grant update(status) on public.case_records to authenticated;
grant select on public.project_members,public.stage_history to authenticated;
create function public.advance_project(target uuid,expected_stage text) returns void language plpgsql security definer set search_path='' as $$
declare current_stage text; next_stage text; chain text[]:=array['Draft','Submitted','Scrutiny','Survey','Approved','Notification','Award','Compensation','Rehabilitation','Possession','Closed'];
begin
 select p.stage into current_stage from public.projects p where p.id=target and p.owner_id=auth.uid() for update;
 if not found then raise exception 'Only the project owner can advance this illustrative workflow'; end if;
 if current_stage is distinct from expected_stage then raise exception 'Stage changed; refresh first'; end if;
 next_stage:=chain[array_position(chain,current_stage)+1];
 if next_stage is null then raise exception 'Project already closed'; end if;
 update public.projects set stage=next_stage where id=target;
 insert into public.stage_history(project_id,actor,old_stage,new_stage) values(target,auth.uid(),current_stage,next_stage);
end $$;
revoke all on function public.advance_project(uuid,text) from public;
grant execute on function public.advance_project(uuid,text) to authenticated;
create index projects_owner on public.projects(owner_id);
create index members_user on public.project_members(user_id);
create index parcels_project on public.land_parcels(project_id);
create index records_project on public.case_records(project_id);
create index docs_project on public.documents(project_id);
create index history_project on public.stage_history(project_id);
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('project-documents','project-documents',false,10485760,array['application/pdf','image/jpeg','image/png']);
create policy upload_own on storage.objects for insert to authenticated with check(bucket_id='project-documents' and (storage.foldername(name))[1]=auth.uid()::text);
create policy read_scoped on storage.objects for select to authenticated using(bucket_id='project-documents' and ((storage.foldername(name))[1]=auth.uid()::text or exists(select 1 from public.documents d where d.path=storage.objects.name and public.can_access_project(d.project_id))));
create policy delete_unlinked_own on storage.objects for delete to authenticated using(bucket_id='project-documents' and (storage.foldername(name))[1]=auth.uid()::text and not exists(select 1 from public.documents d where d.path=storage.objects.name));
commit;
