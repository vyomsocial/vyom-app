# VYOM Admin Data Accuracy Report

**Date:** 2026-12-09  
**Verdict:** **NOT VERIFIED** — there is no Admin Panel source or dashboard output in this workspace to compare against production data.

## What the production database exposes

Read-only metadata confirms `admin_dashboard_overview()` and `admin_apie_overview()` return `jsonb`, alongside member-directory/detail and feature-flag RPCs. The sampled dashboard/member RPCs are `SECURITY DEFINER`, deny `anon`/`authenticated` execution, and allow `service_role`. The `admin_apie_overview` spelling is present in production metadata and should be reviewed against the actual panel caller before any change.

The Admin Panel code is absent, so its filters, time zone, refresh interval, pagination, aggregation definitions, error states, and values cannot be inspected. The overview function was not invoked; direct production user/content aggregates were not queried. No personal data or dashboard totals are reported here.

## Metric comparison ledger

| Metric family requested | Production source identified | Panel value | Direct aggregate | Difference | Status |
|---|---|---:|---:|---:|---|
| Users / active users / registrations | Admin overview RPC exists; underlying implementation not compared | unavailable | not queried | unavailable | NOT VERIFIED |
| Posts / comments / reactions / matches | Admin overview RPC exists; source tables and inclusion rules not verified | unavailable | not queried | unavailable | NOT VERIFIED |
| Conversations / messages / calls | Call tables are absent in production; no call-event metric source verified | unavailable | not queried | unavailable | BLOCKED / NOT VERIFIED |
| Reports / moderation | `user_reports` exists; admin table/RPC output not exercised | unavailable | not queried | unavailable | NOT VERIFIED |
| Circles / members / stories | Admin overview RPC exists; no direct comparison performed | unavailable | not queried | unavailable | NOT VERIFIED |
| Notification delivery | No delivery-event source verified | unavailable | not queried | unavailable | NOT VERIFIED |

## Required accuracy run

When the Admin Panel source is available, record an agreed product timezone and query interval, call its authorized endpoint using a controlled admin account, and compare each displayed number with bounded SQL aggregates against the documented source tables. Record expected value, panel value, delta, refresh timestamp, and query definition. Do not expose private chat contents, location history, auth credentials, or member documents as part of the comparison.

No metric is claimed accurate or real-time in this report.
