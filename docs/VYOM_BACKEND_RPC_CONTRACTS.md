# VYOM backend RPC dependencies

The Flutter code references the RPCs below, but this repository does not contain
their backend definitions. The request shapes listed here are the shapes
observed at the existing call sites; they are not a substitute for backend
owners confirming the deployed signatures. No schema or function changes are
applied to production by this task. A local age-matched teen social access
migration is pending validation and deployment; it does not implement these
six RPC dependencies.

All UUID values below are supplied under the authenticated user's Supabase
session. The backend must enforce authorization from that session and must not
trust client-supplied actor or user IDs.

| RPC | Request observed in Flutter | Response consumed by Flutter |
| --- | --- | --- |
| `create_community_comment` | `p_post_id: uuid`, `p_content: string`, `p_parent_comment_id: null` | No response fields are consumed. The caller treats a successful RPC completion as comment creation. |
| `get_community_poll_results` | `p_poll_id: uuid` | A map containing `options: [{label: string, votes: number}, ...]` and `my_vote: number[]` (the first item is the selected option index; an empty list means no recorded vote). |
| `join_community` | `p_community_id: uuid` | No response fields are consumed. The caller treats a successful RPC completion as a successful join. |
| `record_swipe` | `p_target_id: uuid`, `p_action: string` | No response fields are consumed. The caller treats a successful RPC completion as a recorded swipe. |
| `submit_community_poll_vote` | `p_poll_id: uuid`, `p_option_indices: number[]` (currently a one-element list) | No response fields are consumed. The caller treats a successful RPC completion as a recorded vote. |
| `toggle_community_post_like` | `p_post_id: uuid` | A map containing `liked: boolean`, reflecting the resulting like state. The operation must be performed once; retrying a toggle can reverse the result. |

The response shape for the four RPCs whose return values are not consumed is
not specified by the checked-in client. Backend owners must document their
return types before any client code starts depending on response data.

The client must surface an actionable failure when these dependencies are
unavailable. It must not bypass them with direct table writes, alternate
parameter names, fabricated poll results, or optimistic success.

## Other server-side dependencies

- **Notification writes (F-04):** No approved notification-write RPC contract
  was found in the checked-in migrations or client integration. Do not infer an
  RPC name or argument shape. Existing direct client inserts remain an
  unresolved dependency and do not satisfy F-04; they cannot be safely replaced
  until the backend owner supplies the approved contract.
- **Guardian consent:** The DOB verification RPC stores
  `parental_consent_status` as `pending_verification` for ages 12–17 and returns
  that state. Flutter only grants teen-mode access when the persisted status is
  `verified`; `declined` and pending states remain gated. A trusted backend
  verification flow is still required to transition the status.
- **Ads:** No campaign, placement-settings, analytics, or Google Mobile Ads
  integration contract is checked in. The Admin Panel and Flutter feeds must
  not invent table names, settings keys, or impression/click behavior.
- **Notification delivery:** No approved client notification-write RPC or Edge
  Function contract is checked in. The Flutter client must not insert directly
  into `user_notifications`. Backend writers and the approved RPC contract are
  required for follow, like, comment, invite, message, support, and friend
  events.
