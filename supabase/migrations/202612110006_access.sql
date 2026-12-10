begin;
create table public.workspace_accounts(
 user_id uuid primary key references auth.users(id) on delete cascade,
 role text not null check(role in ('national_admin','ministry_officer','state_admin','district_collector','land_acquisition_officer','finance_officer','field_survey_officer','rehabilitation_officer','citizen','auditor')),
 approved boolean not null default false,updated_at timestamptz not null default now()
);
alter table public.workspace_accounts enable row level security;
create policy workspace_account_self on public.workspace_accounts for select to authenticated using(user_id=auth.uid());
revoke all on public.workspace_accounts from anon,authenticated;
grant select on public.workspace_accounts to authenticated;
-- Preserve existing owners. Role labels never automatically grant jurisdiction or write access.
insert into public.workspace_accounts(user_id,role,approved) select distinct owner_id,'land_acquisition_officer',true from public.projects on conflict do nothing;
create function public.can_create_project() returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.workspace_accounts where user_id=auth.uid() and approved and role in ('national_admin','ministry_officer','state_admin','district_collector','land_acquisition_officer'))
$$;
revoke all on function public.can_create_project() from public;
grant execute on function public.can_create_project() to authenticated;
drop policy projects_create on public.projects;
create policy projects_create on public.projects for insert to authenticated with check(owner_id=auth.uid() and stage='Draft' and public.can_create_project());
-- Expand request types without implying official appointment or compensation approval.
alter table public.citizen_requests drop constraint citizen_requests_kind_check;
alter table public.citizen_requests add constraint citizen_requests_kind_check check(kind in ('Landowner verification','Application tracking','Grievance','Objection','Appointment request','Compensation status'));
create index if not exists citizen_reference_idx on public.citizen_requests(citizen_id,reference);
-- Integration contracts have explicit sandbox status and no credentials in user-readable data.
create table public.integration_catalog(
 key text primary key, label text not null, version text not null default 'v1',mode text not null check(mode in ('sandbox','disabled'))
);
insert into public.integration_catalog(key,label,mode) values('land-records','Land records','sandbox'),('cadastral','Cadastral registry','sandbox'),('financial','Financial reconciliation','sandbox'),('digilocker','DigiLocker','disabled'),('government-gis','Government GIS','disabled');
alter table public.integration_catalog enable row level security;
create policy catalog_read on public.integration_catalog for select to authenticated using(true);
revoke all on public.integration_catalog from anon,authenticated;
grant select on public.integration_catalog to authenticated;
commit;
