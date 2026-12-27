// name: Google Cloud
// type: compute
// link: https://console.cloud.google.com/billing
// hours: 24
// urls: gcloud billing accounts list --filter=open=true --format='value(name.basename())' | sed 's|.*|https://console.cloud.google.com/billing/&/credits/all|'
const rows = [...document.querySelectorAll('tr')].map(r => [...r.querySelectorAll('td,th')].map(c => c.innerText.trim()));
const h = rows.find(r => r.includes('Credit name'));
if (!h) return null;
const at = (r, n) => r[h.indexOf(n)] || '';
const data = rows.filter(r => r !== h && /^\d+%$/.test(at(r, 'Percent remaining')));
if (!data.length) return /No (rows|credits)/i.test(document.body.innerText) ? [] : null;
return data.filter(r => at(r, 'Status') === 'Available').map(r => {
  const e = new Date(at(r, 'End date') + ' 00:00');
  return { label: (at(r, 'Credit name').match(/^[A-Z]+ ?\d+\w*/) || [at(r, 'Credit name')])[0], icon: 'cloud', used: 100 - parseFloat(at(r, 'Percent remaining')), credit: true,
    detail: `${at(r, 'Remaining value')} of ${at(r, 'Original value')} left`.replace(/^(\S+)\.00 of (\S+)\.00 /, '$1 of $2 '), ends: isNaN(e) ? null : e.toISOString() };
});
