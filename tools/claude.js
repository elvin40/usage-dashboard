// name: Claude
// link: https://claude.ai/settings/usage
// cmd: claude --no-session-persistence -p /usage
const now = new Date();
const when = s => { // Claude prints times in this Mac's time zone
  const m = s.match(/^(?:(\w{3}) (\d+)(?:,? at |, ))?(\d+)(?::(\d+))?(am|pm)/);
  if (!m) return null;
  const t = new Date(now);
  if (m[1]) t.setMonth('JanFebMarAprMayJunJulAugSepOctNovDec'.indexOf(m[1]) / 3, +m[2]);
  t.setHours(m[3] % 12 + (m[5] === 'pm' ? 12 : 0), +(m[4] || 0), 0, 0);
  if (m[1]) { if (now - t > 180 * 864e5) t.setFullYear(t.getFullYear() + 1); }
  else if (t < now) t.setDate(t.getDate() + 1);
  return t.toISOString();
};
const items = [...out.matchAll(/^(Current [^:\n]+): (\d+)% used(.*)$/gm)].map(m => {
  const n = m[1].replace('Current ', '').replace(/week \((.+)\)/, 'weekly, $1'), e = m[3].match(/resets (.+)$/);
  return { label: n[0].toUpperCase() + n.slice(1), used: +m[2], detail: `${100 - m[2]}% left`, ends: e && when(e[1]), credit: false, long: /week/.test(n) };
});
if (!items.length) throw new Error('No usage found. If needed, run: claude auth login');
return items;
