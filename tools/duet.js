// name: Claude Duet
// link: https://claude.ai/settings/usage
// cmd: claude --no-session-persistence -p /usage
// support.claude.com/en/articles/18709048 (2026-12-26): $500 each week, lost at the weekly Claude reset, until the final date.
// The balance is not readable, so the ring stays empty.
const now = new Date(), last = new Date('2027-01-09T07:59:00Z');
if (now > last) return [];
const m = out.match(/^Current week \(all models\).*resets (\w{3}) (\d+)(?:, (\d{4}))?(?:,? at |, )(\d+)(?::(\d+))?(am|pm)/m);
if (!m) throw new Error('No weekly reset found. If needed, run: claude auth login');
const t = new Date(+m[3] || now.getFullYear(), 'JanFebMarAprMayJunJulAugSepOctNovDec'.indexOf(m[1]) / 3, +m[2], m[4] % 12 + (m[6] === 'pm' ? 12 : 0), +(m[5] || 0));
if (!m[3] && now - t > 180 * 864e5) t.setFullYear(t.getFullYear() + 1);
return [{ label: 'Promo credit', detail: '$500 this week', used: null, ends: (t < last ? t : last).toISOString(), credit: true, long: true }];
