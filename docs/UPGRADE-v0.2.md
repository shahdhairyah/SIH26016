# v0.2 upgrade verification

Apply core migration then intelligence migration. Existing projects and records are preserved.

Test with two separate accounts: owner grants viewer; viewer can read but cannot import boundary or add case; owner changes viewer to editor; editor can import valid polygon but cannot manage membership; revoke and verify reads denied; check malformed/oversized GeoJSON rejected; verify area and exported geometry; inspect audit events for owner/member/boundary changes and ensure client writes to audit table denied. Verify deadline priorities for past/today/future dates. Check dark mode and mobile navigation. These are planned acceptance checks, not executed live tests.
