// name: ChatGPT
// link: https://chatgpt.com/
const NAMES = { reason: ['Reasoning', 'brain'], file_upload: ['Files', 'paperclip'], paste_text_to_file: ['Long pastes', 'doc.text'],
  image_gen: ['Images', 'photo'], deep_research: ['Research', 'magnifyingglass'] };
const s = await (await fetch('/api/auth/session')).json();
if (!s.accessToken) return 'signin';
const r = await fetch('/backend-api/conversation/init', { method: 'POST',
  headers: { Authorization: 'Bearer ' + s.accessToken, 'Content-Type': 'application/json' },
  body: JSON.stringify({ timezone_offset_min: new Date().getTimezoneOffset() }) });
if (!r.ok) throw new Error('ChatGPT limits: HTTP ' + r.status);
const d = await r.json();
if (!Array.isArray(d.limits_progress)) throw new Error('ChatGPT changed its limits format');
return d.limits_progress.map(x => ({ label: (NAMES[x.feature_name] || [x.feature_name.replaceAll('_', ' ')])[0],
  icon: (NAMES[x.feature_name] || [])[1], used: null, left: x.remaining, // ChatGPT gives no total; the app learns it
  detail: `${x.remaining} left`, ends: x.reset_after ? new Date(x.reset_after).toISOString() : null, credit: false, long: x.feature_name === 'deep_research' }));
