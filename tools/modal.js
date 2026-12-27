// name: Modal
// type: compute
// link: https://modal.com/settings/usage
// cmd: modal billing summary --json
const MONTHLY = 30; // Starter plan credit, modal.com/pricing (2026-12-26); the CLI does not report it
const used = Math.abs(+JSON.parse(out).adjustments.credits), left = Math.max(0, MONTHLY - used);
const money = x => '$' + x.toFixed(Number.isInteger(left) ? 0 : 2), n = new Date();
return [{ label: 'Monthly credit', used: 100 * used / MONTHLY, detail: `${money(left)} of ${money(MONTHLY)} left`,
  ends: new Date(Date.UTC(n.getUTCFullYear(), n.getUTCMonth() + 1, 1)).toISOString(), credit: true }];
