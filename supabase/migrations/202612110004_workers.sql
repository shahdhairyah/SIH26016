begin;
create table public.ai_daily_usage(user_id uuid not null references auth.users(id) on delete cascade,usage_date date not null,feature text not null check(feature in ('document','assistant')),calls integer not null check(calls>0),primary key(user_id,usage_date,feature));
alter table public.ai_daily_usage enable row level security;
revoke all on public.ai_daily_usage from anon,authenticated;
create function public.consume_ai_quota(feature text) returns void language plpgsql security definer set search_path='' as $$
declare n integer;
begin
 if auth.uid() is null or feature not in ('document','assistant') then raise exception 'Unauthorized';end if;
 insert into public.ai_daily_usage as u(user_id,usage_date,feature,calls) values(auth.uid(),current_date,feature,1)
 on conflict on constraint ai_daily_usage_pkey do update set calls=u.calls+1 where u.calls<10 returning calls into n;
 if n is null then raise exception 'Daily quota reached';end if;
end $$;
revoke all on function public.consume_ai_quota(text) from public;
grant execute on function public.consume_ai_quota(text) to authenticated;
-- Explicit service-role access for notification worker.
grant select,update(status,updated_at) on public.notification_outbox to service_role;
commit;
