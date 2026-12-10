# Delivery roadmap
## Current foundation
React shell, authentication, project-scoped records, stage transitions, point map, CSV exports, document upload, advisory AI endpoint.
## Next increments
1. National/state/district organization hierarchy; administrator invitation; verified citizen identities; jurisdiction-aware policies and negative authorization tests.
2. Versioned legal workflow templates, scrutiny, notice publication, hearing decisions and formal award entities with explicit approval authority.
3. Cadastral polygon imports, geodesic area validation, overlap detection, survey versioning and authorized datasets.
4. Beneficiary ownership shares, versioned compensation rules, payment reconciliation and R&R eligibility review; no autonomous AI decisions.
5. Field PWA offline sync, notifications, reporting, multilingual accessibility, append-only audit events and operational monitoring.
6. Government integrations only after official API specifications and credentials are provided.
## Acceptance checks
- Fresh migration completes on a test Supabase instance.
- A second account cannot read or write another owner's records.
- Viewer cannot insert; editor cannot advance the legal-style workflow.
- Unauthenticated requests cannot read private records.
- Signed document access is scoped, expired links fail.
- AI uses authenticated project scope and server-side secrets; no sensitive document content is sent.
- Run typecheck, build, browser and database tests; document failures.
