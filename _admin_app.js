(() => {
  'use strict';

  const config = window.VYOM_ADMIN_CONFIG || {};
  const supabaseUrl = String(config.supabaseUrl || '').replace(/\/$/, '');
  const publishableKey = String(config.supabasePublishableKey || '');
  const apiBase = String(config.apiBaseUrl || window.location.origin).replace(/\/$/, '');
  const sessionKey = 'vyom-admin-session';
  const pageSize = 25;
  const $ = (selector) => document.querySelector(selector);
  const loginView = $('#login-view');
  const adminView = $('#admin-view');
  const loginForm = $('#login-form');
  const loginButton = $('#login-button');
  const loginError = $('#login-error');
  const loadingView = $('#loading-view');
  const pageError = $('#page-error');
  const toastElement = $('#toast');
  const panels = { overview: $('#overview-panel'), controls: $('#controls-panel'), programs: $('#programs-panel'), barg: $('#barg-panel'), users: $('#users-panel'), verification: $('#verification-panel'), intelligence: $('#intelligence-panel'), personality: $('#personality-panel'), reports: $('#reports-panel'), support: $('#support-panel'), audit: $('#audit-panel'), storage: $('#storage-panel'), roles: $('#roles-panel') };
  const TAB_PERMISSIONS = { overview: 'overview.read', controls: 'overview.read', programs: 'overview.read', barg: 'barg.read', users: 'members.read', verification: 'verification.read', intelligence: 'intelligence.read', personality: 'personality.read', reports: 'reports.read', support: 'support.read', audit: 'audit.read', storage: 'storage.read', roles: 'admin.roles.manage' };
  const IDLE_TIMEOUT_MS = 30 * 60 * 1000;
  const ABSOLUTE_TIMEOUT_MS = 12 * 60 * 60 * 1000;

  let session = readSession();
  let currentTab = 'overview';
  let overview = {};
  let systemHealth = null;
  let adminContext = null;
  let users = [];
  let reports = [];
  let reportsState = 'restricted';
  let supportTickets = [];
  let supportQueue = 'general';
  let selectedSupportTicketId = null;
  let memberTotal = 0;
  let memberOffset = 0;
  let auditEntries = [];
  let auditTotal = 0;
  let auditOffset = 0;
  let bargOverview = {};
  let apieOverview = {};
  let personalityOverview = {};
  let storagePageTokens = [null];
  let storagePageIndex = 0;
  let mfaPending = null;
  let recoveryAccessToken = null;
  let sessionExpiryTimer;
  let bargRefreshTimer;
  let bargLoading = false;
  let searchTimer;
  let toastTimer;

  function readSession() {
    try { return JSON.parse(sessionStorage.getItem(sessionKey) || 'null'); }
    catch (_) { try { sessionStorage.removeItem(sessionKey); } catch (_) {} return null; }
  }
  function saveSession(value) {
    const now = Date.now();
    session = { ...value, session_started_at: value.session_started_at || session?.session_started_at || now, last_activity_at: now };
    sessionStorage.setItem(sessionKey, JSON.stringify(session));
    scheduleSessionExpiry();
  }
  function clearSession() { session = null; sessionStorage.removeItem(sessionKey); window.clearTimeout(sessionExpiryTimer); window.clearInterval(bargRefreshTimer); bargRefreshTimer = null; }
  function scheduleSessionExpiry() {
    window.clearTimeout(sessionExpiryTimer);
    if (!session) return;
    const now = Date.now();
    const idleAt = Number(session.last_activity_at || now) + IDLE_TIMEOUT_MS;
    const absoluteAt = Number(session.session_started_at || now) + ABSOLUTE_TIMEOUT_MS;
    sessionExpiryTimer = window.setTimeout(() => { signOut(); showToast('Admin session expired. Sign in again.'); }, Math.max(1000, Math.min(idleAt, absoluteAt) - now));
  }
  function recordActivity() {
    if (!session) return;
    session.last_activity_at = Date.now();
    sessionStorage.setItem(sessionKey, JSON.stringify(session));
    scheduleSessionExpiry();
  }
  function escapeHtml(value) {
    return String(value ?? '').replace(/[&<>"']/g, (char) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[char]);
  }
  function setLoginError(message) { loginError.textContent = message; loginError.hidden = !message; }
  function setPageError(message) { pageError.textContent = message; pageError.hidden = !message; }
  function panelError(error, feature) {
    if (error?.status === 404) return `${feature} is not connected on the production admin API yet.`;
    return error?.message || `Could not load ${feature.toLowerCase()}.`;
  }
  function showToast(message, isError = false) {
    toastElement.textContent = message;
    toastElement.classList.toggle('error', isError);
    toastElement.classList.add('visible');
    window.clearTimeout(toastTimer);
    toastTimer = window.setTimeout(() => toastElement.classList.remove('visible'), 2800);
  }
  function hasPermission(permission) {
    const permissions = new Set(adminContext?.permissions || []);
    return permissions.has('*') || permissions.has(permission);
  }

  async function parseResponse(response) {
    const text = await response.text();
    let payload = {};
    if (text) { try { payload = JSON.parse(text); } catch (_) {} }
    if (!response.ok) {
      const message = payload.error_description || payload.msg || payload.error || payload.message;
      const error = new Error(message || `Request failed (${response.status}).`);
      error.status = response.status;
      throw error;
    }
    return payload;
  }
  async function authRequest(path, body, token, method = 'POST') {
    if (!supabaseUrl || !publishableKey) throw new Error('Admin web configuration is missing.');
    const headers = { apikey: publishableKey, 'Content-Type': 'application/json' };
    if (token) headers.Authorization = `Bearer ${token}`;
    return parseResponse(await fetch(`${supabaseUrl}/auth/v1/${path}`, { method, headers, body: body === undefined ? undefined : JSON.stringify(body), cache: 'no-store' }));
  }
  function normalizeSession(payload) {
    const now = Math.floor(Date.now() / 1000);
    return { access_token: payload.access_token, refresh_token: payload.refresh_token, expires_at: payload.expires_at || now + Number(payload.expires_in || 3600), user: payload.user || session?.user || null, mfa_required: payload.mfa_required ?? session?.mfa_required ?? false };
  }
  async function accessToken() {
    if (!session?.access_token || !session?.refresh_token) throw new Error('Your session expired. Please sign in again.');
    const now = Date.now();
    if (now - Number(session.last_activity_at || now) >= IDLE_TIMEOUT_MS || now - Number(session.session_started_at || now) >= ABSOLUTE_TIMEOUT_MS) {
      await signOut();
      throw new Error('Admin session expired. Please sign in again.');
    }
    recordActivity();
    if (Number(session.expires_at || 0) > Math.floor(Date.now() / 1000) + 45) return session.access_token;
    try {
      saveSession(normalizeSession(await authRequest('token?grant_type=refresh_token', { refresh_token: session.refresh_token })));
      return session.access_token;
    } catch (_) {
      clearSession(); showLogin('Your session expired. Please sign in again.');
      throw new Error('Your session expired. Please sign in again.');
    }
  }
  async function apiRequest(path, options = {}) {
    const token = await accessToken();
    const headers = { Accept: 'application/json', Authorization: `Bearer ${token}` };
    if (options.body) headers['Content-Type'] = 'application/json';
    const response = await fetch(`${apiBase}${path}`, { method: options.method || 'GET', headers, body: options.body ? JSON.stringify(options.body) : undefined, cache: 'no-store' });
    try { return await parseResponse(response); }
    catch (error) {
      if (response.status === 401) { clearSession(); showLogin('Your session expired. Please sign in again.'); }
      throw error;
    }
  }
  function showLogin(message = '') { loginView.hidden = false; adminView.hidden = true; loadingView.hidden = true; setLoginError(message); }
  function showAdmin() { loginView.hidden = true; adminView.hidden = false; loadingView.hidden = true; }

  async function verifyAdmin() {
    await refreshSystemHealth();
    adminContext = await apiRequest('/api/admin/me');
    applyRolePermissions();
    updateMfaButton(session?.mfa_required === true);
    return true;
  }

  function applyRolePermissions() {
    const permissions = new Set(adminContext?.permissions || []);
    document.querySelectorAll('.nav-button[data-permission]').forEach((button) => {
      button.hidden = !permissions.has('*') && !permissions.has(button.dataset.permission);
    });
    document.querySelectorAll('[data-admin-permission]').forEach((element) => {
      element.hidden = !permissions.has('*') && !permissions.has(element.dataset.adminPermission);
    });
    document.querySelectorAll('[data-go]').forEach((button) => {
      const required = TAB_PERMISSIONS[button.dataset.go];
      button.hidden = Boolean(required && !permissions.has('*') && !permissions.has(required));
    });
    const rows = [
      ['SUPER_ADMIN', 'All configured admin scopes; role changes and infrastructure actions remain audited.'],
      ['ADMIN', 'Overview, member actions, reports, HelpDesk, child-safety queue, audit, analytics, BARG data, and storage read.'],
      ['OPERATIONS_MANAGER', 'Overview, analytics, infrastructure read, BARG data, and storage read.'],
      ['USER_SUPPORT', 'Overview, member and report read, and standard HelpDesk tickets and replies.'],
      ['MODERATOR', 'Overview and report review actions.'],
      ['VERIFICATION_REVIEWER', 'Overview, linked member read, and verification status.'],
      ['ANALYST', 'Overview, aggregate analytics, and curated BARG data.'],
      ['INFRASTRUCTURE_OPERATOR', 'Overview, infrastructure operations, and storage read.'],
      ['READ_ONLY_AUDITOR', 'Overview and append-only admin audit read.'],
    ];
    $('#role-reference-list').innerHTML = rows.map(([role, scope]) => `<span>${escapeHtml(role)}</span><b>${escapeHtml(scope)}</b>`).join('');
    const currentTabPermission = TAB_PERMISSIONS[currentTab];
    if (currentTabPermission && !permissions.has('*') && !permissions.has(currentTabPermission)) showTab('overview');
  }

  async function refreshSystemHealth() {
    try {
      const result = await apiRequest('/api/admin/health');
      renderSystemHealth(result);
      return result;
    } catch (error) {
      if (error?.status === 404) {
        try {
          await apiRequest('/api/admin/overview');
          renderSystemHealth({ api: 'available', database: 'unknown' });
          return null;
        } catch (fallbackError) {
          if (fallbackError?.status === 401 || fallbackError?.status === 403) throw fallbackError;
        }
      } else if (error?.status === 401 || error?.status === 403) {
        throw error;
      }
      renderSystemHealth({ api: 'unavailable', database: 'unavailable' });
      return null;
    }
  }

  function renderSystemHealth(result) {
    systemHealth = result;
    const apiResponding = result?.api === 'available' || result?.api === 'healthy';
    const databaseConnected = result?.database === 'connected' || result?.database === 'healthy';
    const healthy = apiResponding && databaseConnected;
    const label = healthy ? 'Admin API & Supabase REST connected' : apiResponding && result?.database === 'unknown' ? 'Connectivity check unavailable' : apiResponding ? 'Supabase REST connection unavailable' : 'System connection unavailable';
    const detail = healthy ? 'REST connectivity checked · PostgreSQL and host health unmeasured' : apiResponding && result?.database === 'unknown' ? 'Admin API responds · Supabase check unavailable' : apiResponding ? 'Admin API responds · Supabase REST query failed' : 'Connectivity check could not complete';
    const pill = $('#system-health-pill');
    pill.classList.toggle('degraded', !healthy);
    $('#system-health-label').textContent = label;
    $('#side-health-label').textContent = healthy ? 'Connectivity confirmed' : 'Connection unavailable';
    $('#side-health-detail').textContent = detail;
    $('#side-health-dot').classList.toggle('degraded', !healthy);
  }

  async function loadData() {
    setPageError('');
    loadingView.hidden = false;
    Object.values(panels).forEach((panel) => { panel.hidden = true; });
    try {
      await accessToken();
      const healthCheck = refreshSystemHealth();
      const reportRequest = hasPermission('reports.read')
        ? apiRequest(`/api/admin/reports?status=${encodeURIComponent($('#report-filter').value || 'open')}&limit=50`)
          .then((result) => ({ state: 'available', result }))
          .catch((error) => ({ state: 'unavailable', error }))
        : Promise.resolve({ state: 'restricted' });
      const [overviewResult, reportsResult] = await Promise.all([
        apiRequest('/api/admin/overview'), reportRequest,
      ]);
      await healthCheck;
      overview = overviewResult;
      reportsState = reportsResult.state;
      reports = Array.isArray(reportsResult.result?.reports) ? reportsResult.result.reports : [];
      if (reportsResult.error?.status === 401) throw reportsResult.error;
      renderOverview(); renderReports(); updateReportCount();
    } catch (error) {
      if (!session) return;
      setPageError(error.message || 'Could not load admin data.');
    } finally {
      loadingView.hidden = true;
      if (session) showTab(currentTab);
    }
  }
  function formatDate(value, compact = false) {
    if (!value) return '—';
    const date = new Date(value);
    if (Number.isNaN(date.getTime())) return '—';
    return new Intl.DateTimeFormat(undefined, compact ? { day: 'numeric', month: 'short' } : { day: '2-digit', month: 'short', year: 'numeric' }).format(date);
  }
  function formatDateTime(value) {
    if (!value) return 'Unavailable';
    const date = new Date(value);
    if (Number.isNaN(date.getTime())) return 'Unavailable';
    return new Intl.DateTimeFormat(undefined, { dateStyle: 'medium', timeStyle: 'short' }).format(date);
  }
  function formatCount(value) {
    const count = Number(value);
    return Number.isFinite(count) ? count.toLocaleString() : '—';
  }
  function safeHttpsUrl(value) {
    try {
      const parsed = new URL(String(value || ''));
      return parsed.protocol === 'https:' ? parsed.href : '';
    } catch (_) { return ''; }
  }
  function formatBytes(value) {
    const bytes = Number(value);
    if (!Number.isFinite(bytes) || bytes < 0) return '—';
    if (bytes < 1024) return `${bytes} B`;
    const units = ['KB', 'MB', 'GB'];
    let size = bytes / 1024, index = 0;
    while (size >= 1024 && index < units.length - 1) { size /= 1024; index += 1; }
    return `${size.toFixed(size >= 10 ? 0 : 1)} ${units[index]}`;
  }
  function renderOverview() {
    const metrics = overview.metrics || {};
    const visibleMetrics = ['auth_accounts', 'deleted_accounts', 'profile_records', 'linked_profiles', 'unmatched_profiles', 'auth_without_profile', 'registrations_7d', 'registrations_30d', 'suspended_profiles', 'verified_flags', 'unverified_profiles', 'open_reports', 'swipes', 'conversations', 'messages', 'unlinked_messages', 'community_posts', 'media_metadata'];
    visibleMetrics.forEach((key) => {
      const metric = metrics[key];
      const value = metric && metric.value !== null && metric.value !== undefined
        ? Number(metric.value).toLocaleString()
        : 'Unavailable';
      const valueNode = $(`#metric-${key}`);
      const metaNode = $(`#meta-${key}`);
      if (valueNode) valueNode.textContent = value;
      if (metaNode) {
        metaNode.textContent = metric
          ? `${metric.source || 'Source unavailable'} · ${metric.definition || 'Definition unavailable'} · ${metric.range || 'Range unavailable'} · Updated ${formatDateTime(metric.updated_at)}`
          : `Unavailable · ${!hasPermission(key === 'open_reports' ? 'reports.read' : ['swipes', 'conversations', 'messages', 'unlinked_messages', 'community_posts', 'media_metadata'].includes(key) ? 'analytics.read' : 'members.read') ? 'restricted for this role' : 'no verified source'}`;
      }
    });
    $('#data-updated').textContent = `Updated ${formatDateTime(overview.captured_at)}`;
    if (hasPermission('members.read')) renderGrowthChart(Array.isArray(overview.growth) ? overview.growth : []);
    else $('#growth-chart').innerHTML = '<div class="unavailable-state"><b>Restricted</b><p>Your role does not include registration analytics.</p></div>';
    renderIdentityDonut(metrics);
    renderEcosystemBarChart(metrics);
    $('#recent-reports').innerHTML = reportsState === 'available'
      ? reports.length ? reports.slice(0, 3).map((report) => reportCard(report, false)).join('') : emptyState('✓', 'All clear', 'No open safety reports right now.')
      : reportsState === 'restricted'
        ? emptyState('◈', 'Restricted', 'Your role does not include safety report access.')
        : emptyState('!', 'Unavailable', 'Safety report data could not be loaded.');
  }
  function renderGrowthChart(rows) {
    const width = 700, height = 210, left = 34, right = 12, top = 12, bottom = 28;
    const values = rows.map((row) => Math.max(0, Number(row.count || 0)));
    const max = Math.max(1, ...values);
    const plotW = width - left - right, plotH = height - top - bottom;
    const points = values.map((value, index) => ({ x: left + (values.length < 2 ? plotW / 2 : plotW * index / (values.length - 1)), y: top + plotH - (value / max) * plotH, value }));
    const path = points.map((point, index) => `${index ? 'L' : 'M'} ${point.x.toFixed(1)} ${point.y.toFixed(1)}`).join(' ');
    const baseline = top + plotH;
    const area = points.length ? `${path} L ${points[points.length - 1].x} ${baseline} L ${points[0].x} ${baseline} Z` : '';
    const grid = [0, .5, 1].map((fraction) => {
      const y = top + plotH * fraction;
      const label = Math.round(max * (1 - fraction));
      return `<line class="grid-line" x1="${left}" x2="${width - right}" y1="${y}" y2="${y}"/><text class="axis-label" x="0" y="${y + 3}">${label}</text>`;
    }).join('');
    const labels = points.map((point, index) => (index === 0 || index === points.length - 1 || index % 4 === 0) ? `<text class="axis-label" text-anchor="middle" x="${point.x}" y="${height - 5}">${escapeHtml(formatDate(rows[index]?.date, true))}</text>` : '').join('');
    const circles = points.map((point) => `<circle class="chart-point" cx="${point.x}" cy="${point.y}" r="3"/>`).join('');
    $('#growth-chart').innerHTML = `<svg viewBox="0 0 ${width} ${height}" role="img" aria-label="New member signups over the last fourteen days">${grid}<defs><linearGradient id="growthFill" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#326DBB" stop-opacity=".28"/><stop offset="1" stop-color="#326DBB" stop-opacity="0"/></linearGradient></defs><path class="area-fill" d="${area}"/><path class="area-line" stroke="#326DBB" d="${path}"/>${circles}${labels}</svg>`;
  }
  function renderIdentityDonut(metrics) {
    const el = $('#identity-donut-chart');
    if (!el) return;
    const linked = Math.max(0, Number(metrics.linked_profiles?.value || 0));
    const unmatched = Math.max(0, Number(metrics.unmatched_profiles?.value || 0));
    const authOnly = Math.max(0, Number(metrics.auth_without_profile?.value || 0));
    const total = linked + unmatched + authOnly;
    if (!total) {
      el.innerHTML = '<div class="unavailable-state"><b>No records yet</b><p>Identity counts will render once metrics load.</p></div>';
      return;
    }
    const r = 56, c = 2 * Math.PI * r;
    const parts = [
      { label: 'Auth-linked profiles', value: linked, color: '#326DBB' },
      { label: 'Unmatched / legacy profiles', value: unmatched, color: '#7c5cdb' },
      { label: 'Auth-only accounts', value: authOnly, color: '#10b981' },
    ];
    let offset = 0;
    const arcs = parts.map((p) => {
      const len = (p.value / total) * c;
      const seg = `<circle cx="70" cy="70" r="${r}" fill="none" stroke="${p.color}" stroke-width="18" stroke-dasharray="${len.toFixed(2)} ${(c - len).toFixed(2)}" stroke-dashoffset="${(-offset).toFixed(2)}" transform="rotate(-90 70 70)"/>`;
      offset += len;
      return seg;
    }).join('');
    const legend = parts.map((p) => `<div class="donut-legend-row"><span class="donut-dot" style="background:${p.color}"></span><span>${escapeHtml(p.label)}: <b>${p.value.toLocaleString()}</b></span></div>`).join('');
    el.innerHTML = `<svg width="140" height="140" viewBox="0 0 140 140" role="img" aria-label="Identity breakdown donut chart">${arcs}<text x="70" y="68" text-anchor="middle" font-size="20" font-weight="800" fill="#172033">${total.toLocaleString()}</text><text x="70" y="84" text-anchor="middle" font-size="10" fill="#64748b">TOTAL</text></svg><div class="donut-legend">${legend}</div>`;
  }
  function renderEcosystemBarChart(metrics) {
    const el = $('#ecosystem-bar-chart');
    if (!el) return;
    const items = [
      { label: 'Profiles', value: Number(metrics.profile_records?.value || 0) },
      { label: 'Swipes', value: Number(metrics.swipes?.value || 0) },
      { label: 'Conversations', value: Number(metrics.conversations?.value || 0) },
      { label: 'Messages', value: Number(metrics.messages?.value || 0) },
      { label: 'Community posts', value: Number(metrics.community_posts?.value || 0) },
      { label: 'Media metadata', value: Number(metrics.media_metadata?.value || 0) },
    ];
    const max = Math.max(1, ...items.map((i) => i.value));
    el.innerHTML = items.map((i) => {
      const pct = Math.max(2, Math.round((i.value / max) * 100));
      return `<div class="eco-bar-row"><div class="eco-bar-meta"><span>${escapeHtml(i.label)}</span><span>${i.value.toLocaleString()}</span></div><div class="eco-bar-track"><div class="eco-bar-fill" style="width:${pct}%"></div></div></div>`;
    }).join('');
  }
  async function loadAppConfig() {
    const grid = $('#controls-grid');
    const errEl = $('#controls-error');
    if (!grid) return;
    errEl.hidden = true;
    grid.innerHTML = '<div class="loading"><span class="spinner"></span>Loading live feature flags…</div>';
    try {
      const res = await apiRequest('/api/admin/app-config');
      const flags = Array.isArray(res.flags) ? res.flags : [];
      if (!flags.length) {
        grid.innerHTML = '<div class="unavailable-state"><b>No feature flags found</b><p>Add rows to public.app_remote_config.</p></div>';
        return;
      }
      grid.innerHTML = flags.map((flag) => {
        const key = escapeHtml(flag.key);
        const label = escapeHtml(String(flag.key || '').replaceAll('_', ' ').replace(/\b\w/g, (m) => m.toUpperCase()));
        const desc = escapeHtml(flag.description || 'Remote module switch');
        const checked = flag.enabled ? 'checked' : '';
        return `<article class="control-card"><div class="control-card-head"><h3>${label}</h3><label class="vyom-switch"><input type="checkbox" data-flag-key="${key}" ${checked} /><span class="vyom-slider"></span></label></div><p>${desc}</p><span class="control-key">${key}</span></article>`;
      }).join('');
      grid.querySelectorAll('input[data-flag-key]').forEach((input) => {
        input.addEventListener('change', async () => {
          const key = input.dataset.flagKey;
          const enabled = input.checked;
          input.disabled = true;
          try {
            await apiRequest('/api/admin/app-config', { method: 'POST', body: { key, enabled } });
            showToast(`${key} ${enabled ? 'enabled' : 'disabled'} live.`);
          } catch (error) {
            input.checked = !enabled;
            showToast(error.message || `Could not update ${key}.`, true);
          } finally {
            input.disabled = false;
          }
        });
      });
    } catch (error) {
      errEl.textContent = error.message || 'Could not load app remote configuration.';
      errEl.hidden = false;
      grid.innerHTML = '';
    }
  }
  function displayName(user) { return String(user.email || '').trim() || `Account ${String(user.id || '').slice(0, 8)}`; }
  function renderMembers() {
    $('#members-total').textContent = `${memberTotal.toLocaleString()} linked accounts`;
    $('#user-count').textContent = `Showing ${users.length ? memberOffset + 1 : 0}–${Math.min(memberOffset + users.length, memberTotal)} of ${memberTotal.toLocaleString()} linked accounts`;
    $('#page-number').textContent = `Page ${Math.floor(memberOffset / pageSize) + 1}`;
    $('#prev-page').disabled = memberOffset <= 0;
    $('#next-page').disabled = memberOffset + pageSize >= memberTotal;
    $('#users-empty').hidden = users.length > 0;
    $('#users-body').innerHTML = users.map((user) => {
      const name = displayName(user), suspended = user.is_suspended === true;
      return `<tr>
        <td><div class="member-info"><span class="member-avatar">${escapeHtml(name.slice(0, 1).toUpperCase())}</span><span><span class="member-name">${escapeHtml(name)}</span><span class="member-email">${escapeHtml(user.email_classification || 'UNAVAILABLE')}</span></span></div></td>
        <td><span class="profile-snippet"><b>Unavailable</b><small>Name and profile facts have no source marker</small></span></td>
        <td><span class="state-pill ${suspended ? 'suspended' : ''}">${suspended ? 'Suspended' : 'Not suspended'}</span>${user.is_verified_flag ? '<small class="member-email">Administrative verification flag</small>' : ''}</td>
        <td>${escapeHtml(formatDate(user.created_at))}</td>
        <td><div class="row-actions"><button class="row-action view" data-view-user="${escapeHtml(user.id)}">Details</button>${hasPermission('members.manage') ? `<button class="row-action ${suspended ? 'restore' : 'suspend'}" data-user-action="${suspended ? 'restore' : 'suspend'}" data-user-id="${escapeHtml(user.id)}">${suspended ? 'Restore' : 'Suspend'}</button>` : ''}</div></td>
      </tr>`;
    }).join('');
  }
  async function loadMembers(resetOffset = false) {
    if (resetOffset) memberOffset = 0;
    const params = new URLSearchParams({ limit: String(pageSize), offset: String(memberOffset), status: $('#status-filter').value || 'all', q: $('#user-search').value.trim() });
    $('#users-body').innerHTML = '<tr><td colspan="5"><div class="loading"><span class="spinner"></span>Loading linked accounts…</div></td></tr>';
    try {
      const result = await apiRequest(`/api/admin/users?${params.toString()}`);
      users = Array.isArray(result.users) ? result.users : [];
      memberTotal = Number(result.total || 0);
      renderMembers();
    } catch (error) { setPageError(error.message || 'Could not load member directory.'); }
  }
  function reportCard(report, includeActions = true) {
    const status = report.status || 'open';
    const details = String(report.details || '').trim();
    return `<article class="report-card"><div class="report-top"><span class="report-symbol">⚑</span><span class="report-title"><strong>${escapeHtml(report.category || 'Member report')}</strong><small>${escapeHtml(formatDate(report.created_at))} · ${escapeHtml(report.reported_user_id || 'Member ID unavailable')}</small></span><span class="report-status ${escapeHtml(status)}">${escapeHtml(status)}</span></div>${details ? `<p class="report-details">${escapeHtml(details)}</p>` : ''}${includeActions && hasPermission('reports.manage') && status === 'open' ? `<div class="report-actions"><button class="small-button" data-report-action="dismissed" data-report-id="${escapeHtml(report.id)}">Dismiss</button><button class="small-button resolve" data-report-action="resolved" data-report-id="${escapeHtml(report.id)}">Resolve</button></div>` : ''}</article>`;
  }
  function emptyState(icon, title, message) { return `<div class="empty-state"><span>${icon}</span><b>${escapeHtml(title)}</b><p>${escapeHtml(message)}</p></div>`; }
  function renderReports() {
    const open = reports.filter((report) => report.status === 'open').length;
    $('#reports-list').innerHTML = reportsState === 'available' ? reports.map((report) => reportCard(report)).join('') : '';
    $('#reports-empty').hidden = reportsState === 'available' && reports.length > 0;
    if (reportsState !== 'available') {
      $('#reports-empty').querySelector('b').textContent = reportsState === 'restricted' ? 'Restricted' : 'Safety queue unavailable';
      $('#reports-empty').querySelector('p').textContent = reportsState === 'restricted' ? 'Your role does not include safety report access.' : 'Safety report data could not be loaded.';
    } else {
      $('#reports-empty').querySelector('b').textContent = 'Nothing in this queue';
      $('#reports-empty').querySelector('p').textContent = 'There are no reports with this status.';
    }
    $('#reports-total').textContent = `${reports.length} reports`;
    $('#nav-reports').textContent = open > 99 ? '99+' : String(open);
    $('#nav-reports').hidden = open === 0;
  }
  async function loadSupportTickets() {
    $('#support-error').hidden = true;
    $('#support-ticket-list-empty').hidden = true;
    $('#support-ticket-list-body').innerHTML = '<div class="loading"><span class="spinner"></span>Loading support tickets…</div>';
    selectedSupportTicketId = null;
    $('#support-ticket-detail').hidden = true;
    $('#support-ticket-detail-empty').hidden = false;
    try {
      const params = new URLSearchParams({
        status: $('#support-status-filter').value || 'open',
        queue: supportQueue,
      });
      const result = await apiRequest(`/api/admin/support-tickets?${params.toString()}`);
      supportTickets = Array.isArray(result.tickets) ? result.tickets : [];
      renderSupportTickets();
    } catch (error) {
      supportTickets = [];
      renderSupportTickets();
      $('#support-ticket-list-empty').hidden = true;
      $('#support-error').textContent = error.message || 'Could not load HelpDesk tickets.';
      $('#support-error').hidden = false;
    }
  }
  function renderSupportTickets() {
    const openCount = supportTickets.filter((ticket) => ticket.status === 'open').length;
    $('#support-queue-label').textContent = supportQueue === 'priority' ? 'PRIORITY & CHILD SAFETY' : 'MEMBER SUPPORT';
    $('#support-ticket-count').textContent = `${supportTickets.length} ticket${supportTickets.length === 1 ? '' : 's'}`;
    $('#support-ticket-list-empty').hidden = supportTickets.length > 0;
    $('#nav-support-count').textContent = openCount > 99 ? '99+' : String(openCount);
    $('#nav-support-count').hidden = supportQueue !== 'priority' || openCount === 0;
    $('#support-ticket-list-body').innerHTML = supportTickets.map((ticket) => {
      const urgent = ticket.priority === 'urgent';
      return `<button class="support-ticket-row${urgent ? ' urgent' : ''}${ticket.id === selectedSupportTicketId ? ' selected' : ''}" data-support-open="${escapeHtml(ticket.id)}"><span class="support-ticket-row-top"><b>${escapeHtml(ticket.subject || 'Support request')}</b><i class="trend-tag ${urgent ? 'attention' : ''}">${urgent ? 'PRIORITY' : escapeHtml(ticket.status || 'open')}</i></span><span class="support-ticket-row-meta">${escapeHtml(ticket.category || 'general')} · ${escapeHtml(formatDateTime(ticket.updated_at || ticket.created_at))}</span><span class="support-ticket-row-meta">Member ${escapeHtml(String(ticket.user_id || '').slice(0, 8))} · ${escapeHtml(ticket.account_context || '—')}</span></button>`;
    }).join('');
  }
  async function openSupportTicket(ticketId) {
    $('#support-error').hidden = true;
    try {
      const result = await apiRequest(`/api/admin/support-tickets/${encodeURIComponent(ticketId)}`);
      const ticket = result.ticket;
      if (!ticket || typeof ticket !== 'object') throw new Error('Ticket details were not returned.');
      selectedSupportTicketId = ticket.id;
      $('#support-ticket-detail-empty').hidden = true;
      $('#support-ticket-detail').hidden = false;
      $('#support-ticket-subject').textContent = ticket.subject || 'Support request';
      const urgent = ticket.priority === 'urgent';
      $('#support-ticket-priority').textContent = urgent ? 'PRIORITY REVIEW' : String(ticket.status || 'open').toUpperCase();
      $('#support-ticket-priority').classList.toggle('attention', urgent);
      $('#support-ticket-meta').innerHTML = `<span>Category: <b>${escapeHtml(ticket.category || 'general')}</b></span><span>Account: <b>${escapeHtml(ticket.account_context || '—')}</b></span><span>Age band: <b>${escapeHtml(ticket.age_band || 'not provided')}</b></span><span>Member ID: <b class="audit-json">${escapeHtml(ticket.user_id || '—')}</b></span><span>Created: <b>${escapeHtml(formatDateTime(ticket.created_at))}</b></span>`;
      const messages = Array.isArray(result.messages) ? result.messages : [];
      const rootMessage = `<article class="support-thread-message member"><small>MEMBER · ${escapeHtml(formatDateTime(ticket.created_at))}</small><p>${escapeHtml(ticket.message || '')}</p></article>`;
      const replies = messages.map((message) => `<article class="support-thread-message ${message.sender_type === 'admin' ? 'agent' : 'member'}"><small>${message.sender_type === 'admin' ? 'VYOM SUPPORT' : 'MEMBER'} · ${escapeHtml(formatDateTime(message.created_at))}</small><p>${escapeHtml(message.message || '')}</p></article>`).join('');
      $('#support-ticket-thread').innerHTML = rootMessage + replies;
      $('#support-reply-status').value = ticket.status === 'resolved' ? 'in_progress' : ticket.status || 'in_progress';
      renderSupportTickets();
    } catch (error) {
      $('#support-error').textContent = error.message || 'Could not open this ticket.';
      $('#support-error').hidden = false;
    }
  }
  async function submitSupportReply(event) {
    event.preventDefault();
    if (!selectedSupportTicketId) return;
    const message = $('#support-reply-message').value.trim();
    if (message.length < 2 || message.length > 2000) {
      showToast('Reply must be between 2 and 2000 characters.', true);
      return;
    }
    const button = $('#support-reply-submit');
    button.disabled = true;
    try {
      await apiRequest(`/api/admin/support-tickets/${encodeURIComponent(selectedSupportTicketId)}/replies`, {
        method: 'POST',
        body: { message, status: $('#support-reply-status').value },
      });
      $('#support-reply-message').value = '';
      showToast('HelpDesk reply sent.');
      const ticketId = selectedSupportTicketId;
      await loadSupportTickets();
      await openSupportTicket(ticketId);
    } catch (error) {
      showToast(error.message || 'Could not send the HelpDesk reply.', true);
    } finally {
      button.disabled = false;
    }
  }
  async function loadAudit(resetOffset = false) {
    if (resetOffset) auditOffset = 0;
    try {
      const params = new URLSearchParams({ limit: '50', offset: String(auditOffset) });
      const result = await apiRequest(`/api/admin/audit?${params.toString()}`);
      auditEntries = Array.isArray(result.entries) ? result.entries : [];
      auditTotal = Number(result.total || 0);
      renderAudit();
    } catch (error) { setPageError(error.message || 'Could not load the admin activity log.'); }
  }
  function auditState(state) {
    if (!state || typeof state !== 'object') return '—';
    return Object.entries(state).map(([key, value]) => `${key}: ${String(value)}`).join(', ');
  }
  function renderAudit() {
    $('#audit-total').textContent = `${auditTotal.toLocaleString()} actions`;
    $('#audit-count').textContent = `Showing ${auditEntries.length ? auditOffset + 1 : 0}–${Math.min(auditOffset + auditEntries.length, auditTotal)} of ${auditTotal.toLocaleString()} actions`;
    $('#audit-page').textContent = `Page ${Math.floor(auditOffset / 50) + 1}`;
    $('#audit-prev').disabled = auditOffset <= 0;
    $('#audit-next').disabled = auditOffset + 50 >= auditTotal;
    $('#audit-empty').hidden = auditEntries.length > 0;
    $('#audit-body').innerHTML = auditEntries.map((item) => {
      const target = item.target_user_id || item.target_report_id || '—';
      return `<tr><td>${escapeHtml(formatDate(item.created_at))}</td><td class="audit-json">${escapeHtml(item.admin_user_id || 'System migration')}</td><td class="audit-action">${escapeHtml(String(item.action).replaceAll('_', ' '))}</td><td class="audit-json">${escapeHtml(target)}</td><td class="audit-reason">${escapeHtml(item.reason || 'Not recorded on this legacy entry')}</td><td class="audit-json">${escapeHtml(auditState(item.previous_state))}</td><td class="audit-json">${escapeHtml(auditState(item.new_state))}</td><td><span class="audit-result ${escapeHtml(item.result)}">${escapeHtml(item.result)}</span></td><td class="audit-json">${escapeHtml(item.request_id)}</td></tr>`;
    }).join('');
  }
  function updateReportCount() {
    const nav = $('#nav-reports');
    const open = Number(overview.metrics?.open_reports?.value || 0);
    nav.textContent = open > 99 ? '99+' : String(open);
    nav.hidden = open === 0;
    $('#nav-members').textContent = Number(overview.metrics?.linked_profiles?.value || 0).toLocaleString();
  }
  async function loadIntelligence() {
    $('#apie-topics').innerHTML = '<div class="loading"><span class="spinner"></span>Loading aggregate metrics…</div>';
    try {
      const result = await apiRequest('/api/admin/intelligence/overview');
      apieOverview = result;
      ['#apie-personalization', '#apie-learning', '#apie-mood', '#apie-signals', '#apie-model-version'].forEach((selector) => { $(selector).textContent = 'Unavailable'; });
      $('#apie-personalization-rate').textContent = 'No production data contract';
      $('#apie-topics').innerHTML = `<div class="unavailable-state"><b>Not deployed</b><p>${escapeHtml(result.reason || 'APie data is unavailable.')}</p><small>Checked ${escapeHtml(formatDateTime(result.checked_at))}</small></div>`;
    } catch (error) {
      $('#apie-topics').innerHTML = `<div class="alert" role="alert">${escapeHtml(panelError(error, 'Personalization metrics'))}</div>`;
    }
  }
  async function loadPersonalityOverview() {
    try {
      const result = await apiRequest('/api/admin/personality/overview');
      personalityOverview = result;
      ['#personality-profiles', '#personality-completed', '#personality-average', '#personality-updates', '#personality-version'].forEach((selector) => { $(selector).textContent = 'Unavailable'; });
      $('#personality-coverage-counts').textContent = 'No production data contract';
      $('#personality-ai-status').textContent = 'NOT DEPLOYED';
      $('#personality-engine-title').textContent = 'Personality aggregate unavailable';
    } catch (error) {
      $('#personality-engine-title').textContent = 'Personality metrics unavailable';
      $('#personality-ai-status').textContent = 'STATUS UNAVAILABLE';
      $('#personality-coverage-counts').textContent = panelError(error, 'Personality metrics');
    }
  }
  async function loadVerificationOverview() {
    try {
      const result = await apiRequest('/api/admin/verification/overview');
      ['#verification-verified', '#verification-pending', '#verification-suspicious', '#verification-failed', '#verification-rate'].forEach((selector) => { $(selector).textContent = 'Unavailable'; });
      $('#verification-provider-title').textContent = 'Verification operations unavailable';
      $('#verification-provider-note').textContent = `${result.reason || 'No production verification service is connected.'} Checked ${formatDateTime(result.checked_at)}. The administrative profile flag is not identity evidence.`;
    } catch (error) {
      $('#verification-provider-title').textContent = 'Verification status unavailable';
      $('#verification-provider-note').textContent = panelError(error, 'Identity review');
    }
  }
  async function loadBargOverview() {
    if (bargLoading || !session) return;
    bargLoading = true;
    $('#barg-error').hidden = true;
    try {
      bargOverview = await apiRequest('/api/admin/barg');
      renderBargOverview();
      $('#barg-updated').querySelector('span').textContent = `Updated ${formatDateTime(bargOverview.checked_at)} · auto-refresh 10s`;
    } catch (error) {
      $('#barg-error').textContent = panelError(error, 'BARG data');
      $('#barg-error').hidden = false;
    } finally {
      bargLoading = false;
    }
  }

  function setBargAutoRefresh(enabled) {
    window.clearInterval(bargRefreshTimer);
    bargRefreshTimer = null;
    if (!enabled) return;
    bargRefreshTimer = window.setInterval(() => {
      if (session && currentTab === 'barg' && document.visibilityState === 'visible') {
        loadBargOverview();
      }
    }, 10000);
  }
  function renderBargOverview() {
    const counts = bargOverview.counts || {};
    ['profiles', 'posts', 'comments', 'hashtags', 'locations', 'sync_runs'].forEach((key) => {
      $(`#barg-count-${key}`).textContent = formatCount(counts[key]);
    });
    const profiles = Array.isArray(bargOverview.profiles) ? bargOverview.profiles : [];
    $('#barg-profiles-body').innerHTML = profiles.map((item) => {
      const profileUrl = safeHttpsUrl(item.barg_profile_url);
      const username = item.barg_username ? `@${item.barg_username}` : '—';
      const name = item.barg_full_name || item.barg_username || 'Unnamed profile';
      const status = item.barg_sync_status || 'unknown';
      return `<tr><td>${profileUrl ? `<a class="text-link" href="${escapeHtml(profileUrl)}" target="_blank" rel="noopener noreferrer">${escapeHtml(username)}</a>` : escapeHtml(username)}</td><td><b>${escapeHtml(name)}</b><br /><small>${escapeHtml(item.barg_biography || '—')}</small></td><td>${formatCount(item.barg_followers_count)}</td><td>${formatCount(item.barg_follows_count)}</td><td>${formatCount(item.barg_posts_count)}</td><td><span class="trend-tag">${escapeHtml(status)}</span>${item.barg_is_verified ? ' ✓' : ''}${item.barg_is_private ? ' · private' : ''}</td><td>${escapeHtml(formatDateTime(item.barg_synced_at))}</td></tr>`;
    }).join('');
    $('#barg-profiles-empty').hidden = profiles.length > 0;

    const posts = Array.isArray(bargOverview.posts) ? bargOverview.posts : [];
    $('#barg-posts-body').innerHTML = posts.map((item) => {
      const postUrl = safeHttpsUrl(item.barg_url);
      const caption = String(item.barg_caption || '—');
      const shortCaption = caption.length > 180 ? `${caption.slice(0, 177)}…` : caption;
      return `<tr><td>${escapeHtml(item.barg_owner_full_name || item.barg_owner_username || '—')}<br /><small>${escapeHtml(item.barg_owner_username ? `@${item.barg_owner_username}` : '')}</small></td><td>${escapeHtml(shortCaption)}</td><td>${escapeHtml(item.barg_type || '—')}</td><td>${formatCount(item.barg_likes_count)}</td><td>${formatCount(item.barg_comments_count)}</td><td>${escapeHtml(formatDateTime(item.barg_timestamp))}</td><td>${escapeHtml(item.barg_location_name || '—')}</td><td>${postUrl ? `<a class="text-link" href="${escapeHtml(postUrl)}" target="_blank" rel="noopener noreferrer">Open</a>` : '—'}</td></tr>`;
    }).join('');
    $('#barg-posts-empty').hidden = posts.length > 0;

    const comments = Array.isArray(bargOverview.comments) ? bargOverview.comments : [];
    $('#barg-comments-body').innerHTML = comments.map((item) => {
      const comment = String(item.barg_text || '—');
      const shortComment = comment.length > 220 ? `${comment.slice(0, 217)}…` : comment;
      return `<tr><td>${escapeHtml(item.barg_author_full_name || item.barg_author_username || '—')}<br /><small>${escapeHtml(item.barg_author_username ? `@${item.barg_author_username}` : '')}</small></td><td>${escapeHtml(shortComment)}</td><td>${formatCount(item.barg_likes_count)}</td><td>${formatCount(item.barg_replies_count)}</td><td>${escapeHtml(formatDateTime(item.barg_timestamp))}</td></tr>`;
    }).join('');
    $('#barg-comments-empty').hidden = comments.length > 0;

    const hashtags = Array.isArray(bargOverview.hashtags) ? bargOverview.hashtags : [];
    $('#barg-hashtags-body').innerHTML = hashtags.map((item) => `<tr><td>#${escapeHtml(item.barg_name || '—')}</td><td>${formatCount(item.barg_posts_count)}</td><td>${formatCount(item.barg_posts_per_day)}</td><td>${escapeHtml(item.barg_difficulty || '—')}</td></tr>`).join('');
    $('#barg-hashtags-empty').hidden = hashtags.length > 0;

    const locations = Array.isArray(bargOverview.locations) ? bargOverview.locations : [];
    $('#barg-locations-body').innerHTML = locations.map((item) => {
      const website = safeHttpsUrl(item.barg_website);
      return `<tr><td>${escapeHtml(item.barg_name || '—')}</td><td>${escapeHtml(item.barg_category || '—')}</td><td>${escapeHtml(item.barg_city || '—')}</td><td>${escapeHtml(item.barg_price_range || '—')}</td><td>${website ? `<a class="text-link" href="${escapeHtml(website)}" target="_blank" rel="noopener noreferrer">Website</a>` : '—'}</td></tr>`;
    }).join('');
    $('#barg-locations-empty').hidden = locations.length > 0;

    const relationCounts = [
      ['Profile → post', counts.profile_post_links],
      ['Post → hashtag', counts.post_hashtag_links],
      ['Related hashtag', counts.related_hashtags],
      ['Place → post', counts.location_post_links],
    ];
    $('#barg-relations-body').innerHTML = relationCounts
      .map(([label, count]) => `<tr><td>${escapeHtml(label)}</td><td>${formatCount(count)}</td></tr>`)
      .join('');

    const runs = Array.isArray(bargOverview.sync_runs) ? bargOverview.sync_runs : [];
    $('#barg-syncs-body').innerHTML = runs.map((item) => `<tr><td>${escapeHtml(item.barg_id ?? '—')}</td><td>${escapeHtml(item.barg_result_type || '—')}</td><td><span class="trend-tag">${escapeHtml(item.barg_status || 'unknown')}</span></td><td>${formatCount(item.barg_item_count)}</td><td>${escapeHtml(formatDateTime(item.barg_started_at))}</td><td>${escapeHtml(formatDateTime(item.barg_finished_at))}</td></tr>`).join('');
    $('#barg-syncs-empty').hidden = runs.length > 0;
  }
  function showTab(tab) {
    if (!panels[tab]) tab = 'overview';
    const permission = TAB_PERMISSIONS[tab];
    const rolePermissions = new Set(adminContext?.permissions || []);
    if (permission && adminContext && !rolePermissions.has('*') && !rolePermissions.has(permission)) tab = 'overview';
    currentTab = tab;
    setBargAutoRefresh(tab === 'barg');
    Object.entries(panels).forEach(([name, panel]) => { panel.hidden = name !== tab; });
    document.querySelectorAll('.nav-button').forEach((button) => button.classList.toggle('active', button.dataset.tab === tab));
    $('#page-label').textContent = tab === 'controls' ? 'App Control' : tab === 'programs' ? 'Programs' : tab === 'barg' ? 'BARG data' : tab === 'users' ? 'Members' : tab === 'verification' ? 'Identity review' : tab === 'intelligence' ? 'Personalization' : tab === 'personality' ? 'Personality' : tab === 'reports' ? 'Safety queue' : tab === 'support' ? 'HelpDesk' : tab === 'audit' ? 'Activity log' : tab === 'storage' ? 'R2 storage' : tab === 'roles' ? 'Access control' : 'Overview';
    if (tab === 'controls') loadAppConfig();
    if (tab === 'users') loadMembers(false);
    if (tab === 'barg') loadBargOverview();
    if (tab === 'audit') loadAudit(false);
    if (tab === 'storage') loadStorageObjects();
    if (tab === 'intelligence') loadIntelligence();
    if (tab === 'personality') loadPersonalityOverview();
    if (tab === 'verification') loadVerificationOverview();
    if (tab === 'roles') loadRoles();
    if (tab === 'support') loadSupportTickets();
  }

  async function loadRoles() {
    $('#roles-error').hidden = true;
    $('#roles-body').innerHTML = '<tr><td colspan="5"><div class="loading"><span class="spinner"></span>Loading role assignments…</div></td></tr>';
    try {
      const result = await apiRequest('/api/admin/roles');
      const roles = Array.isArray(result.roles) ? result.roles : [];
      const roleNames = Array.isArray(result.role_names) ? result.role_names : [];
      $('#roles-empty').hidden = roles.length > 0;
      $('#roles-body').innerHTML = roles.map((item) => `<tr><td class="audit-json">${escapeHtml(item.user_id)}</td><td><span class="trend-tag">${escapeHtml(item.role)}</span></td><td>${escapeHtml(formatDateTime(item.assigned_at))}</td><td><select class="filter-select" data-role-select="${escapeHtml(item.user_id)}" aria-label="Role for administrator ${escapeHtml(item.user_id)}">${roleNames.map((role) => `<option value="${escapeHtml(role)}" ${role === item.role ? 'selected' : ''}>${escapeHtml(role)}</option>`).join('')}</select></td><td><button class="row-action view" data-role-update="${escapeHtml(item.user_id)}">Save role</button></td></tr>`).join('');
    } catch (error) {
      $('#roles-body').innerHTML = '';
      $('#roles-empty').hidden = true;
      $('#roles-error').textContent = error.message || 'Could not load administrator roles.';
      $('#roles-error').hidden = false;
    }
  }
  async function loadStorageObjects({ reset = false, index = storagePageIndex } = {}) {
    if (reset) { storagePageTokens = [null]; storagePageIndex = 0; index = 0; }
    storagePageIndex = index;
    $('#storage-body').innerHTML = '<tr><td colspan="4"><div class="loading"><span class="spinner"></span>Loading R2 objects…</div></td></tr>';
    $('#storage-error').hidden = true;
    try {
      const token = await accessToken();
      const response = await fetch(`${supabaseUrl}/functions/v1/r2-media`, {
        method: 'POST',
        headers: { apikey: publishableKey, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ action: 'admin-list-objects', continuationToken: storagePageTokens[index] || undefined }),
        cache: 'no-store',
      });
      const result = await parseResponse(response);
      const objects = Array.isArray(result.objects) ? result.objects : [];
      $('#storage-body').innerHTML = objects.map((item) => `<tr><td class="storage-key">${escapeHtml(item.key || '')}</td><td>${escapeHtml(formatBytes(item.size))}</td><td>${escapeHtml(formatDate(item.lastModified))}</td><td>${escapeHtml(String(item.key || '').split('.').pop()?.toUpperCase() || '—')}</td></tr>`).join('');
      $('#storage-empty').hidden = objects.length > 0;
      $('#storage-count').textContent = `${objects.length} objects`;
      $('#storage-count-footer').textContent = `${objects.length} objects on this page`;
      if (result.nextToken) storagePageTokens[index + 1] = result.nextToken;
      $('#storage-prev').disabled = index <= 0;
      $('#storage-next').disabled = !result.nextToken;
      $('#storage-page').textContent = `Page ${index + 1}`;
    } catch (error) {
      $('#storage-body').innerHTML = '';
      $('#storage-empty').hidden = true;
      $('#storage-error').textContent = error.message || 'Could not load R2 objects.';
      $('#storage-error').hidden = false;
    }
  }
  function field(label, item) {
    const classification = item?.classification || 'UNAVAILABLE';
    const value = item?.value !== null && item?.value !== undefined
      ? String(item.value)
      : classification === 'NOT PROVIDED' ? 'Not provided'
        : classification === 'PRIVATE / RESTRICTED' ? 'Restricted' : 'Unavailable';
    return `<div class="detail-field"><small>${escapeHtml(label)} <span class="field-classification">${escapeHtml(classification)}</span></small><b>${escapeHtml(value)}</b>${item?.note ? `<em>${escapeHtml(item.note)}</em>` : ''}</div>`;
  }
  async function openMember(userId) {
    $('#drawer-backdrop').hidden = false;
    $('#member-drawer').hidden = false;
    document.body.style.overflow = 'hidden';
    $('#drawer-content').innerHTML = '<div class="loading"><span class="spinner"></span>Loading profile…</div>';
    try {
      const result = await apiRequest(`/api/admin/users/${encodeURIComponent(userId)}`);
      const user = result.user;
      if (!user?.account) throw new Error('Member account was not found or is not linked to an active Auth account.');
      const account = user.account, administrative = user.administrative || {}, fields = user.fields || {}, activity = user.activity || {};
      const email = { value: account.email || null, classification: account.email_classification || 'NOT PROVIDED' };
      const registered = { value: formatDateTime(account.created_at), classification: account.created_at_classification || 'SYSTEM CALCULATED' };
      const adminValue = (value, note = '') => ({ value, classification: 'ADMINISTRATIVE', note });
      const countValue = (value, note) => !hasPermission('analytics.read')
        ? ({ value: null, classification: 'PRIVATE / RESTRICTED', note: 'Aggregate activity is restricted for this administrator role.' })
        : value === null || value === undefined
          ? unavailable(note || 'This metric is unavailable from the current data contract.')
          : ({ value: Number(value).toLocaleString(), classification: 'SYSTEM CALCULATED', note });
      const unavailable = (note) => ({ value: null, classification: 'UNAVAILABLE', note });
      const sections = [
        ['Basic Information', [field('Profile name', fields.name)]],
        ['Auth Account Information', [field('Email', email), field('Registered', registered), field('Auth account ID', adminValue(account.id))]],
        ['Profile Information', [field('Profile data provenance', unavailable('Profile values without a recorded source are suppressed.'))]],
        ['Personal Details', [field('Age', fields.age), field('Gender', fields.gender)]],
        ['Location', [field('Location', fields.location)]],
        ['Profession and Education', [field('Profession', fields.profession), field('Education', fields.education), field('Company', fields.company), field('Income', fields.income)]],
        ['Interests and Hobbies', [field('Interests', fields.interests)]],
        ['Lifestyle Preferences', [field('Lifestyle', unavailable('No approved admin data contract is installed.'))]],
        ['Dating Preferences', [field('Preferences', unavailable('No approved admin data contract is installed.'))]],
        ['Personality Summary', [field('Personality', fields.personality)]],
        ['Verification Status', [field('Administrative verification flag', adminValue(administrative.verified_flag === true ? 'Set' : 'Not set', 'This flag is not identity evidence.')), field('Verification evidence', fields.verification_evidence)]],
        ['Profile Photos Metadata', [field('Photo metadata', fields.profile_photos)]],
        ['Matching Activity', [field('Conversation records', countValue(activity.conversations, 'Conversation count; not compatibility or match quality.'))]],
        ['Likes and Matches', [field('Swipe records', countValue(activity.swipes, 'Swipe row count; not unique users or mutual matches.'))]],
        ['Chat Activity Metadata', [field('Messages in linked conversations', countValue(activity.messages_in_linked_conversations, 'Metadata count only; no message content returned.'))]],
        ['Community Activity', [field('Community post records', countValue(activity.community_posts, 'Post content is not returned.'))]],
        ['VIBE Activity', [field('VIBE feed', fields.vibe)]],
        ['Reports and Safety History', [field('Member case history', unavailable('No member-scoped admin case history endpoint is installed.'))]],
        ['Subscription Information', [field('Subscriptions', fields.subscriptions)]],
        ['Account History', [field('Last active', fields.last_active), field('Profile update history', unavailable('No trusted event history is available.'))]],
        ['Administrative Actions', [field('Account status', adminValue(administrative.account_status)), field('Visibility flag', adminValue(administrative.visibility_flag === true ? 'Incognito' : 'Not incognito')), field('Media metadata records', countValue(activity.media_metadata, 'Metadata rows only; not R2 object usage.'))]],
        ['Data Source and Confidence', [field('Source confidence', unavailable('Source markers are absent for profile facts; example-like database defaults are hidden.'))]],
      ];
      const name = account.email || `Account ${String(account.id).slice(0, 8)}`;
      const avatarMarkup = escapeHtml(name.slice(0, 1).toUpperCase());
      if (!hasPermission('analytics.read')) user.activity = {};
      const memberActions = hasPermission('members.manage') ? `<span class="detail-actions"><button class="row-action view" data-user-action="${administrative.account_status === 'Suspended' ? 'restore' : 'suspend'}" data-user-id="${escapeHtml(account.id)}">${administrative.account_status === 'Suspended' ? 'Restore' : 'Suspend'}</button><button class="row-action view" data-verify-user="${escapeHtml(account.id)}" data-verified="${administrative.verified_flag === true ? 'true' : 'false'}">${administrative.verified_flag === true ? 'Clear verified flag' : 'Set verified flag'}</button></span>` : '';
      $('#drawer-content').innerHTML = `
        <section class="detail-hero"><span class="detail-avatar">${avatarMarkup}</span><span><span class="detail-name">${escapeHtml(name)}</span><span class="detail-meta">${escapeHtml(account.email_classification || 'UNAVAILABLE')} · Account created ${escapeHtml(formatDate(account.created_at))}</span></span>${memberActions}</section>
        ${sections.map(([title, values]) => `<section class="detail-section"><h3>${escapeHtml(title)}</h3><div class="detail-grid">${values.join('')}</div></section>`).join('')}
        <p class="privacy-note"><span>◈</span> Personal fields with no source marker are suppressed. Chat content, raw personality answers, biometric evidence, private photos, and precise location are never returned by this view.</p>`;
    } catch (error) {
      $('#drawer-content').innerHTML = emptyState('!', 'Could not load profile', error.message || 'Try again.');
    }
  }
  function closeDrawer() { $('#member-drawer').hidden = true; $('#drawer-backdrop').hidden = true; document.body.style.overflow = ''; }

  async function signIn(event) {
    event.preventDefault(); setLoginError(''); loginButton.disabled = true; loginButton.textContent = 'Signing in…';
    const form = new FormData(loginForm);
    try {
      const response = await fetch(`${apiBase}/api/admin/login`, {
        method: 'POST', headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ email: String(form.get('email') || '').trim(), password: String(form.get('password') || '') }), cache: 'no-store',
      });
      const result = await parseResponse(response);
      saveSession(normalizeSession(result));
      const factors = await listMfaFactors();
      const activeTotp = factors.filter((factor) => factor.status === 'verified' && (factor.factor_type || factor.type) === 'totp');
      if (result.mfa_required || activeTotp.length) {
        if (!activeTotp.length) throw new Error('Administrator MFA is required, but no verified authenticator is available. Contact the system owner.');
        await beginMfaChallenge(activeTotp[0], 'login');
        return;
      }
      showAdmin(); await verifyAdmin(); await loadData();
    } catch (error) { if (session) await signOut(); showLogin(error.message || 'Sign in failed.'); }
    finally { loginButton.disabled = false; loginButton.innerHTML = 'Secure sign in <span aria-hidden="true">→</span>'; }
  }
  async function signOut() {
    const current = session; clearSession(); mfaPending = null; closeMfa(); closeDrawer(); showLogin();
    if (current?.access_token) { try { await authRequest('logout', {}, current.access_token); } catch (_) {} }
  }
  async function listMfaFactors() {
    const result = await apiRequest('/api/admin/mfa/factors');
    return Array.isArray(result.factors) ? result.factors : [];
  }
  function updateMfaButton(enabled) {
    const button = $('#mfa-button');
    button.classList.toggle('enabled', enabled);
    button.title = enabled ? 'Administrator MFA is enabled' : 'Set up administrator MFA';
    button.innerHTML = enabled ? '◈ <span>MFA active</span>' : '◈ <span>Enable MFA</span>';
  }
  function showMfaDialog({ title, description, qrCode, secret }) {
    $('#mfa-title').textContent = title;
    $('#mfa-description').textContent = description;
    $('#mfa-qr-section').hidden = !qrCode && !secret;
    $('#mfa-secret').textContent = secret || '';
    const qr = $('#mfa-qr');
    qr.hidden = !qrCode || !String(qrCode).startsWith('data:image/svg+xml');
    if (!qr.hidden) qr.src = qrCode;
    $('#mfa-code').value = '';
    $('#mfa-error').hidden = true;
    $('#mfa-backdrop').hidden = false;
    $('#mfa-dialog').hidden = false;
    window.setTimeout(() => $('#mfa-code').focus(), 0);
  }
  function closeMfa() { $('#mfa-backdrop').hidden = true; $('#mfa-dialog').hidden = true; }
  function showPasswordRecovery({ reset = false, message = '' } = {}) {
    $('#reset-title').textContent = reset ? 'Choose a new password' : 'Reset your password';
    $('#reset-description').textContent = reset
      ? 'Choose a new password for this account. Use at least 12 characters.'
      : message || 'We’ll send a secure reset link if this administrator email is registered.';
    $('#reset-request-fields').hidden = reset;
    $('#reset-password-fields').hidden = !reset;
    $('#reset-submit').innerHTML = reset ? 'Update password <span>→</span>' : 'Send secure reset link <span>→</span>';
    $('#reset-email').value = $('#email').value.trim();
    $('#new-password').value = '';
    $('#confirm-password').value = '';
    $('#reset-error').hidden = true;
    $('#reset-backdrop').hidden = false;
    $('#reset-dialog').hidden = false;
    window.setTimeout(() => (reset ? $('#new-password') : $('#reset-email')).focus(), 0);
  }
  function closePasswordRecovery() {
    $('#reset-backdrop').hidden = true;
    $('#reset-dialog').hidden = true;
    recoveryAccessToken = null;
    if (window.location.hash) history.replaceState(null, '', `${window.location.pathname}${window.location.search}`);
  }
  async function submitPasswordRecovery() {
    const button = $('#reset-submit');
    const errorBox = $('#reset-error');
    errorBox.hidden = true;
    button.disabled = true;
    try {
      if (recoveryAccessToken) {
        const password = $('#new-password').value;
        const confirmation = $('#confirm-password').value;
        if (password.length < 12 || password.length > 128) throw new Error('Use a password between 12 and 128 characters.');
        if (password !== confirmation) throw new Error('The passwords do not match.');
        await authRequest('user', { password }, recoveryAccessToken, 'PUT');
        recoveryAccessToken = null;
        closePasswordRecovery();
        clearSession();
        showLogin('Password updated. Sign in with your new password.');
      } else {
        const email = $('#reset-email').value.trim();
        if (!email || email.length > 254 || !email.includes('@')) throw new Error('Enter a valid email address.');
        const response = await fetch(`${apiBase}/api/admin/password-recovery`, {
          method: 'POST', headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
          body: JSON.stringify({ email }), cache: 'no-store',
        });
        await parseResponse(response);
        showPasswordRecovery({ message: 'If this address is registered, a secure recovery link is on its way. Check your inbox.' });
        $('#reset-submit').disabled = true;
        $('#reset-submit').textContent = 'Reset link requested';
      }
    } catch (error) {
      errorBox.textContent = error.message || 'Password recovery could not be completed.';
      errorBox.hidden = false;
    } finally { button.disabled = false; }
  }
  async function beginMfaChallenge(factor, mode) {
    const challenge = await authRequest(`factors/${encodeURIComponent(factor.id)}/challenge`, {}, session.access_token);
    mfaPending = { mode, factorId: factor.id, challengeId: challenge.id || challenge.challenge_id };
    showMfaDialog({ title: 'Verify your authenticator', description: 'Enter the current 6-digit code from your authenticator app to continue.', qrCode: null, secret: null });
  }
  async function startMfaEnrollment() {
    const existing = await listMfaFactors();
    if (existing.some((factor) => factor.status === 'verified' && (factor.factor_type || factor.type) === 'totp')) {
      showToast('An authenticator factor is already enabled.'); updateMfaButton(true); return;
    }
    for (const factor of existing.filter((item) => item.status !== 'verified')) {
      await authRequest(`factors/${encodeURIComponent(factor.id)}`, undefined, session.access_token, 'DELETE');
    }
    const factor = await authRequest('factors', { factor_type: 'totp', friendly_name: 'Vyom Admin' }, session.access_token);
    mfaPending = { mode: 'enroll', factorId: factor.id };
    showMfaDialog({ title: 'Set up authenticator MFA', description: 'Scan the QR code or copy the setup key. Enter a code to confirm the authenticator works.', qrCode: factor.totp?.qr_code, secret: factor.totp?.secret });
  }
  async function submitMfaCode() {
    if (!mfaPending) return;
    const code = $('#mfa-code').value.trim();
    if (!/^\d{6}$/.test(code)) { $('#mfa-error').textContent = 'Enter the 6-digit code from your authenticator app.'; $('#mfa-error').hidden = false; return; }
    const button = $('#mfa-submit'); button.disabled = true;
    try {
      let challengeId = mfaPending.challengeId;
      if (mfaPending.mode === 'enroll') {
        const challenge = await authRequest(`factors/${encodeURIComponent(mfaPending.factorId)}/challenge`, {}, session.access_token);
        challengeId = challenge.id || challenge.challenge_id;
      }
      const mode = mfaPending.mode;
      const verified = await authRequest(`factors/${encodeURIComponent(mfaPending.factorId)}/verify`, { challenge_id: challengeId, code }, session.access_token);
      saveSession(normalizeSession(verified)); mfaPending = null; closeMfa(); showAdmin(); updateMfaButton(true);
      await verifyAdmin(); await loadData();
      showToast(mode === 'enroll' ? 'Administrator MFA enabled' : 'MFA verified');
    } catch (error) {
      $('#mfa-error').textContent = error.message || 'The code could not be verified. Try the current code.';
      $('#mfa-error').hidden = false;
    } finally { button.disabled = false; }
  }
  async function handleAction(button) {
    if (button.disabled) return;
    button.disabled = true;
    try {
      if (button.dataset.userAction) {
        const user = users.find((item) => item.id === button.dataset.userId) || { id: button.dataset.userId, first_name: $('#drawer-title').textContent };
        const suspended = button.dataset.userAction === 'suspend';
        if (!window.confirm(suspended ? `Suspend ${displayName(user)}? This blocks sign-in, expires their refresh sessions, and disables member data access.` : `Restore ${displayName(user)}'s app access?`)) return;
        const reason = window.prompt('Enter the review reason for this account action (8–500 characters).');
        if (reason === null) return;
        if (reason.trim().length < 8 || reason.trim().length > 500) throw new Error('Reason must be between 8 and 500 characters.');
        await apiRequest(`/api/admin/users/${encodeURIComponent(user.id)}`, { method: 'PATCH', body: { is_suspended: suspended, reason: reason.trim() } });
        showToast(suspended ? 'Sign-in blocked and member data access disabled' : 'Member access restored');
      } else if (button.dataset.verifyUser) {
        const verified = button.dataset.verified !== 'true';
        if (!window.confirm(verified ? 'Set this member’s administrative verified flag? This is not identity evidence.' : 'Clear this member’s administrative verified flag?')) return;
        const reason = window.prompt('Enter the review reason for this verification flag change (8–500 characters).');
        if (reason === null) return;
        if (reason.trim().length < 8 || reason.trim().length > 500) throw new Error('Reason must be between 8 and 500 characters.');
        await apiRequest(`/api/admin/users/${encodeURIComponent(button.dataset.verifyUser)}`, { method: 'PATCH', body: { is_verified: verified, reason: reason.trim() } });
        showToast(verified ? 'Administrative verification flag set' : 'Administrative verification flag cleared');
      } else if (button.dataset.reportAction) {
        const statusLabel = button.dataset.reportAction === 'resolved' ? 'Resolve' : 'Dismiss';
        if (!window.confirm(`${statusLabel} this report?`)) return;
        const verb = button.dataset.reportAction === 'resolved' ? 'resolving' : 'dismissing';
        const reason = window.prompt(`Enter the reason for ${verb} this report (8–500 characters).`);
        if (reason === null) return;
        if (reason.trim().length < 8 || reason.trim().length > 500) throw new Error('Reason must be between 8 and 500 characters.');
        await apiRequest(`/api/admin/reports/${encodeURIComponent(button.dataset.reportId)}`, { method: 'PATCH', body: { status: button.dataset.reportAction, reason: reason.trim() } });
        showToast(button.dataset.reportAction === 'resolved' ? 'Report resolved' : 'Report dismissed');
      } else if (button.dataset.roleUpdate) {
        const targetId = button.dataset.roleUpdate;
        const select = Array.from(document.querySelectorAll('[data-role-select]')).find((item) => item.dataset.roleSelect === targetId);
        if (!select || !window.confirm(`Assign ${select.value} to administrator ${targetId}?`)) return;
        const reason = window.prompt('Enter the reason for this role change (8–500 characters).');
        if (reason === null) return;
        if (reason.trim().length < 8 || reason.trim().length > 500) throw new Error('Reason must be between 8 and 500 characters.');
        await apiRequest(`/api/admin/roles/${encodeURIComponent(targetId)}`, { method: 'PATCH', body: { role: select.value, reason: reason.trim() } });
        showToast('Administrator role updated');
      }
      await loadData();
      if (!$('#member-drawer').hidden) await openMember(button.dataset.userId || button.dataset.verifyUser);
    } catch (error) { showToast(error.message || 'Action failed.', true); }
    finally { button.disabled = false; }
  }

  loginForm.addEventListener('submit', signIn);
  $('#refresh-button').addEventListener('click', loadData);
  $('#logout-button').addEventListener('click', signOut);
  $('#top-logout-button').addEventListener('click', signOut);
  $('#forgot-password').addEventListener('click', () => showPasswordRecovery());
  $('#reset-submit').addEventListener('click', submitPasswordRecovery);
  $('#reset-email').addEventListener('keydown', (event) => { if (event.key === 'Enter') submitPasswordRecovery(); });
  $('#confirm-password').addEventListener('keydown', (event) => { if (event.key === 'Enter') submitPasswordRecovery(); });
  $('#reset-close').addEventListener('click', closePasswordRecovery);
  $('#reset-backdrop').addEventListener('click', closePasswordRecovery);
  $('#mfa-button').addEventListener('click', () => startMfaEnrollment().catch((error) => showToast(error.message || 'Could not start MFA setup.', true)));
  $('#mfa-submit').addEventListener('click', submitMfaCode);
  $('#mfa-code').addEventListener('keydown', (event) => { if (event.key === 'Enter') submitMfaCode(); });
  $('#mfa-close').addEventListener('click', () => { if (mfaPending?.mode === 'login') signOut(); else { mfaPending = null; closeMfa(); } });
  $('#mfa-backdrop').addEventListener('click', () => { if (mfaPending?.mode === 'login') signOut(); else { mfaPending = null; closeMfa(); } });
  $('#audit-prev').addEventListener('click', () => { auditOffset = Math.max(0, auditOffset - 50); loadAudit(false); });
  $('#audit-next').addEventListener('click', () => { if (auditOffset + 50 < auditTotal) { auditOffset += 50; loadAudit(false); } });
  $('#storage-prev').addEventListener('click', () => loadStorageObjects({ index: Math.max(0, storagePageIndex - 1) }));
  $('#storage-next').addEventListener('click', () => { if (storagePageTokens[storagePageIndex + 1]) loadStorageObjects({ index: storagePageIndex + 1 }); });
  $('#user-search').addEventListener('input', () => { window.clearTimeout(searchTimer); searchTimer = window.setTimeout(() => loadMembers(true), 250); });
  $('#status-filter').addEventListener('change', () => loadMembers(true));
  $('#report-filter').addEventListener('change', loadData);
  $('#support-status-filter').addEventListener('change', loadSupportTickets);
  $('#support-reply-form').addEventListener('submit', submitSupportReply);
  $('#prev-page').addEventListener('click', () => { memberOffset = Math.max(0, memberOffset - pageSize); loadMembers(false); });
  $('#next-page').addEventListener('click', () => { if (memberOffset + pageSize < memberTotal) { memberOffset += pageSize; loadMembers(false); } });
  $('#drawer-close').addEventListener('click', closeDrawer);
  $('#drawer-backdrop').addEventListener('click', closeDrawer);
  document.addEventListener('keydown', (event) => { if (session && event.key !== 'Escape') recordActivity(); if (event.key === 'Escape') { closeDrawer(); if (!$('#reset-dialog').hidden) closePasswordRecovery(); if (mfaPending?.mode === 'login') signOut(); else { mfaPending = null; closeMfa(); } } });
  document.addEventListener('pointerdown', () => recordActivity(), { passive: true });
  document.addEventListener('touchstart', () => recordActivity(), { passive: true });
  document.addEventListener('click', (event) => {
    const tab = event.target.closest('[data-tab]'); if (tab) showTab(tab.dataset.tab);
    const goto = event.target.closest('[data-go]'); if (goto) showTab(goto.dataset.go);
    const refresh = event.target.closest('[data-refresh]'); if (refresh) { if (currentTab === 'support') loadSupportTickets(); else loadData(); }
    const queue = event.target.closest('[data-support-queue]'); if (queue) {
      supportQueue = queue.dataset.supportQueue;
      document.querySelectorAll('[data-support-queue]').forEach((button) => {
        const active = button.dataset.supportQueue === supportQueue;
        button.classList.toggle('active', active);
        button.setAttribute('aria-selected', String(active));
      });
      loadSupportTickets();
    }
    const supportTicket = event.target.closest('[data-support-open]'); if (supportTicket) openSupportTicket(supportTicket.dataset.supportOpen);
    const view = event.target.closest('[data-view-user]'); if (view) openMember(view.dataset.viewUser);
    const action = event.target.closest('[data-user-action], [data-report-action], [data-verify-user], [data-role-update]'); if (action) handleAction(action);
  });
  async function start() {
    const recovery = new URLSearchParams(window.location.hash.replace(/^#/, ''));
    if (recovery.get('type') === 'recovery' && recovery.get('access_token')) {
      clearSession();
      recoveryAccessToken = recovery.get('access_token');
      history.replaceState(null, '', `${window.location.pathname}${window.location.search}`);
      showLogin();
      showPasswordRecovery({ reset: true });
      return;
    }
    if (!session?.access_token || !session?.refresh_token) { clearSession(); showLogin(); return; }
    scheduleSessionExpiry();
    showAdmin();
    try { await verifyAdmin(); await loadData(); }
    catch (error) { if (session) { clearSession(); showLogin(error.message || 'Could not verify this admin session.'); } }
  }
  start();
})();
