# VYOM Final Open Issues

**Updated:** 2026-12-10  
**Release state:** **NOT READY**

| Priority | Open issue | Why it blocks release | Required closure evidence |
|---|---|---|---|
| P1 | Production calling backend is incomplete | Last successful inspection found call tables/RPCs and both call Edge Functions absent; required Metered/TURN/FCM secret names were missing from the inspected Dashboard list. | Authenticated, reviewed migration/function deployment; secret configuration verified without exposing values; endpoint smoke tests and two-device call QA pass. |
| P1 | Duplicate migration prefix `202612030001` | Normal migration push can skip or conflict; blindly renaming/replaying can damage history or restore weaker authorization. | Staging and production ledger comparison, reviewed reconciliation plan, clean dry-run, backup and recovery evidence. |
| P1 | Production deployment access was expired at last confirmed observation | Dashboard showed Session expired; the current re-read timed out, and no SQL/deployment write occurred. | Re-authenticated Dashboard/CLI, verified project ref, successful read-only migration list and reviewed deployment path. |
| P1 | Admin Panel code/hosting is unavailable | No panel UI, build, host, or browser workflow exists in this checkout. | Access to the actual Admin Panel repository and authorized host, then role/permission and moderation QA. |
| P1 | Production RLS/Storage isolation not fully exercised | Local contract tests do not prove policies on the live database; no staging `pgTAP` or role impersonation run occurred. | Full staging SQL assertion matrix plus production post-deploy smoke evidence. |
| P1 | Adult safety assurance and operations are incomplete/unverified | A self-reported DOB gate does not prove age; moderation, appeal, and operational safeguards were not end-to-end verified. | Product/legal safety review, appropriate age assurance, operational procedures, and verified backend enforcement. |
| P1 | Circle geo-scope join RPC trusts caller-supplied location | `apply_to_community_v1` accepts `p_user_country` and GPS coordinates directly from authenticated clients. A caller can forge the values, obtain membership, and then pass membership-based content checks. Client UI now fails closed for unknown country, but this does not enforce the restriction server-side. | Move eligibility to trusted server-side state or remove geo scope as an authorization promise; add staging SQL authorization tests before release. |
| P1 | Voice/video calls were not exercised on real devices | No two-device, TURN/NAT, push wake-up, background, or permission QA was run. | Passing two-account/two-device voice and video checklist on supported Android devices/networks. |
| P2 | No fresh APK/AAB for latest source | Existing APK predates edits; no AAB exists. | Fresh signed APK/AAB built from final source, artifact hash recorded, install/runtime smoke test passed. |
| P2 | No Git metadata in workspace root | Branch, pre-existing edits, and a complete diff cannot be established from this workspace. | Restore/attach the intended Git checkout and record the reviewed final diff. |

The precise test and deployment outcomes are recorded in [VYOM_FINAL_RELEASE_READINESS_REPORT.md](./VYOM_FINAL_RELEASE_READINESS_REPORT.md), [VYOM_END_TO_END_QA_REPORT.md](./VYOM_END_TO_END_QA_REPORT.md), and [VYOM_PRODUCTION_DEPLOYMENT_REPORT.md](./VYOM_PRODUCTION_DEPLOYMENT_REPORT.md).
