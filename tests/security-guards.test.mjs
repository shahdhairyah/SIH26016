import assert from 'node:assert/strict';
import {test} from 'node:test';
import {readFileSync} from 'node:fs';
const sql=readFileSync(new URL('../supabase/migrations/202612110005_operations.sql',import.meta.url),'utf8');
const roles=readFileSync(new URL('../supabase/migrations/202612110006_access.sql',import.meta.url),'utf8');
test('new operations registers declare RLS',()=>{for(const t of ['workflow_reviews','project_budgets','evidence_versions','inbox_events'])assert.match(sql,new RegExp('alter table public\\.'+t+' enable row level security'))});
test('review function contains independent reviewer check',()=>assert.match(sql,/r\.submitted_by=auth\.uid\(\)/));
test('project creation uses approval guard',()=>assert.match(roles,/owner_id=auth\.uid\(\) and stage='Draft' and public\.can_create_project\(\)/));
test('role assignment direct client write revoked',()=>assert.match(roles,/revoke all on public\.workspace_accounts from anon,authenticated/));
