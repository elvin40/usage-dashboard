// name: Kaggle
// type: compute
// link: https://www.kaggle.com/settings
// cmd: kaggle -W quota --csv
const [head, ...rows] = out.slice(out.indexOf('resource')).trim().split(/\r?\n/).map(l => l.split(','));
return rows.map(r => {
  const g = k => r[head.indexOf(k)], h = k => parseFloat(g(k));
  return { label: g('resource') + ' hours', used: 100 * h('used') / h('total'), detail: `${+h('remaining').toFixed(1)} of ${h('total')} h left`,
    ends: new Date(g('refreshAt')).toISOString(), credit: true, long: true };
});
