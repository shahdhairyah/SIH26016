# v0.5 deployment and scope
Apply 007 and 008 after 001–006 on a disposable Supabase instance first.
Bootstrap only a verified operator by privileged SQL:
```sql
insert into public.workspace_accounts(user_id,role,approved) values ('<verified-auth-uuid>','super_admin',true)
on conflict(user_id) do update set role=excluded.role,approved=true,updated_at=now();
```
Admin control is protected by database RPC checks. It can change other non-super-admin designations, but does not grant jurisdiction or revoke existing project access. Role workbench is navigation, not a new complete role permission matrix. The checklist is separate from legacy project stage and not statutory. Beneficiary/family data is pseudonymous; do not store real identities. No payment or title verification.
 
## Roadmap status
26 partial: approval administration/audit; no global suspension, organization or feature controls.
27 partial: role workbench, not complete separate dashboards or permission matrix.
28 previous OAuth/recovery/TOTP enrollment; MFA login enforcement, sessions and organization registration remain.
29 partial: multiple pseudonymous parcel shares; no identity, transfers or verification.
30 partial: ordered 14-stage checklist and independent review; statutory workflow/legacy synchronization not implemented.
31 previous polygon/distance/overlap; official boundaries, satellite, KML/shapefile and advanced spatial analysis remain.
32 previous text analysis and comparison; PDF/OCR/RAG remain.
33 partial: illustrative share allocation and existing finance estimates; no statutory rules or actual payment.
34 previous citizen request/reference/CSV; dedicated portal, private uploads and PDF remain.
35 previous versioning and client hash; server hash, malware scanning, QR and retention remain.
36 previous IndexedDB drafts; photo queue, full offline maps and assignments remain.
37 partial: family register, displaced counts and planning status; detailed assistance/housing/employment workflows remain.
38 previous comparative dashboards, CSV/browser PDF; scheduled reports, forecast and XLSX remain.
39 partial: task board and project comments, realtime; mentions, meetings and messaging remain.
40 previous shared design; page-specific redesign/full locale/pagination remain.
41 source-level tests only; live RLS, E2E, load and backup validation remain.
42 CI build only, existing Vercel setup; live environments, monitoring and recovery remain.
43 partial: four synthetic regional projects and guided demo; full role workflow seed and automatic demo reset remain.
44 sandbox catalog only; no government access supplied.
 
## Live acceptance checks
Verify unauthorized admin RPC rejection, cannot grant super-admin, cross-project reads denied, concurrent ownership shares cannot exceed 100, independent approval required, predecessor step enforced, evidence scope, task assignee validation, stale state rejection, and realtime event isolation. Source tests are not runtime RLS tests.
