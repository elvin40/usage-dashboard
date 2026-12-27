// name: Codex
// link: https://chatgpt.com/
const s = await (await fetch('/api/auth/session')).json();
if (!s.accessToken) return 'signin';
const r = await fetch('/backend-api/wham/usage', { headers: { Authorization: 'Bearer ' + s.accessToken } });
if (!r.ok) throw new Error('Codex usage: HTTP ' + r.status);
const d = await r.json(), L = d.rate_limit || {};
const out = [L.primary_window, L.secondary_window].filter(Boolean).map(w => ({
  label: w.limit_window_seconds >= 86400 ? `${Math.round(w.limit_window_seconds / 86400)}-day limit` : `${Math.round(w.limit_window_seconds / 3600)}-hour limit`,
  used: w.used_percent, detail: `${100 - w.used_percent}% left`, ends: new Date(w.reset_at * 1000).toISOString(), credit: false, long: w.limit_window_seconds >= 604800 }));
if (+d.credits?.balance > 0) out.push({ label: 'Credits', used: null, detail: `${d.credits.balance} left`, ends: null, credit: true });
return out;
