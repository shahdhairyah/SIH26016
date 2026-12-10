begin;
-- 003: additive governance and service workflows. Run after 001 and 002.
create table public.governance_assignments(
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 level text not null check(level in ('national','state','district','ministry')),
 state text, district text, ministry_category text,
 check((level='national' and state is null and district is null and ministry_category is null)
 or (level='state' and state is not null and district is null and ministry_category is null)
 or (level='district' and state is not null and district is not null and ministry_category is null)
 or (level='ministry' and ministry_category is not null and state is null and district is null))
);
create index governance_user_idx on public.governance_assignments(user_id);
alter table public.governance_assignments enable row level security;
create policy governance_self on public.governance_assignments for select to authenticated using(user_id=auth.uid());
revoke all on public.governance_assignments from anon,authenticated;
grant select on public.governance_assignments to authenticated;
-- Government scope is read-only, explicitly provisioned by a trusted database operator.
create or replace function public.can_access_project(target uuid,write_access boolean default false)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.projects p where p.id=target and p.owner_id=auth.uid())
 or exists(select 1 from public.project_members m where m.project_id=target and m.user_id=auth.uid() and (not write_access or m.role='editor'))
 or (not write_access and exists(select 1 from public.projects p join public.governance_assignments g on g.user_id=auth.uid()
 where p.id=target and (g.level='national' or (g.level='state' and lower(g.state)=lower(p.state))
 or (g.level='district' and lower(g.state)=lower(p.state) and lower(g.district)=lower(p.district))
 or (g.level='ministry' and lower(g.ministry_category)=lower(p.category)))))
$$;
-- Citizens use a separate register; they do not acquire project-wide access.
create table public.citizen_requests(
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id),
 citizen_id uuid not null default auth.uid() references auth.users(id), kind text not null check(kind in ('Landowner verification','Application tracking','Grievance')),
 reference text not null check(length(reference) between 1 and 120), description text not null check(length(description) between 1 and 2000),
 status text not null default 'Submitted' check(status in ('Submitted','Under review','Verified','Resolved','Rejected')),
 response text not null default '' check(length(response)<=2000), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index citizen_user_idx on public.citizen_requests(citizen_id);
create index citizen_project_idx on public.citizen_requests(project_id);
alter table public.citizen_requests enable row level security;
create policy citizen_read on public.citizen_requests for select to authenticated using(citizen_id=auth.uid() or public.can_access_project(project_id));
revoke all on public.citizen_requests from anon,authenticated;
grant select on public.citizen_requests to authenticated;
create function public.submit_citizen_request(target uuid,request_kind text,ref text,body text) returns uuid
language plpgsql security definer set search_path='' as $$
declare new_id uuid;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if (select count(*) from public.citizen_requests where citizen_id=auth.uid() and created_at>now()-interval '1 day')>=10 then raise exception 'Daily request limit reached'; end if;
 insert into public.citizen_requests(project_id,citizen_id,kind,reference,description) values(target,auth.uid(),request_kind,ref,body) returning id into new_id;
 return new_id;
end $$;
create function public.review_citizen_request(target uuid,next_status text,reply text) returns void
language plpgsql security definer set search_path='' as $$
declare r public.citizen_requests;
begin
 select * into r from public.citizen_requests where id=target for update;
 if not found or not public.can_access_project(r.project_id,true) or r.citizen_id=auth.uid() then raise exception 'Independent reviewer access required'; end if;
 if r.status not in ('Submitted','Under review') or next_status not in ('Under review','Verified','Resolved','Rejected') or (next_status='Verified' and r.kind<>'Landowner verification') then raise exception 'Invalid status transition'; end if;
 update public.citizen_requests set status=next_status,response=reply,updated_at=now() where id=target;
end $$;
revoke all on function public.submit_citizen_request(uuid,text,text,text),public.review_citizen_request(uuid,text,text) from public;
grant execute on function public.submit_citizen_request(uuid,text,text,text),public.review_citizen_request(uuid,text,text) to authenticated;
-- Illustrative finance estimates; no payment initiation and no statutory formula implied.
create table public.finance_estimates(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id),
 parcel_id uuid not null references public.land_parcels(id), created_by uuid not null references auth.users(id),
 area_ha numeric(14,4) not null check(area_ha>0), rate_per_ha numeric(16,2) not null check(rate_per_ha>=0),
 multiplier numeric(8,4) not null check(multiplier between 0 and 100), additions numeric(16,2) not null check(additions>=0),
 total numeric(24,2) generated always as (round(area_ha*rate_per_ha*multiplier+additions,2)) stored,
 status text not null default 'Submitted' check(status in ('Submitted','Approved','Rejected','Reconciled')),
 approved_by uuid references auth.users(id), reconciliation_ref text, created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
create index finance_project_idx on public.finance_estimates(project_id);
alter table public.finance_estimates enable row level security;
create policy finance_read on public.finance_estimates for select to authenticated using(public.can_access_project(project_id));
revoke all on public.finance_estimates from anon,authenticated;
grant select on public.finance_estimates to authenticated;
create function public.submit_finance_estimate(target uuid,rate numeric,factor numeric,extra numeric) returns uuid
language plpgsql security definer set search_path='' as $$
declare p public.land_parcels; new_id uuid;
begin
 select * into p from public.land_parcels where id=target;
 if not found or not public.can_access_project(p.project_id,true) then raise exception 'Project write access required'; end if;
 insert into public.finance_estimates(project_id,parcel_id,created_by,area_ha,rate_per_ha,multiplier,additions) values(p.project_id,p.id,auth.uid(),p.area,rate,factor,extra) returning id into new_id;
 return new_id;
end $$;
create function public.review_finance_estimate(target uuid,decision text,recon text default null) returns void
language plpgsql security definer set search_path='' as $$
declare r public.finance_estimates;
begin
 select * into r from public.finance_estimates where id=target for update;
 if not found or not exists(select 1 from public.projects p where p.id=r.project_id and p.owner_id=auth.uid()) or r.created_by=auth.uid() then raise exception 'Independent project owner approval required'; end if;
 if r.status='Submitted' and decision in ('Approved','Rejected') then
 update public.finance_estimates set status=decision,approved_by=auth.uid(),updated_at=now() where id=target;
 elsif r.status='Approved' and decision='Reconciled' and length(trim(coalesce(recon,''))) between 1 and 160 then
 update public.finance_estimates set status=decision,reconciliation_ref=trim(recon),updated_at=now() where id=target;
 else raise exception 'Invalid finance transition'; end if;
end $$;
revoke all on function public.submit_finance_estimate(uuid,numeric,numeric,numeric),public.review_finance_estimate(uuid,text,text) from public;
grant execute on function public.submit_finance_estimate(uuid,numeric,numeric,numeric),public.review_finance_estimate(uuid,text,text) to authenticated;
create table public.field_surveys(
 id uuid primary key, project_id uuid not null references public.projects(id), parcel_id uuid not null references public.land_parcels(id),
 created_by uuid not null references auth.users(id), latitude double precision not null check(latitude between -90 and 90),longitude double precision not null check(longitude between -180 and 180),
 accuracy_m numeric check(accuracy_m>=0), observation text not null check(length(observation) between 1 and 1000), captured_at timestamptz not null, synced_at timestamptz not null default now()
);
create index field_project_idx on public.field_surveys(project_id);
alter table public.field_surveys enable row level security;
create policy field_read on public.field_surveys for select to authenticated using(public.can_access_project(project_id));
revoke all on public.field_surveys from anon,authenticated;
grant select on public.field_surveys to authenticated;
create function public.sync_field_survey(survey_id uuid,target uuid,lat double precision,lng double precision,accuracy numeric,notes text,captured timestamptz) returns void
language plpgsql security definer set search_path='' as $$
declare pid uuid;
begin
 select project_id into pid from public.land_parcels where id=target;
 if pid is null or not public.can_access_project(pid,true) then raise exception 'Project write access required'; end if;
 if captured>now()+interval '10 minutes' then raise exception 'Invalid capture timestamp'; end if;
 insert into public.field_surveys(id,project_id,parcel_id,created_by,latitude,longitude,accuracy_m,observation,captured_at)
 values(survey_id,pid,target,auth.uid(),lat,lng,accuracy,notes,captured) on conflict(id) do nothing;
 if not exists(select 1 from public.field_surveys where id=survey_id and created_by=auth.uid() and parcel_id=target and project_id=pid) then raise exception 'Survey identifier conflict'; end if;
end $$;
revoke all on function public.sync_field_survey(uuid,uuid,double precision,double precision,numeric,text,timestamptz) from public;
grant execute on function public.sync_field_survey(uuid,uuid,double precision,double precision,numeric,text,timestamptz) to authenticated;
-- Notification opt-in and deduplicated deadline queue; delivery worker is separate.
create table public.notification_preferences(
 user_id uuid primary key references auth.users(id) on delete cascade, email_enabled boolean not null default false,
 sms_enabled boolean not null default false, phone text check(phone is null or phone ~ '^\+[1-9][0-9]{7,14}$')
);
alter table public.notification_preferences enable row level security;
create policy prefs_read on public.notification_preferences for select to authenticated using(user_id=auth.uid());
create policy prefs_write on public.notification_preferences for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
revoke all on public.notification_preferences from anon,authenticated;
grant select,insert,update on public.notification_preferences to authenticated;
create table public.notification_outbox(
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 channel text not null check(channel in ('email','sms')), destination text not null, body text not null,
 dedupe_key text not null unique,status text not null default 'pending' check(status in ('pending','processing','sent','failed','cancelled')),
 created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
alter table public.notification_outbox enable row level security;
revoke all on public.notification_outbox from anon,authenticated;
create function public.queue_deadline_notifications() returns integer language plpgsql security definer set search_path='' as $$
declare n integer;
begin
 insert into public.notification_outbox(user_id,channel,destination,body,dedupe_key)
 select p.owner_id,c.channel,c.destination,'BHU-NEXA: a project deadline is due within 7 days or overdue. Sign in to review.',p.id::text||':'||p.deadline::text||':'||c.channel
 from public.projects p join public.notification_preferences pref on pref.user_id=p.owner_id join auth.users u on u.id=p.owner_id
 cross join lateral (values ('email',case when pref.email_enabled and u.email_confirmed_at is not null then u.email end),('sms',case when pref.sms_enabled and u.phone_confirmed_at is not null and pref.phone=u.phone then pref.phone end)) c(channel,destination)
 where p.stage<>'Closed' and p.deadline<=current_date+7 and c.destination is not null
 on conflict(dedupe_key) do nothing;
 get diagnostics n=row_count;return n;
end $$;
revoke all on function public.queue_deadline_notifications() from public,anon,authenticated;
grant execute on function public.queue_deadline_notifications() to service_role;
create function public.claim_deadline_notifications() returns setof public.notification_outbox language sql security definer set search_path='' as $$
 update public.notification_outbox o set status='processing',updated_at=now()
 where o.id in (select q.id from public.notification_outbox q join public.notification_preferences p on p.user_id=q.user_id join auth.users u on u.id=q.user_id
 where q.status='pending' and ((q.channel='email' and p.email_enabled and u.email_confirmed_at is not null and q.destination=u.email) or (q.channel='sms' and p.sms_enabled and u.phone_confirmed_at is not null and q.destination=p.phone and q.destination=u.phone))
 order by q.created_at limit 25 for update of q skip locked) returning o.*
$$;
revoke all on function public.claim_deadline_notifications() from public,anon,authenticated;
grant execute on function public.claim_deadline_notifications() to service_role;
create trigger audit_citizen after insert or update on public.citizen_requests for each row execute function public.capture_project_event();
create trigger audit_finance after insert or update on public.finance_estimates for each row execute function public.capture_project_event();
create trigger audit_field after insert on public.field_surveys for each row execute function public.capture_project_event();
commit;
