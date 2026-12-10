import {test} from 'node:test';import assert from 'node:assert/strict';import {readFileSync} from 'node:fs';
const sql=readFileSync(new URL('../supabase/migrations/202612110007_programme.sql',import.meta.url),'utf8');
const task=readFileSync(new URL('../supabase/migrations/202612110008_collaboration.sql',import.meta.url),'utf8');
test('programme tables enable RLS',()=>{for(const t of ['admin_events','beneficiaries','affected_families','acquisition_steps'])assert.match(sql,new RegExp('alter table public\\.'+t+' enable row level security'))});
test('admin mutations require operator and disallow super-admin grants',()=>assert.match(sql,/not public\.is_platform_admin\(\) or target=auth\.uid\(\) or designation='super_admin'/));
test('acquisition submission requires predecessor approval',()=>assert.match(sql,/x\.position<s\.position and x\.status<>'Approved'/));
test('collaboration tables enable RLS',()=>{for(const t of ['project_tasks','project_comments'])assert.match(task,new RegExp('alter table public\\.'+t+' enable row level security'))});
