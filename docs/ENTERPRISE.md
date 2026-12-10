# Enterprise deployment and validation

## Database
Apply migrations 001, 002, 003 in order. Never execute seed assignments against production without verification. A trusted SQL operator may provision a read-only scope:
```sql
insert into public.governance_assignments(user_id,level,state,district)
values ('<verified-user-uuid>','district','Gujarat','Anand');
```
For national use level='national' and null scope columns. State uses state only, ministry uses ministry_category matching project category (prototype proxy, not official ministry master). Project owners still control writes. National scope may expose private project data: grant only to explicitly authorized operators. Citizen users do not gain project access by filing a request; supply project UUID out of band. No KYC, title verification or government identity integration.

## Finance
Editor submits an estimate, different project owner approves/rejects and records reconciliation reference. Formula is illustrative and must not be used to determine statutory compensation. No money transfer.

## Offline field
Local drafts store GPS and observations on the browser. Use trusted device, avoid personal data, clear drafts before sign-out; offline mode works only while loaded. Sync uses stable UUIDs. Not a fully offline PWA.

## AI
Deploy nexa-document with existing GEMINI_API_KEY/GEMINI_MODEL secrets. User must paste redacted text and consent. No automatic PDF/OCR, no legal conclusions.

## Notifications
Deploy deadline-dispatch with service role key available server-side, DISPATCH_SECRET, optional RESEND_API_KEY and EMAIL_FROM, TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN and TWILIO_FROM. Invoke via trusted scheduler POST with x-dispatch-secret. Only verified account contacts are eligible. SMS requires a verified Auth phone matching preferences. Outbox records provider acceptance, not final delivery; failed or interrupted processing needs operator reconciliation. Do not retry uncertain deliveries blindly. Scheduler and providers are not provisioned by this repository.

## Reporting and locale
Comparative state MIS uses scoped loaded records, browser Print / Save as PDF, CSV. Navigation and page names translated; forms and database values remain English.

## Government
government-adapter returns explicitly synthetic results only. No official API URLs, credentials or verified data supplied; integration must be implemented against authorized API contracts.

## Acceptance plan
Use separate test users for citizen, editor, owner and read-only governance scope. Verify citizen isolation, denial of self-approval, district scope filtering, RLS denies writes, GPS replay idempotency, negative geometry tests, opt-in and verified contact controls, AI consent rejection, sandbox rejects non-DEMO input, CSV/PDF output, and translation. Run SQL on a disposable Supabase project before production. CI validates frontend compilation only.
