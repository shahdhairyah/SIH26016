begin;
-- Additive upgrade; apply after 202612110001_core.sql.
create policy membership_owner_read on public.project_members for select to authenticated
 using(exists(select 1 from public.projects p where p.id=project_id and p.owner_id=auth.uid()));
create function public.manage_project_member(target uuid,member uuid,member_role text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.projects p where p.id=target and p.owner_id=auth.uid()) then raise exception 'Project owner required'; end if;
 if member is null or member=auth.uid() then raise exception 'Choose a different existing user'; end if;
 if member_role='remove' then
  delete from public.project_members where project_id=target and user_id=member;
 elsif member_role in ('editor','viewer') then
  insert into public.project_members(project_id,user_id,role) values(target,member,member_role)
   on conflict(project_id,user_id) do update set role=excluded.role;
 else raise exception 'Invalid role'; end if;
end $$;
revoke all on function public.manage_project_member(uuid,uuid,text) from public;
grant execute on function public.manage_project_member(uuid,uuid,text) to authenticated;

create table public.parcel_boundaries (
 parcel_id uuid primary key references public.land_parcels(id) on delete cascade,
 project_id uuid not null references public.projects(id) on delete cascade,
 geojson jsonb not null, geom extensions.geometry(MultiPolygon,4326) not null,
 area_ha numeric(16,4) not null check(area_ha>0),
 updated_at timestamptz not null default now()
);
create index boundaries_geom on public.parcel_boundaries using gist(geom);
create index boundaries_project on public.parcel_boundaries(project_id);
alter table public.parcel_boundaries enable row level security;
create policy boundaries_read on public.parcel_boundaries for select to authenticated using(public.can_access_project(project_id));
revoke all on public.parcel_boundaries from anon,authenticated;
grant select(parcel_id,project_id,geojson,area_ha,updated_at) on public.parcel_boundaries to authenticated;
create function public.save_parcel_boundary(target uuid,shape jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare pid uuid; g extensions.geometry; size_ha numeric;
begin
 select project_id into pid from public.land_parcels where id=target;
 if pid is null or not public.can_access_project(pid,true) then raise exception 'Project write access required'; end if;
 if shape is null or octet_length(shape::text)>200000 or coalesce(shape->>'type','') not in ('Polygon','MultiPolygon') or shape ? 'crs' then raise exception 'Invalid WGS84 polygon'; end if;
 g:=extensions.st_multi(extensions.st_setsrid(extensions.st_force2d(extensions.st_geomfromgeojson(shape::text)),4326));
 if extensions.st_isempty(g) or not extensions.st_isvalid(g) or extensions.st_npoints(g)>10000 or not extensions.st_coveredby(g,extensions.st_makeenvelope(-180,-90,180,90,4326)) then raise exception 'Invalid or oversized geometry'; end if;
 size_ha:=round((extensions.st_area(g::extensions.geography)/10000)::numeric,4);
 if size_ha<=0 then raise exception 'Boundary area must be positive'; end if;
 insert into public.parcel_boundaries(parcel_id,project_id,geojson,geom,area_ha) values(target,pid,extensions.st_asgeojson(g)::jsonb,g,size_ha)
 on conflict(parcel_id) do update set geojson=excluded.geojson,geom=excluded.geom,area_ha=excluded.area_ha,updated_at=now();
end $$;
revoke all on function public.save_parcel_boundary(uuid,jsonb) from public;
grant execute on function public.save_parcel_boundary(uuid,jsonb) to authenticated;

create table public.audit_events(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id) on delete cascade,
 actor uuid references auth.users(id) on delete set null,entity text not null,operation text not null,record_id text not null,
 created_at timestamptz not null default now()
);
create index audit_project_time on public.audit_events(project_id,created_at desc);
alter table public.audit_events enable row level security;
create policy audit_read on public.audit_events for select to authenticated using(public.can_access_project(project_id));
revoke all on public.audit_events from anon,authenticated;
grant select on public.audit_events to authenticated;
create function public.capture_project_event() returns trigger
language plpgsql security definer set search_path='' as $$
declare payload jsonb; pid uuid; rid text;
begin
 if TG_OP='DELETE' then payload:=to_jsonb(old); else payload:=to_jsonb(new); end if;
 if TG_TABLE_NAME='projects' then pid:=(payload->>'id')::uuid; else pid:=(payload->>'project_id')::uuid; end if;
 rid:=coalesce(payload->>'id',payload->>'parcel_id',payload->>'user_id');
 if exists(select 1 from public.projects where id=pid) then
 insert into public.audit_events(project_id,actor,entity,operation,record_id) values(pid,auth.uid(),TG_TABLE_NAME,TG_OP,rid);
 end if;
 if TG_OP='DELETE' then return old; else return new; end if;
end $$;
revoke all on function public.capture_project_event() from public;
create trigger audit_projects after insert or update on public.projects for each row execute function public.capture_project_event();
create trigger audit_members after insert or update or delete on public.project_members for each row execute function public.capture_project_event();
create trigger audit_parcels after insert or update or delete on public.land_parcels for each row execute function public.capture_project_event();
create trigger audit_records after insert or update or delete on public.case_records for each row execute function public.capture_project_event();
create trigger audit_docs after insert or update or delete on public.documents for each row execute function public.capture_project_event();
create trigger audit_boundaries after insert or update or delete on public.parcel_boundaries for each row execute function public.capture_project_event();
commit;
