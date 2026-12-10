# BHU-NEXA · SIH26016

Independent Smart India Hackathon prototype for end-to-end land acquisition monitoring. Not an official government service or legally approved workflow.

## Included in v0.1
- React + TypeScript + Vite responsive workspace and read-only synthetic demo.
- Supabase email/password authentication and persistent project, point parcel and case registers.
- Project owner/editor/viewer access foundation, RLS, stage transition RPC and stage history.
- Illustrative registers for notices, objections, awards, compensation, rehabilitation, possession, inspections, grievances and milestones.
- Leaflet point map, scoped dashboard, CSV reports, private document upload and signed access.
- Optional Gemini Edge Function for advisory project summaries (no legal or financial decisions).

## Run
1. Use Node.js 22, run `npm install`.
2. Create a Supabase project. Run `supabase/migrations/202612110001_core.sql` in a fresh project's SQL editor (or use Supabase CLI migrations).
3. Copy .env.example to .env.local, set the project URL and publishable/anon key. Never put service secrets in frontend variables.
4. Run `npm run dev` and create an account. Confirm email if required. Create a project, then add parcel and case records.
5. Run `npm run build` before deployment. Vite output: dist.
6. For Gemini, deploy `supabase functions deploy nexa-assistant`, configure GEMINI_API_KEY and GEMINI_MODEL via Supabase secrets. Choose an available model ID without the models/ prefix. Add rate limits and privacy review before exposing to real users.

Demo mode requires no credentials and is read-only. Map tiles need internet. Use synthetic data for testing.

## Access and limitations
The initial prototype uses owner-based project scope, with editor/viewer membership provisioned by a trusted database administrator, not self-selected government roles. Stage changes are owner-only and illustrative. No actual statutory approval, bank transfer, government integration or official boundary data. Private files are stored under uploader paths. Before production, implement upload scanning, quotas, stronger audit coverage, proper jurisdiction roles, configurable legal workflows, polygon cadastral data, citizen ownership linking, R&R and finance-specific tables, offline inspection sync, notifications and multilingual accessibility. See docs/ROADMAP.md.

Build, migration and live end-to-end tests must be run in a configured environment; no successful test or deployment is claimed here.

## v0.2 enterprise upgrade
Apply `supabase/migrations/202612110002_intelligence.sql` after the core migration. Adds deadline intelligence, regional portfolio analytics, dark mode, owner-managed project access, validated WGS84 Polygon/MultiPolygon imports and GeoJSON exports, PostGIS geodesic area calculation, and project-scoped audit events. Team access requires an existing account UUID. Audit captures new changes after migration, is append-only for application users (database administrators retain control), and is not a complete compliance ledger. Boundaries are user-provided, not verified official records. The UI supports the latest 200 audit events; not an exhaustive audit export. Test migrations on a disposable Supabase instance before production. No live backend deployment is claimed.

## v0.3 roadmap implementation
Apply `202612110003_enterprise.sql` after 001 and 002. Adds read-only national/state/district/ministry-category scope assignments, separate citizen request workflow, independently approved finance estimates and recorded reconciliation, GPS capture with local draft sync, reminder preferences and queue, redacted text AI analysis, translated navigation (English/Hindi/Gujarati), comparative MIS print-to-PDF and sandbox integration contracts. See docs/ENTERPRISE.md for provisioning, deployment and limitations. This is a prototype; government authorization, true identity verification, legal compensation calculations, payment providers, and full translation remain external or incomplete.

Apply `202612110004_workers.sql` after 003 before deploying AI functions or the deadline worker. Both AI endpoints use a daily per-account quota. Deploy the deadline worker with gateway JWT verification disabled only if using the required independent high-entropy dispatch secret; keep the secret private. See docs/ENTERPRISE.md.

### Field installation
Production builds register a service worker and web manifest for an installable shell on supporting browsers. Only static application assets are cached, never user/API data. Capture with already-loaded parcels and local drafts works offline; reopening a cold session offline may require connectivity and is not a guaranteed full offline workflow. Use HTTPS for GPS and service workers.

## v0.3.1 public homepage
A standalone responsive React landing page with original schematic parcel artwork, platform capability grid, lifecycle visualization, governance section, accessible FAQ, and integrated login/register form. The read-only demo and existing Supabase authentication handlers are preserved. The artwork is illustrative, not geographic evidence. No new dependencies or external image/font assets are required.

## v0.4 dashboard redesign
Grouped responsive workspace navigation, compact sidebar, searchable module/project command palette (Ctrl/Cmd+K), breadcrumb headers, coordinated forest/ivory dark/light styles, account password updates and optional TOTP enrollment. TOTP enrollment is not an AAL2 enforcement policy. Additional enterprise increments are documented separately.

### v0.4 operations
Apply migration 005 after 004. Includes independent workflow review (does not advance stages), project budgets, evidence version metadata with client-side SHA-256, interactive GIS drawing and accessible overlap checks, national portfolio with audit Realtime, custom report builder, and recipient-scoped workflow inbox. These are prototype modules; not statutory approval, verified signatures, or payment instructions.

### v0.4 access and field upgrade
Apply migration 006 after 005. Existing project owners are grandfathered as approved land-acquisition officers; new project creation requires a trusted database operator to approve an eligible role in `workspace_accounts`. Role labels are not authority grants; use existing jurisdiction and membership controls separately. Google OAuth/password recovery require Auth provider and redirect configuration. Field drafts move from localStorage to IndexedDB on first access. Citizen request types and CSV acknowledgements, redacted text comparison, and missing-evidence AI mode added. Vercel security headers include CSP in report-only mode pending deployment-specific tuning. `npm test` checks source-level guardrails, not live RLS behavior.

## v0.5 programme foundation
Migration 007 adds controlled admin account designations, role workbench shortcuts, pseudonymous beneficiary shares and affected-family register, and a separate ordered 14-stage evidence checklist with independent owner approval. Bootstrap the first super_admin via trusted SQL only. Withdrawal of approval is not suspension of existing project grants. The new checklist is illustrative, not a statutory workflow or replacement for legacy stage tracking.

### v0.5 collaboration and demonstration
Apply migration 008 after 007. Project tasks, assignees, priority, deadline, Kanban status and discussion threads use existing project permission checks and Realtime subscriptions. Expanded read-only synthetic portfolio and guided demo. Integration catalog reports sandbox/disabled contract modes, not provider availability.
