// name: Grok
// link: https://grok.com/?_s=usage
const t = document.body.innerText;
const m = t.match(/^Weekly .*Limit\n+([\d.]+)%\s*used(?:\s*Resets (.*))?/mi);
if (!m) return /^Sign in$/m.test(t) ? 'signin' : null;
const now = new Date(), c = (m[2] || '').match(/(?:(\w{3} \d+) )?at (\d+:\d+)\s*(AM|PM)/);
const e = c && new Date(`${c[1] || now.toLocaleDateString('en-US', { month: 'short', day: 'numeric' })}, ${now.getFullYear()} ${c[2]} ${c[3]}`);
if (e && e < now) c[1] ? e.setFullYear(e.getFullYear() + 1) : e.setDate(e.getDate() + 1); // the page shows no year
const out = [{ label: 'Weekly limit', used: +m[1], detail: `${+(100 - m[1]).toFixed(1)}% left`, ends: e && !isNaN(e) ? e.toISOString() : null, credit: false, long: true }];
const b = (t.match(/^Balance: \$([\d,.]+)/m) || [])[1];
if (b && +b.replaceAll(',', '') > 0) out.push({ label: 'Credits', used: null, detail: `$${b} left`, ends: null, credit: true });
return out;
