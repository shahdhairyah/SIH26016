# v0.4 deployment / remaining roadmap
Apply migrations 005 then 006 after 001–004. Test on disposable Supabase first. New project creation requires an approved workspace account; existing owners are grandfathered. Trusted SQL operator example:
```sql
insert into public.workspace_accounts(user_id,role,approved) values ('<verified-auth-user-uuid>','land_acquisition_officer',true)
on conflict(user_id) do update set role=excluded.role,approved=excluded.approved,updated_at=now();
```
Roles are designations, not a full ten-role permission matrix. Grant project membership and read-only governance assignments separately. Google OAuth requires enabled Google provider and allowed redirect origins. Recovery requires configured Auth email delivery. TOTP enrollment is optional; AAL2 enforcement and MFA login challenge need further implementation and reviewed policies.
 
## Implemented increments
Shared authenticated design; command palette; account controls; national portfolio filters/map and audit feed; drawing/distance and scoped overlap; independent evidence reviews; budget planning; version register; recipient inbox; citizen reference filter and acknowledgements; IndexedDB drafts; text comparison; custom MIS; security headers and static checks.
 
## Remaining production work
- Role-specific authorization matrix and administrator UI; AAL2 enforcement; reviewed statutory workflow transitions and notice generation.
- Official India state boundaries, satellite imagery licenses, shapefile/KML, editable polygon vertices, offline maps and land-use datasets.
- PDF extraction/OCR, retrieval citations, document approval and server-verified hashes, malware scanning, retention and QR verification.
- Citizen document uploads, verified appointments and title/identity, actual compensation status; ownership shares, statutory rules and actual payment.
- Full offline reopen and photo queue, survey assignment, conflict resolution, automatic sync; browser push, delivery scheduling, provider tests.
- XLSX/direct PDF, scheduled reporting, live backup/restore, monitoring, negative RLS tests and browser E2E, full data pagination, dependency scanning.
- Official government APIs, DigiLocker, verified endpoints, webhook and production credentials remain unavailable; integration catalog labels disabled services explicitly.
 
## Test checklist
Use separate approved owner, editor, citizen, viewer and governance accounts. Test project creation denial for unapproved account, review self-approval denial, evidence cross-project denial, recipient-only notifications, overlap only for accessible parcels, budget owner-only update, field replay, OAuth/recovery, and browser print. Verify CSP report-only observations before enforcing. Static tests are not substitute for these live tests.
