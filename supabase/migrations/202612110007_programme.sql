begin;
alter table public.workspace_accounts drop constraint workspace_accounts_role_check;
alter table public.workspace_accounts add constraint workspace_accounts_role_check check(role in ('super_admin','national_admin','ministry_officer','state_admin','district_collector','land_acquisition_officer','finance_officer','field_survey_officer','rehabilitation_officer','citizen','auditor'));
create function public.is_platform_admin() returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.workspace_accounts where user_id=auth.uid() and role='super_admin' and approved)
$$;
revoke all on function public.is_platform_admin() from public;
grant execute on function public.is_platform_admin() to authenticated;
create table public.admin_events(id uuid primary key default gen_random_uuid(), actor uuid not null references auth.users(id),target uuid not null references auth.users(id),role text not null,approved boolean not null,created_at timestamptz not null default now());
alter table public.admin_events enable row level security;
create policy admin_events_read on public.admin_events for select to authenticated using(public.is_platform_admin());
revoke all on public.admin_events from anon,authenticated;
grant select on public.admin_events to authenticated;
create function public.admin_accounts() returns table(user_id uuid,email text,role text,approved boolean,created_at timestamptz)
language plpgsql stable security definer set search_path='' as $$
begin
 if not public.is_platform_admin() then raise exception 'Platform administrator required';end if;
 return query select u.id,u.email::text,coalesce(a.role,'citizen'),coalesce(a.approved,false),u.created_at from auth.users u left join public.workspace_accounts a on a.user_id=u.id order by u.created_at desc limit 250;
end $$;
create function public.admin_set_account(target uuid,designation text,allow_access boolean) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_platform_admin() or target=auth.uid() or designation='super_admin' or exists(select 1 from public.workspace_accounts where user_id=target and role='super_admin') then raise exception 'Independent operator required; super-admin changes require SQL provisioning';end if;
 insert into public.workspace_accounts(user_id,role,approved) values(target,designation,allow_access)
 on conflict(user_id) do update set role=excluded.role,approved=excluded.approved,updated_at=now();
 insert into public.admin_events(actor,target,role,approved) values(auth.uid(),target,designation,allow_access);
end $$;
revoke all on function public.admin_accounts(),public.admin_set_account(uuid,text,boolean) from public;
grant execute on function public.admin_accounts(),public.admin_set_account(uuid,text,boolean) to authenticated;
-- Withdrawal of account approval blocks project creation, not existing project grants; revoke those separately.
-- New beneficiary records intentionally use pseudonymous references rather than legal names or identity numbers.
create table public.beneficiaries(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id),parcel_id uuid not null references public.land_parcels(id),
 reference text not null check(length(reference) between 1 and 100),share numeric(7,4) not null check(share>0 and share<=100),
 status text not null default 'Pending' check(status in ('Pending','Reviewed')),created_at timestamptz not null default now(),unique(parcel_id,reference));
alter table public.beneficiaries enable row level security;
create policy beneficiary_read on public.beneficiaries for select to authenticated using(public.can_access_project(project_id));
revoke all on public.beneficiaries from anon,authenticated;
grant select on public.beneficiaries to authenticated;
create function public.add_beneficiary(target uuid,ref text,ownership numeric) returns void language plpgsql security definer set search_path='' as $$
declare pid uuid;
begin
 select project_id into pid from public.land_parcels where id=target for update;
 if not found or not public.can_access_project(pid,true) then raise exception 'Project write access required';end if;
 if coalesce((select sum(share) from public.beneficiaries where parcel_id=target),0)+ownership>100 then raise exception 'Combined ownership exceeds 100 percent';end if;
 insert into public.beneficiaries(project_id,parcel_id,reference,share) values(pid,target,ref,ownership);
end $$;
revoke all on function public.add_beneficiary(uuid,text,numeric) from public;
grant execute on function public.add_beneficiary(uuid,text,numeric) to authenticated;
create trigger audit_beneficiaries after insert or update on public.beneficiaries for each row execute function public.capture_project_event();
create table public.affected_families(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id),reference text not null check(length(reference) between 1 and 100),
 members integer not null check(members between 1 and 100),displaced boolean not null,assistance numeric(16,2) not null default 0 check(assistance>=0),
 status text not null default 'Assessment' check(status in ('Assessment','Reviewed','Assistance planned','Completed')),created_at timestamptz not null default now(),unique(project_id,reference));
alter table public.affected_families enable row level security;
create policy families_read on public.affected_families for select to authenticated using(public.can_access_project(project_id));
revoke all on public.affected_families from anon,authenticated;
grant select on public.affected_families to authenticated;
create function public.add_affected_family(target uuid,ref text,member_count integer,is_displaced boolean,estimate numeric) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.can_access_project(target,true) then raise exception 'Project write access required';end if;
 insert into public.affected_families(project_id,reference,members,displaced,assistance) values(target,ref,member_count,is_displaced,estimate);
end $$;
create function public.advance_family(target uuid,expected_status text) returns void language plpgsql security definer set search_path='' as $$
declare f public.affected_families; chain text[]:=array['Assessment','Reviewed','Assistance planned','Completed'];next_status text;
begin
 select * into f from public.affected_families where id=target for update;
 if not found or not exists(select 1 from public.projects where id=f.project_id and owner_id=auth.uid()) or f.status<>expected_status then raise exception 'Owner review required or stale status';end if;
 next_status:=chain[array_position(chain,f.status)+1];if next_status is null then raise exception 'Already complete';end if;
 update public.affected_families set status=next_status where id=target;
end $$;
revoke all on function public.add_affected_family(uuid,text,integer,boolean,numeric),public.advance_family(uuid,text) from public;
grant execute on function public.add_affected_family(uuid,text,integer,boolean,numeric),public.advance_family(uuid,text) to authenticated;
create trigger audit_families after insert or update on public.affected_families for each row execute function public.capture_project_event();
-- Separate configurable prototype checklist; does not replace the legacy project stage.
create table public.acquisition_steps(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id),position integer not null check(position between 1 and 100),
 label text not null check(length(label) between 1 and 120),required_evidence boolean not null default true,due_date date,
 status text not null default 'Pending' check(status in ('Pending','Submitted','Approved','Rejected')),
 submitted_by uuid references auth.users(id),evidence_id uuid references public.documents(id),remarks text,reviewer uuid references auth.users(id),decision_remarks text,
 updated_at timestamptz not null default now(),unique(project_id,position));
alter table public.acquisition_steps enable row level security;
create policy acquisition_steps_read on public.acquisition_steps for select to authenticated using(public.can_access_project(project_id));
revoke all on public.acquisition_steps from anon,authenticated;
grant select on public.acquisition_steps to authenticated;
create function public.initialize_acquisition(target uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.projects where id=target and owner_id=auth.uid()) then raise exception 'Project owner required';end if;
 insert into public.acquisition_steps(project_id,position,label) select target,n::integer,l from unnest(array['Project proposal','Administrative scrutiny','Land identification','GIS survey and verification','Administrative approval','Notice generation','Objection registration','Public hearing','Land valuation','Award preparation','Compensation approval','Rehabilitation and resettlement','Possession recording','Project closure']) with ordinality as x(l,n) on conflict(project_id,position) do nothing;
end $$;
create function public.configure_acquisition_step(target uuid,subject text,requires_evidence boolean,deadline date) returns void language plpgsql security definer set search_path='' as $$
begin
 update public.acquisition_steps s set label=subject,required_evidence=requires_evidence,due_date=deadline,updated_at=now() where s.id=target and s.status='Pending' and exists(select 1 from public.projects p where p.id=s.project_id and p.owner_id=auth.uid());
 if not found then raise exception 'Only pending steps can be configured by owner';end if;
end $$;
create function public.submit_acquisition_step(target uuid,evidence uuid,body text) returns void language plpgsql security definer set search_path='' as $$
declare s public.acquisition_steps;
begin
 select * into s from public.acquisition_steps where id=target for update;
 if not found or not public.can_access_project(s.project_id,true) or s.status not in ('Pending','Rejected') then raise exception 'Invalid submission';end if;
 if exists(select 1 from public.acquisition_steps x where x.project_id=s.project_id and x.position<s.position and x.status<>'Approved') then raise exception 'Prior steps must be approved';end if;
 if length(trim(coalesce(body,''))) not between 1 and 2000 or (s.required_evidence and evidence is null) or (evidence is not null and not exists(select 1 from public.documents where id=evidence and project_id=s.project_id)) then raise exception 'Remarks and valid project evidence required';end if;
 update public.acquisition_steps set status='Submitted',submitted_by=auth.uid(),evidence_id=evidence,remarks=body,reviewer=null,decision_remarks=null,updated_at=now() where id=target;
end $$;
create function public.decide_acquisition_step(target uuid,decision text,body text) returns void language plpgsql security definer set search_path='' as $$
declare s public.acquisition_steps;
begin
 select * into s from public.acquisition_steps where id=target for update;
 if not found or s.status<>'Submitted' or s.submitted_by=auth.uid() or not exists(select 1 from public.projects where id=s.project_id and owner_id=auth.uid()) or decision not in ('Approved','Rejected') or length(trim(coalesce(body,''))) not between 1 and 2000 then raise exception 'Independent owner decision and remarks required';end if;
 update public.acquisition_steps set status=decision,reviewer=auth.uid(),decision_remarks=body,updated_at=now() where id=target;
 insert into public.inbox_events(user_id,title,body) values(s.submitted_by,'Acquisition checklist decision','A checklist step was '||lower(decision)||'.');
end $$;
revoke all on function public.initialize_acquisition(uuid),public.configure_acquisition_step(uuid,text,boolean,date),public.submit_acquisition_step(uuid,uuid,text),public.decide_acquisition_step(uuid,text,text) from public;
grant execute on function public.initialize_acquisition(uuid),public.configure_acquisition_step(uuid,text,boolean,date),public.submit_acquisition_step(uuid,uuid,text),public.decide_acquisition_step(uuid,text,text) to authenticated;
create trigger audit_acquisition_steps after insert or update on public.acquisition_steps for each row execute function public.capture_project_event();
commit;
