#!/usr/bin/env python3
"""Small, dependency-free Vyom admin API. Run behind an HTTPS reverse proxy."""

from __future__ import annotations

import json
import os
import re
import base64
import threading
import time
import uuid
import sys
from collections import defaultdict, deque
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs, urlencode, urlsplit
from urllib.request import Request, urlopen


SUPABASE_URL = os.environ.get("SUPABASE_URL", "").rstrip("/")
SUPABASE_PUBLISHABLE_KEY = os.environ.get("SUPABASE_PUBLISHABLE_KEY", "")
SUPABASE_SERVICE_ROLE_KEY = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")
HOST = os.environ.get("VYOM_API_HOST", "127.0.0.1")
PORT = int(os.environ.get("VYOM_API_PORT", "8137"))
MAX_BODY = 16 * 1024
ADMIN_ORIGIN = os.environ.get("VYOM_ADMIN_ORIGIN", "https://35-197-145-153.sslip.io").rstrip("/")
_RATE_LIMITS: dict[tuple[str, str], deque[float]] = defaultdict(deque)
_RATE_LIMIT_LOCK = threading.Lock()


class ApiError(Exception):
    def __init__(self, status: int, message: str, retry_after: int | None = None):
        super().__init__(message)
        self.status = status
        self.retry_after = retry_after


ADMIN_ROLE_PERMISSIONS = {
    "SUPER_ADMIN": {"*"},
    "ADMIN": {"overview.read", "members.read", "members.profile.read", "members.manage", "reports.read", "reports.manage", "support.read", "support.reply", "child_safety.read", "child_safety.reply", "audit.read", "analytics.read", "verification.read", "intelligence.read", "personality.read", "storage.read", "barg.read"},
    "OPERATIONS_MANAGER": {"overview.read", "analytics.read", "infrastructure.read", "storage.read", "barg.read"},
    "USER_SUPPORT": {"overview.read", "members.read", "reports.read", "support.read", "support.reply"},
    "MODERATOR": {"overview.read", "reports.read", "reports.manage"},
    "VERIFICATION_REVIEWER": {"overview.read", "members.read", "verification.read"},
    "ANALYST": {"overview.read", "analytics.read", "barg.read"},
    "INFRASTRUCTURE_OPERATOR": {"overview.read", "infrastructure.read", "infrastructure.actions", "storage.read"},
    "READ_ONLY_AUDITOR": {"overview.read", "audit.read"},
}

ADMIN_ROLE_NAMES = tuple(ADMIN_ROLE_PERMISSIONS)


def _permissions_for_role(role: str | None) -> list[str]:
    permissions = ADMIN_ROLE_PERMISSIONS.get(role or "", set())
    if "*" in permissions:
        return ["*"]
    return sorted(permissions)


def _require_permission(admin: dict, permission: str) -> None:
    if not _has_permission(admin, permission):
        raise ApiError(403, "Your administrator role does not allow this action")


def _has_permission(admin: dict, permission: str) -> bool:
    permissions = ADMIN_ROLE_PERMISSIONS.get(admin.get("role"), set())
    return "*" in permissions or permission in permissions


def _configured() -> None:
    if not SUPABASE_URL or not SUPABASE_PUBLISHABLE_KEY or not SUPABASE_SERVICE_ROLE_KEY:
        raise ApiError(503, "Vyom backend is not configured")


def _supabase(method: str, path: str, *, token: str, body=None, headers=None):
    _configured()
    request_headers = {
        "apikey": SUPABASE_SERVICE_ROLE_KEY,
        "Authorization": f"Bearer {token}",
        "Accept": "application/json",
    }
    if body is not None:
        request_headers["Content-Type"] = "application/json"
    if headers:
        request_headers.update(headers)
    data = json.dumps(body).encode() if body is not None else None
    request = Request(SUPABASE_URL + path, data=data, headers=request_headers, method=method)
    try:
        with urlopen(request, timeout=12) as response:
            raw = response.read()
            decoded = json.loads(raw) if raw else None
            return response.status, response.headers, decoded
    except HTTPError as error:
        if error.code in (401, 403):
            raise ApiError(403, "Not authorized") from None
        raise ApiError(502, "Database request failed") from None
    except (URLError, TimeoutError, OSError):
        raise ApiError(502, "Database is unavailable") from None


def _auth_request(method: str, path: str, *, token: str | None = None, body=None):
    _configured()
    request_headers = {"apikey": SUPABASE_PUBLISHABLE_KEY, "Accept": "application/json"}
    if token:
        request_headers["Authorization"] = f"Bearer {token}"
    data = None
    if body is not None:
        request_headers["Content-Type"] = "application/json"
        data = json.dumps(body).encode()
    request = Request(SUPABASE_URL + path, data=data, headers=request_headers, method=method)
    try:
        with urlopen(request, timeout=12) as response:
            raw = response.read()
            return response.status, json.loads(raw) if raw else {}
    except HTTPError as error:
        if error.code in (400, 401, 422):
            raise ApiError(401, "Sign-in failed. Check your email and password. If this account normally uses Google, use Forgot password to set an admin password.") from None
        if error.code == 403:
            raise ApiError(403, "Not authorized") from None
        raise ApiError(502, "Authentication service request failed") from None
    except (URLError, TimeoutError, OSError, json.JSONDecodeError):
        raise ApiError(502, "Authentication service is unavailable") from None


def _jwt_claims(access_token: str) -> dict:
    try:
        payload = access_token.split(".")[1]
        payload += "=" * (-len(payload) % 4)
        claims = json.loads(base64.urlsafe_b64decode(payload.encode()))
        return claims if isinstance(claims, dict) else {}
    except (IndexError, ValueError, json.JSONDecodeError):
        return {}


def _authenticate(authorization: str | None, *, enforce_mfa: bool = True) -> dict:
    _configured()
    if not authorization or not authorization.startswith("Bearer "):
        raise ApiError(401, "Sign in is required")
    access_token = authorization[7:].strip()
    request = Request(
        SUPABASE_URL + "/auth/v1/user",
        headers={
            "apikey": SUPABASE_PUBLISHABLE_KEY,
            "Authorization": f"Bearer {access_token}",
            "Accept": "application/json",
        },
    )
    try:
        with urlopen(request, timeout=10) as response:
            user = json.loads(response.read())
    except HTTPError:
        raise ApiError(401, "Session is invalid or expired") from None
    except (URLError, TimeoutError, OSError, json.JSONDecodeError):
        raise ApiError(502, "Authentication service is unavailable") from None

    user_id = user.get("id")
    if not user_id:
        raise ApiError(401, "Session is invalid")
    claims = _jwt_claims(access_token)
    if claims.get("sub") != user_id:
        raise ApiError(401, "Session identity is invalid")
    session_id = claims.get("session_id")
    try:
        uuid.UUID(str(session_id))
    except (ValueError, TypeError, AttributeError):
        raise ApiError(401, "Admin session is invalid. Please sign in again.") from None
    _, _, authorization = _supabase(
        "POST", "/rest/v1/rpc/admin_validate_session", token=SUPABASE_SERVICE_ROLE_KEY,
        body={
            "p_admin_user_id": user_id,
            "p_session_id": session_id,
            "p_aal": claims.get("aal"),
            "p_enforce_mfa": enforce_mfa,
        },
    )
    if not isinstance(authorization, dict) or authorization.get("allowed") is not True:
        reason = authorization.get("reason") if isinstance(authorization, dict) else None
        if reason == "mfa_required":
            raise ApiError(403, "Administrator MFA verification is required")
        if reason in {"session_expired", "revoked"}:
            raise ApiError(401, "Admin session expired. Please sign in again.")
        if reason == "suspended":
            raise ApiError(403, "Suspended administrator access is disabled")
        raise ApiError(403, "Vyom admin access is required")
    role = authorization.get("role")
    if role not in ADMIN_ROLE_PERMISSIONS:
        raise ApiError(403, "An assigned administrator role is required")
    return {"id": user_id, "access_token": access_token, "mfa_required": authorization.get("mfa_required") is True, "role": role}


def _check_rate_limit(bucket: str, key: str, limit: int, window_seconds: int) -> None:
    now = time.monotonic()
    rate_key = (bucket, key[:300])
    with _RATE_LIMIT_LOCK:
        if len(_RATE_LIMITS) > 1000:
            for existing_key, existing_attempts in list(_RATE_LIMITS.items()):
                while existing_attempts and existing_attempts[0] <= now - 900:
                    existing_attempts.popleft()
                if not existing_attempts:
                    _RATE_LIMITS.pop(existing_key, None)
        attempts = _RATE_LIMITS[rate_key]
        while attempts and attempts[0] <= now - window_seconds:
            attempts.popleft()
        if len(attempts) >= limit:
            retry_after = max(1, int(window_seconds - (now - attempts[0])))
            raise ApiError(429, "Too many attempts. Wait before trying again.", retry_after)
        attempts.append(now)


def _audit_client_ip(handler: BaseHTTPRequestHandler) -> str:
    # Nginx overwrites X-Real-IP and the API only binds to loopback.
    return (handler.headers.get("X-Real-IP") or handler.client_address[0]).strip()[:64]


def _count(table: str, filter_query: str = "") -> int:
    path = f"/rest/v1/{table}?select=id"
    if filter_query:
        path += "&" + filter_query
    _, headers, _ = _supabase(
        "HEAD",
        path,
        token=SUPABASE_SERVICE_ROLE_KEY,
        headers={"Prefer": "count=exact", "Range-Unit": "items", "Range": "0-0"},
    )
    content_range = headers.get("Content-Range", "")
    try:
        return int(content_range.rsplit("/", 1)[1])
    except (IndexError, ValueError):
        return 0


def _count_rows(table: str, column: str) -> int:
    # Only call with fixed internal table/column names. BARG tables use
    # different primary-key names, so the regular id-based counter is not fit.
    path = f"/rest/v1/{table}?" + urlencode({"select": column, "limit": "0"})
    _, headers, _ = _supabase(
        "HEAD",
        path,
        token=SUPABASE_SERVICE_ROLE_KEY,
        headers={"Prefer": "count=exact", "Range-Unit": "items", "Range": "0-0"},
    )
    content_range = headers.get("Content-Range", "")
    try:
        return int(content_range.rsplit("/", 1)[1])
    except (IndexError, ValueError):
        return 0


def _barg_rows(table: str, columns: str, order: str, page_size: int = 500) -> list[dict]:
    rows: list[dict] = []
    offset = 0
    while True:
        query = urlencode({
            "select": columns,
            "order": order,
            "limit": str(page_size),
            "offset": str(offset),
        })
        _, _, page = _supabase(
            "GET", f"/rest/v1/{table}?{query}", token=SUPABASE_SERVICE_ROLE_KEY,
        )
        if not isinstance(page, list):
            raise ApiError(503, "BARG data could not be loaded")
        rows.extend(page)
        if len(page) < page_size:
            return rows
        offset += page_size


def _count_since(table: str, column: str, since: datetime) -> int:
    # Callers use fixed table/column names. urlencode preserves the UTC '+' in
    # an ISO timestamp so PostgREST receives an exact lower-bound filter.
    return _count(table, urlencode({column: f"gte.{since.isoformat()}"}))


def _admin_reason(body: dict) -> str:
    reason = body.get("reason")
    if not isinstance(reason, str):
        raise ApiError(400, "A reason is required for this administrative action")
    reason = " ".join(reason.split())
    if len(reason) < 8 or len(reason) > 500:
        raise ApiError(400, "Reason must be between 8 and 500 characters")
    return reason


class Handler(BaseHTTPRequestHandler):
    server_version = "VyomAdminAPI"
    sys_version = ""

    def log_message(self, format, *args):
        # Omit query strings because member search terms may contain PII.
        status = args[1] if len(args) > 1 else "-"
        path = urlsplit(self.path).path
        sys.stderr.write(f"{_audit_client_ip(self)} {self.command} {path} {status}\n")

    def _json(self, status: int, body: dict):
        encoded = json.dumps(body, separators=(",", ":")).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Content-Length", str(len(encoded)))
        if getattr(self, "_retry_after", None):
            self.send_header("Retry-After", str(self._retry_after))
        self.end_headers()
        self.wfile.write(encoded)

    def _body(self) -> dict:
        content_type = self.headers.get("Content-Type", "").split(";", 1)[0].strip().lower()
        if content_type != "application/json":
            raise ApiError(415, "JSON content type is required")
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            raise ApiError(400, "Invalid content length") from None
        if length < 0 or length > MAX_BODY:
            raise ApiError(413, "Request body is too large")
        try:
            value = json.loads(self.rfile.read(length) or b"{}")
        except json.JSONDecodeError:
            raise ApiError(400, "Invalid JSON") from None
        if not isinstance(value, dict):
            raise ApiError(400, "JSON object required")
        return value

    def _same_origin(self) -> bool:
        origin = self.headers.get("Origin")
        if not origin:
            return False
        parsed = urlsplit(origin)
        scheme = self.headers.get("X-Forwarded-Proto", "https").split(",", 1)[0].strip().lower()
        host = self.headers.get("Host", "").strip().lower()
        return parsed.scheme.lower() == scheme and parsed.netloc.lower() == host and not parsed.path and not parsed.query and not parsed.fragment

    def _admin_login(self):
        body = self._body()
        email = body.get("email")
        password = body.get("password")
        if not isinstance(email, str) or not isinstance(password, str) or not email.strip() or not password or len(email) > 254 or len(password) > 1024:
            raise ApiError(400, "Email and password are required")
        ip = _audit_client_ip(self)
        _check_rate_limit("admin-login-ip", ip, 8, 900)
        _check_rate_limit("admin-login-email", email.strip().casefold(), 8, 900)
        _, payload = _auth_request(
            "POST", "/auth/v1/token?grant_type=password",
            body={"email": email.strip(), "password": password},
        )
        access_token = payload.get("access_token")
        refresh_token = payload.get("refresh_token")
        if not access_token or not refresh_token:
            raise ApiError(401, "Sign-in failed. Check your email and password. If this account normally uses Google, use Forgot password to set an admin password.")
        try:
            admin = _authenticate(f"Bearer {access_token}", enforce_mfa=False)
        except ApiError as error:
            if error.status in (401, 403):
                try:
                    _auth_request("POST", "/auth/v1/logout?scope=global", token=access_token, body={})
                except ApiError:
                    pass
            raise
        user = payload.get("user") or {}
        return 200, {
            "access_token": access_token,
            "refresh_token": refresh_token,
            "expires_at": payload.get("expires_at"),
            "expires_in": payload.get("expires_in"),
            "token_type": payload.get("token_type"),
            "user": {"id": admin["id"], "email": user.get("email")},
            "mfa_required": admin["mfa_required"],
        }

    def _admin_password_recovery(self):
        body = self._body()
        email = body.get("email")
        if not isinstance(email, str) or not email.strip() or len(email) > 254 or "@" not in email:
            raise ApiError(400, "Enter a valid email address")
        email = email.strip()
        ip = _audit_client_ip(self)
        _check_rate_limit("admin-recovery-ip", ip, 4, 3600)
        _check_rate_limit("admin-recovery-email", email.casefold(), 3, 3600)
        # The response intentionally does not reveal whether an account exists.
        try:
            _auth_request(
                "POST", "/auth/v1/recover?" + urlencode({"redirect_to": ADMIN_ORIGIN + "/"}),
                body={"email": email},
            )
        except ApiError as error:
            if error.status == 401:
                # Bad or disabled emails should not become an enumeration signal.
                return 200, {"ok": True}
            raise
        return 200, {"ok": True}

    def _dispatch(self):
        path = urlsplit(self.path).path
        if path == "/healthz" and self.command == "GET":
            return 200, {"status": "ok"}
        if path == "/api/admin/login" and self.command == "POST":
            return self._admin_login()
        if path == "/api/admin/password-recovery" and self.command == "POST":
            return self._admin_password_recovery()
        if path == "/api/admin/mfa/factors" and self.command == "GET":
            admin = _authenticate(self.headers.get("Authorization"), enforce_mfa=False)
            _, _, factors = _supabase(
                "POST", "/rest/v1/rpc/admin_list_mfa_factors", token=SUPABASE_SERVICE_ROLE_KEY,
                body={"p_admin_user_id": admin["id"]},
            )
            return 200, {"factors": factors if isinstance(factors, list) else []}
        admin = _authenticate(self.headers.get("Authorization"))

        if path == "/api/admin/me" and self.command == "GET":
            return 200, {"role": admin["role"], "permissions": _permissions_for_role(admin["role"])}

        if path == "/api/admin/health" and self.command == "GET":
            _require_permission(admin, "overview.read")
            database = "connected"
            try:
                _supabase(
                    "GET",
                    "/rest/v1/profiles?" + urlencode({"select": "id", "limit": "0"}),
                    token=SUPABASE_SERVICE_ROLE_KEY,
                )
            except ApiError:
                database = "unavailable"
            return 200, {
                "api": "available",
                "database": database,
                "database_health": "unmeasured",
                "definition": "Admin API response and a zero-row Supabase REST query; this is connectivity only, not host or PostgreSQL health.",
                "checked_at": datetime.now(timezone.utc).isoformat(),
            }

        if path == "/api/admin/barg" and self.command == "GET":
            _require_permission(admin, "barg.read")
            count_sources = {
                "profiles": ("barg_profiles", "barg_id"),
                "posts": ("barg_posts", "barg_id"),
                "comments": ("barg_comments", "barg_id"),
                "hashtags": ("barg_hashtags", "barg_id"),
                "locations": ("barg_locations", "barg_id"),
                "sync_runs": ("barg_sync_runs", "barg_id"),
                "profile_post_links": ("barg_profile_post_sources", "barg_id"),
                "post_hashtag_links": ("barg_post_hashtags", "barg_post_id"),
                "related_hashtags": ("barg_hashtag_relations", "barg_source_hashtag_ref"),
                "location_post_links": ("barg_location_posts", "barg_post_id"),
            }
            counts = {
                name: _count_rows(table, column)
                for name, (table, column) in count_sources.items()
            }
            profiles = _barg_rows(
                "barg_profiles",
                "barg_id,barg_username,barg_full_name,barg_profile_url,barg_biography,"
                "barg_followers_count,barg_follows_count,barg_posts_count,barg_is_verified,"
                "barg_is_private,barg_is_business_account,barg_sync_status,barg_synced_at",
                "barg_synced_at.desc.nullslast",
            )
            posts = _barg_rows(
                "barg_posts",
                "barg_id,barg_owner_username,barg_owner_full_name,barg_type,barg_caption,"
                "barg_timestamp,barg_likes_count,barg_comments_count,barg_url,barg_location_name",
                "barg_timestamp.desc.nullslast",
            )
            comments = _barg_rows(
                "barg_comments",
                "barg_id,barg_post_id,barg_text,barg_author_username,barg_author_full_name,"
                "barg_likes_count,barg_replies_count,barg_timestamp",
                "barg_timestamp.desc.nullslast",
            )
            hashtags = _barg_rows(
                "barg_hashtags",
                "barg_id,barg_name,barg_posts_count,barg_posts_per_day,barg_difficulty,barg_updated_at",
                "barg_posts_count.desc.nullslast",
            )
            locations = _barg_rows(
                "barg_locations",
                "barg_id,barg_name,barg_category,barg_city,barg_price_range,barg_website,barg_updated_at",
                "barg_updated_at.desc.nullslast",
            )
            sync_runs = _barg_rows(
                "barg_sync_runs",
                "barg_id,barg_result_type,barg_status,barg_started_at,barg_finished_at,barg_item_count",
                "barg_started_at.desc.nullslast",
            )
            return 200, {
                "counts": counts,
                "profiles": profiles,
                "posts": posts,
                "comments": comments,
                "hashtags": hashtags,
                "locations": locations,
                "sync_runs": sync_runs,
                "checked_at": datetime.now(timezone.utc).isoformat(),
                "privacy_note": "Curated BARG fields only; raw payloads, contact/location details, and scraper inputs are excluded.",
            }

        if path == "/api/admin/verification/overview" and self.command == "GET":
            _require_permission(admin, "verification.read")
            return 200, {
                "status": "unavailable",
                "reason": "No production verification request table, provider, or aggregate RPC is installed.",
                "checked_at": datetime.now(timezone.utc).isoformat(),
            }

        if path == "/api/admin/intelligence/overview" and self.command == "GET":
            _require_permission(admin, "intelligence.read")
            return 200, {
                "status": "unavailable",
                "reason": "APie aggregate tables and production RPC are not installed.",
                "checked_at": datetime.now(timezone.utc).isoformat(),
            }

        if path == "/api/admin/personality/overview" and self.command == "GET":
            _require_permission(admin, "personality.read")
            return 200, {
                "status": "unavailable",
                "reason": "Personality aggregate tables and production RPC are not installed; individual answers remain private.",
                "checked_at": datetime.now(timezone.utc).isoformat(),
            }

        if path == "/api/admin/app-config" and self.command == "GET":
            _require_permission(admin, "overview.read")
            status, _, flags = _supabase(
                "GET", "/rest/v1/app_remote_config?select=*&order=key.asc",
                token=SUPABASE_SERVICE_ROLE_KEY,
            )
            if status != 200 or not isinstance(flags, list):
                raise ApiError(503, "Could not load app remote configuration")
            return 200, {"flags": flags}

        if path == "/api/admin/app-config" and self.command == "POST":
            _require_permission(admin, "admin.roles.manage")
            body = self._read_json()
            key = str(body.get("key") or "").strip()
            if not key or not re.fullmatch(r"[a-z0-9_]{2,64}", key):
                raise ApiError(400, "Invalid feature flag key")
            enabled = bool(body.get("enabled"))
            value_text = str(body.get("value_text") or "")[:500]
            status, _, updated = _supabase(
                "PATCH",
                f"/rest/v1/app_remote_config?key=eq.{urllib.parse.quote(key)}",
                token=SUPABASE_SERVICE_ROLE_KEY,
                body={
                    "enabled": enabled,
                    "value_text": value_text,
                    "updated_at": datetime.now(timezone.utc).isoformat(),
                },
                extra_headers={"Prefer": "return=representation"},
            )
            if status not in (200, 204):
                raise ApiError(status, "Could not update feature flag")
            return 200, {"ok": True, "key": key, "enabled": enabled, "rows": updated}

        if path == "/api/admin/overview" and self.command == "GET":
            _require_permission(admin, "overview.read")
            _, _, result = _supabase(
                "POST", "/rest/v1/rpc/admin_dashboard_overview",
                token=SUPABASE_SERVICE_ROLE_KEY, body={},
            )
            if not isinstance(result, dict) or not isinstance(result.get("metrics"), dict):
                raise ApiError(503, "The reviewed admin metrics migration is not available")
            # The overview RPC is deliberately aggregate-only. Still, return
            # each aggregate only to roles that need that data category.
            permissions = ADMIN_ROLE_PERMISSIONS.get(admin["role"], set())
            if "*" not in permissions:
                member_metrics = {
                    "auth_accounts", "deleted_accounts", "profile_records", "linked_profiles",
                    "unmatched_profiles", "auth_without_profile", "registrations_7d",
                    "registrations_30d", "suspended_profiles", "verified_flags", "unverified_profiles",
                }
                report_metrics = {"open_reports"}
                analytics_metrics = {
                    "swipes", "conversations", "messages", "unlinked_messages",
                    "community_posts", "media_metadata",
                }
                allowed_metrics = set()
                if "members.read" in permissions:
                    allowed_metrics.update(member_metrics)
                if "reports.read" in permissions:
                    allowed_metrics.update(report_metrics)
                if "analytics.read" in permissions:
                    allowed_metrics.update(analytics_metrics)
                result["metrics"] = {
                    key: value for key, value in result["metrics"].items()
                    if key in allowed_metrics
                }
                if "members.read" not in permissions:
                    result["growth"] = []
            return 200, result

        if path == "/api/admin/users" and self.command == "GET":
            _require_permission(admin, "members.read")
            args = parse_qs(urlsplit(self.path).query)
            search = args.get("q", [""])[0].strip()[:80]
            search = re.sub(r"[^\w@.+\- ]", "", search, flags=re.UNICODE).strip()
            status = args.get("status", ["all"])[0]
            if status not in {"all", "active", "suspended", "verified"}:
                raise ApiError(400, "Invalid member status filter")
            try:
                limit = min(max(int(args.get("limit", ["25"])[0]), 1), 100)
                offset = min(max(int(args.get("offset", ["0"])[0]), 0), 50000)
            except ValueError:
                raise ApiError(400, "Invalid pagination") from None
            _, _, result = _supabase(
                "POST", "/rest/v1/rpc/admin_member_directory",
                token=SUPABASE_SERVICE_ROLE_KEY,
                body={"p_query": search, "p_status": status, "p_limit": limit, "p_offset": offset},
            )
            if not isinstance(result, dict) or not isinstance(result.get("users"), list):
                raise ApiError(503, "The reviewed member directory migration is not available")
            return 200, result

        user_match = re.fullmatch(r"/api/admin/users/([0-9a-fA-F-]{36})", path)
        if user_match and self.command == "GET":
            _require_permission(admin, "members.read")
            user_id = user_match.group(1)
            _, _, profile = _supabase(
                "POST", "/rest/v1/rpc/admin_member_360",
                token=SUPABASE_SERVICE_ROLE_KEY, body={"p_user_id": user_id},
            )
            if not isinstance(profile, dict) or not profile.get("account"):
                raise ApiError(404, "Member was not found or is not linked to an active Auth account")
            if "members.profile.read" not in ADMIN_ROLE_PERMISSIONS.get(admin["role"], set()) and admin["role"] != "SUPER_ADMIN":
                profile["fields"] = {
                    key: {
                        "value": None,
                        "classification": "PRIVATE / RESTRICTED",
                        "note": "This administrator role does not have profile-field access.",
                    }
                    for key in profile.get("fields", {})
                }
            return 200, {"user": profile}

        if path == "/api/admin/reports" and self.command == "GET":
            _require_permission(admin, "reports.read")
            query_args = dict(__import__("urllib.parse", fromlist=["parse_qsl"]).parse_qsl(urlsplit(self.path).query))
            status = query_args.get("status", "open")
            if status not in {"open", "resolved", "dismissed"}:
                raise ApiError(400, "Invalid report status")
            query = urlencode({
                "select": "id,category,details,status,created_at,reporter_id,reported_user_id",
                "status": f"eq.{status}",
                "order": "created_at.desc",
                "limit": "50",
            })
            _, _, reports = _supabase("GET", f"/rest/v1/user_reports?{query}", token=SUPABASE_SERVICE_ROLE_KEY)
            return 200, {"reports": reports or []}

        if path == "/api/admin/support-tickets" and self.command == "GET":
            args = parse_qs(urlsplit(self.path).query)
            status = args.get("status", ["open"])[0]
            queue = args.get("queue", ["general"])[0]
            if status not in {"open", "in_progress", "resolved"}:
                raise ApiError(400, "Invalid support ticket status")
            if queue not in {"general", "priority"}:
                raise ApiError(400, "Invalid support ticket queue")
            if queue == "priority":
                _require_permission(admin, "child_safety.read")
                filters = {"priority": "eq.urgent"}
            else:
                _require_permission(admin, "support.read")
                filters = {
                    "age_band": "neq.under_18",
                    "category": "neq.child_safety",
                }
            query = urlencode({
                "select": "id,user_id,subject,category,account_context,age_band,priority,message,status,created_at,updated_at",
                "status": f"eq.{status}",
                "order": "updated_at.desc",
                "limit": "50",
                **filters,
            })
            _, _, tickets = _supabase(
                "GET",
                f"/rest/v1/support_tickets?{query}",
                token=SUPABASE_SERVICE_ROLE_KEY,
            )
            return 200, {"tickets": tickets or [], "queue": queue, "status": status}

        support_ticket_match = re.fullmatch(
            r"/api/admin/support-tickets/([0-9a-fA-F-]{36})", path
        )
        if support_ticket_match and self.command == "GET":
            _require_permission(admin, "support.read")
            ticket_id = support_ticket_match.group(1)
            ticket_query = urlencode({
                "select": "id,user_id,subject,category,account_context,age_band,priority,message,status,created_at,updated_at",
                "id": f"eq.{ticket_id}",
                "limit": "1",
            })
            _, _, ticket_rows = _supabase(
                "GET",
                f"/rest/v1/support_tickets?{ticket_query}",
                token=SUPABASE_SERVICE_ROLE_KEY,
            )
            if not ticket_rows:
                raise ApiError(404, "Support ticket was not found")
            ticket = ticket_rows[0]
            if ticket.get("priority") == "urgent":
                if not _has_permission(admin, "child_safety.read"):
                    raise ApiError(404, "Support ticket was not found")
            messages_query = urlencode({
                "select": "id,ticket_id,sender_id,sender_type,message,created_at",
                "ticket_id": f"eq.{ticket_id}",
                "order": "created_at.asc,id.asc",
            })
            _, _, messages = _supabase(
                "GET",
                f"/rest/v1/support_ticket_messages?{messages_query}",
                token=SUPABASE_SERVICE_ROLE_KEY,
            )
            return 200, {"ticket": ticket, "messages": messages or []}

        support_reply_match = re.fullmatch(
            r"/api/admin/support-tickets/([0-9a-fA-F-]{36})/replies", path
        )
        if support_reply_match and self.command == "POST":
            _require_permission(admin, "support.reply")
            ticket_id = support_reply_match.group(1)
            ticket_query = urlencode({
                "select": "user_id,priority",
                "id": f"eq.{ticket_id}",
                "limit": "1",
            })
            _, _, ticket_rows = _supabase(
                "GET",
                f"/rest/v1/support_tickets?{ticket_query}",
                token=SUPABASE_SERVICE_ROLE_KEY,
            )
            if not ticket_rows:
                raise ApiError(404, "Support ticket was not found")
            if ticket_rows[0].get("priority") == "urgent":
                if not _has_permission(admin, "child_safety.reply"):
                    raise ApiError(404, "Support ticket was not found")
            body = self._body()
            message = body.get("message")
            status = body.get("status", "in_progress")
            if (
                set(body) - {"message", "status"}
                or not isinstance(message, str)
                or not 2 <= len(message.strip()) <= 2000
                or status not in {"open", "in_progress", "resolved"}
            ):
                raise ApiError(400, "Provide a valid reply and ticket status")
            _check_rate_limit("support-ticket-reply", admin["id"], 30, 60)
            request_id = str(uuid.uuid4())
            _, _, result = _supabase(
                "POST",
                "/rest/v1/rpc/admin_reply_support_ticket_v1",
                token=SUPABASE_SERVICE_ROLE_KEY,
                body={
                    "p_ticket_id": ticket_id,
                    "p_admin_user_id": admin["id"],
                    "p_message": message.strip(),
                    "p_status": status,
                    "p_request_id": request_id,
                },
            )
            if not result or result.get("ok") is not True:
                if isinstance(result, dict) and result.get("reason") == "not_found":
                    raise ApiError(404, "Support ticket was not found")
                raise ApiError(502, "Could not save the HelpDesk reply")
            return 200, {"ok": True, "request_id": request_id}

        if path == "/api/admin/audit" and self.command == "GET":
            _require_permission(admin, "audit.read")
            args = parse_qs(urlsplit(self.path).query)
            try:
                limit = min(max(int(args.get("limit", ["50"])[0]), 1), 100)
                offset = min(max(int(args.get("offset", ["0"])[0]), 0), 50000)
            except ValueError:
                raise ApiError(400, "Invalid pagination") from None
            query = urlencode({"select": "id,request_id,admin_user_id,action,target_user_id,target_report_id,previous_state,new_state,result,reason,created_at", "order": "created_at.desc"})
            _, headers, entries = _supabase(
                "GET", f"/rest/v1/admin_audit_logs?{query}", token=SUPABASE_SERVICE_ROLE_KEY,
                headers={"Range-Unit": "items", "Range": f"{offset}-{offset + limit - 1}", "Prefer": "count=exact"},
            )
            try:
                total = int(headers.get("Content-Range", "").rsplit("/", 1)[1])
            except (IndexError, ValueError):
                total = len(entries or [])
            return 200, {"entries": entries or [], "total": total, "limit": limit, "offset": offset}

        user_match = re.fullmatch(r"/api/admin/users/([0-9a-fA-F-]{36})", path)
        if user_match and self.command == "PATCH":
            _require_permission(admin, "members.manage")
            user_id = user_match.group(1)
            body = self._body()
            changed_fields = {
                field: body[field]
                for field in ("is_suspended", "is_verified")
                if isinstance(body.get(field), bool)
            }
            reason = _admin_reason(body)
            if not changed_fields or any(
                field in body and field not in changed_fields
                for field in ("is_suspended", "is_verified")
            ) or set(body) - {"is_suspended", "is_verified", "reason"} or len(changed_fields) > 1:
                raise ApiError(400, "Only one supported status change and its reason can be submitted")
            _check_rate_limit("admin-mutation", admin["id"], 30, 60)
            request_id = str(uuid.uuid4())
            auth_ban_changed = "is_suspended" in changed_fields
            if auth_ban_changed:
                _, _, target_admin = _supabase(
                    "GET",
                    "/rest/v1/admin_users?" + urlencode({"select": "user_id", "user_id": f"eq.{user_id}", "limit": "1"}),
                    token=SUPABASE_SERVICE_ROLE_KEY,
                )
                if target_admin:
                    raise ApiError(409, "Administrator accounts cannot be suspended from member management")
                # A profile flag alone does not stop authentication. Apply the
                # Supabase Auth ban/unban too, keeping service-role access here.
                _supabase(
                    "PUT",
                    f"/auth/v1/admin/users/{user_id}",
                    token=SUPABASE_SERVICE_ROLE_KEY,
                    body={"ban_duration": "876000h" if changed_fields["is_suspended"] else "none"},
                )
            query = urlencode({"id": f"eq.{user_id}"})
            try:
                if auth_ban_changed:
                    _, _, suspension = _supabase(
                        "POST",
                        "/rest/v1/rpc/admin_set_member_suspension",
                        token=SUPABASE_SERVICE_ROLE_KEY,
                        body={"p_user_id": user_id, "p_suspended": changed_fields["is_suspended"],
                              "p_admin_user_id": admin["id"], "p_request_id": request_id,
                              "p_reason": reason},
                    )
                    if not suspension or suspension.get("ok") is not True:
                        raise ApiError(404, "Member was not found or its state changed")
                    updated = [suspension]
                else:
                    _, _, verification = _supabase(
                        "POST", "/rest/v1/rpc/admin_set_member_verification",
                        token=SUPABASE_SERVICE_ROLE_KEY,
                        body={"p_user_id": user_id, "p_verified": changed_fields["is_verified"],
                              "p_admin_user_id": admin["id"], "p_request_id": request_id,
                              "p_reason": reason},
                    )
                    if not verification or verification.get("ok") is not True:
                        raise ApiError(404, "Member was not found or its state changed")
                    updated = [verification]
            except ApiError:
                if auth_ban_changed:
                    try:
                        _supabase(
                            "PUT",
                            f"/auth/v1/admin/users/{user_id}",
                            token=SUPABASE_SERVICE_ROLE_KEY,
                            body={"ban_duration": "none" if changed_fields["is_suspended"] else "876000h"},
                        )
                    except ApiError:
                        pass
                raise
            if not updated:
                if auth_ban_changed:
                    try:
                        _supabase(
                            "PUT",
                            f"/auth/v1/admin/users/{user_id}",
                            token=SUPABASE_SERVICE_ROLE_KEY,
                            body={"ban_duration": "none" if changed_fields["is_suspended"] else "876000h"},
                        )
                    except ApiError:
                        pass
                raise ApiError(404, "Member was not found")
            return 200, {"ok": True, "request_id": request_id}

        report_match = re.fullmatch(r"/api/admin/reports/([0-9a-fA-F-]{36})", path)
        if report_match and self.command == "PATCH":
            _require_permission(admin, "reports.manage")
            report_id = report_match.group(1)
            body = self._body()
            status = body.get("status")
            if status not in {"resolved", "dismissed"}:
                raise ApiError(400, "Invalid report status")
            reason = _admin_reason(body)
            if set(body) != {"status", "reason"}:
                raise ApiError(400, "Only report status and its reason can be submitted")
            _check_rate_limit("admin-mutation", admin["id"], 30, 60)
            request_id = str(uuid.uuid4())
            _, _, result = _supabase(
                "POST", "/rest/v1/rpc/admin_set_report_status",
                token=SUPABASE_SERVICE_ROLE_KEY,
                body={"p_report_id": report_id, "p_status": status,
                      "p_admin_user_id": admin["id"], "p_request_id": request_id,
                      "p_reason": reason},
            )
            if not result or result.get("ok") is not True:
                if result and result.get("reason") == "already_processed":
                    raise ApiError(409, "This report has already been processed")
                raise ApiError(404, "Report was not found")
            return 200, {"ok": True, "request_id": request_id}

        if path == "/api/admin/roles" and self.command == "GET":
            _require_permission(admin, "admin.roles.manage")
            _, _, assignments = _supabase(
                "POST", "/rest/v1/rpc/admin_list_role_assignments",
                token=SUPABASE_SERVICE_ROLE_KEY,
                body={"p_requesting_admin_id": admin["id"]},
            )
            return 200, {"roles": assignments if isinstance(assignments, list) else [], "role_names": list(ADMIN_ROLE_NAMES)}

        role_match = re.fullmatch(r"/api/admin/roles/([0-9a-fA-F-]{36})", path)
        if role_match and self.command == "PATCH":
            _require_permission(admin, "admin.roles.manage")
            body = self._body()
            role = body.get("role")
            reason = _admin_reason(body)
            if role not in ADMIN_ROLE_NAMES or set(body) != {"role", "reason"}:
                raise ApiError(400, "Select a supported administrator role and provide a reason")
            _check_rate_limit("admin-mutation", admin["id"], 30, 60)
            request_id = str(uuid.uuid4())
            _, _, result = _supabase(
                "POST", "/rest/v1/rpc/admin_set_role",
                token=SUPABASE_SERVICE_ROLE_KEY,
                body={"p_target_admin_id": role_match.group(1), "p_role": role,
                      "p_admin_user_id": admin["id"], "p_request_id": request_id,
                      "p_reason": reason},
            )
            if not result or result.get("ok") is not True:
                reason_code = result.get("reason") if isinstance(result, dict) else None
                if reason_code == "last_super_admin":
                    raise ApiError(409, "The last Super Admin cannot be demoted")
                raise ApiError(404, "Administrator account or role was not found")
            return 200, {"ok": True, "request_id": request_id}

        raise ApiError(404, "Endpoint not found")

    def do_GET(self):
        self._handle()

    def do_POST(self):
        self._handle()

    def do_PATCH(self):
        self._handle()

    def _handle(self):
        try:
            if self.command in {"POST", "PATCH"} and not self._same_origin():
                raise ApiError(403, "Same-origin request required")
            status, body = self._dispatch()
            self._json(status, body)
        except ApiError as error:
            self._retry_after = error.retry_after
            self._json(error.status, {"error": str(error)})
        except Exception:
            self._json(500, {"error": "Vyom backend request failed"})


if __name__ == "__main__":
    httpd = ThreadingHTTPServer((HOST, PORT), Handler)
    print(f"Vyom admin API listening on {HOST}:{PORT}", flush=True)
    httpd.serve_forever()
