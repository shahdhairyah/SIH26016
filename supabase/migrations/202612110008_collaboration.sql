begin;
create table public.project_tasks(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id),title text not null check(length(title) between 1 and 160),description text not null default '' check(length(description)<=2000),
 priority text not null check(priority in ('Low','Normal','High','Urgent')),status text not null default 'Todo' check(status in ('Todo','In progress','Done')),
 assigned_to uuid references auth.users(id),created_by uuid not null references auth.users(id),due_date date,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
alter table public.project_tasks enable row level security;
create policy tasks_read on public.project_tasks for select to authenticated using(public.can_access_project(project_id));
revoke all on public.project_tasks from anon,authenticated;
grant select on public.project_tasks to authenticated;
create function public.create_project_task(target uuid,subject text,body text,urgency text,assignee uuid,deadline date) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.can_access_project(target,true) then raise exception 'Project write access required';end if;
 if assignee is not null and not exists(select 1 from public.projects where id=target and owner_id=assignee) and not exists(select 1 from public.project_members where project_id=target and user_id=assignee and role='editor') then raise exception 'Assignee must be an owner or editor';end if;
 insert into public.project_tasks(project_id,title,description,priority,assigned_to,created_by,due_date) values(target,subject,body,urgency,assignee,auth.uid(),deadline);
 if assignee is not null and assignee<>auth.uid() then insert into public.inbox_events(user_id,title,body) values(assignee,'New project task','A project task was assigned to you.');end if;
end $$;
create function public.move_project_task(target uuid,expected_status text,next_status text) returns void language plpgsql security definer set search_path='' as $$
declare t public.project_tasks;
begin
 select * into t from public.project_tasks where id=target for update;
 if not found or not public.can_access_project(t.project_id,true) or (t.assigned_to is not null and t.assigned_to<>auth.uid() and not exists(select 1 from public.projects where id=t.project_id and owner_id=auth.uid())) or t.status<>expected_status or next_status not in ('Todo','In progress','Done') then raise exception 'Task permission or stale state';end if;
 update public.project_tasks set status=next_status,updated_at=now() where id=target;
end $$;
create table public.project_comments(
 id uuid primary key default gen_random_uuid(),project_id uuid not null references public.projects(id),author uuid not null references auth.users(id),body text not null check(length(body) between 1 and 2000),created_at timestamptz not null default now());
alter table public.project_comments enable row level security;
create policy comments_read on public.project_comments for select to authenticated using(public.can_access_project(project_id));
revoke all on public.project_comments from anon,authenticated;
grant select on public.project_comments to authenticated;
create function public.post_project_comment(target uuid,body text) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.can_access_project(target,true) then raise exception 'Project write access required';end if;
 insert into public.project_comments(project_id,author,body) values(target,auth.uid(),body);
end $$;
revoke all on function public.create_project_task(uuid,text,text,text,uuid,date),public.move_project_task(uuid,text,text),public.post_project_comment(uuid,text) from public;
grant execute on function public.create_project_task(uuid,text,text,text,uuid,date),public.move_project_task(uuid,text,text),public.post_project_comment(uuid,text) to authenticated;
create index tasks_project on public.project_tasks(project_id,created_at desc);
create index comments_project on public.project_comments(project_id,created_at desc);
create trigger audit_tasks after insert or update on public.project_tasks for each row execute function public.capture_project_event();
create trigger audit_comments after insert on public.project_comments for each row execute function public.capture_project_event();
do $$ begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime') then
 alter publication supabase_realtime add table public.project_tasks,public.project_comments;
 end if;
end $$;
commit;
