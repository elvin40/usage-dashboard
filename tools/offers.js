// name: Offer badges
// link: https://support.claude.com/en/articles/19096155-holiday-2026-usage-promotion
// cmd: echo ok
// Badges on other tiles; `tile` is that tile's name. Typed by hand from official pages (2026-12-26).
return [
  // support.claude.com/en/articles/19096155
  { tile: 'Claude', label: '2x limits', ends: '2027-01-04T00:00:00Z' },
  // support.claude.com/en/articles/18709048
  { tile: 'Claude Duet', label: 'Offer ends', ends: '2027-01-09T07:59:00Z' },
  // gemini.google.com/students gives the date only; this is the start of Dec 31, US Pacific
  { tile: 'Gemini', label: '1 year of AI Pro free', ends: '2026-12-31T08:00:00Z' },
].filter(o => new Date(o.ends) > new Date()).map(o => ({ ...o, used: null, detail: 'Offer', credit: true }));
