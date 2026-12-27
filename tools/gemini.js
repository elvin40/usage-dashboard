// name: Gemini
// link: https://gemini.google.com/usage
const t = document.body.innerText;
const ms = [...t.matchAll(/(Current usage|Weekly limit)([\s\S]*?)(?=Weekly limit|Upgrade|$)/g)];
const out = ms.filter(m => /\d+% used/.test(m[2])).map(m => {
  const used = +m[2].match(/(\d+)% used/)[1], s = (m[2].match(/Resets (.*)/) || [])[1] || '';
  const now = new Date(), c = s.match(/(\w{3} \d+)? ?at (\d+:\d+)\s*(AM|PM)/);
  let e = c && new Date(`${c[1] || now.toLocaleDateString('en-US', { month: 'short', day: 'numeric' })}, ${now.getFullYear()} ${c[2]} ${c[3]}`);
  if (e && e < now) c[1] ? e.setFullYear(e.getFullYear() + 1) : e.setDate(e.getDate() + 1);
  return { label: m[1] === 'Current usage' ? '5-hour limit' : m[1], used, detail: `${100 - used}% left`, ends: e && !isNaN(e) ? e.toISOString() : null, credit: false, long: m[1] === 'Weekly limit' };
});
if (out.length) return out;
return /\bSign in\b/.test(t) ? 'signin' : null;
