// name: AWS
// type: compute
// link: https://console.aws.amazon.com/billing/home#/credits
// cmd: aws billing get-credits --output json --start-date $(date -v-360d +%Y-%m-%d) --account-id $(aws sts get-caller-identity --query Account --output text)
const amt = a => Math.abs(+a.currencyAmount), date = d => new Date(typeof d === 'number' ? d * 1000 : d);
const usd = (x, cents) => '$' + x.toFixed(cents ? 2 : 0);
const active = JSON.parse(out).credits.filter(c => c.creditStatus !== 'DISABLED' && amt(c.remainingAmount) > 0 && !(c.endDate && date(c.endDate) < new Date()));
const whole = x => Number.isInteger(+x.toFixed(2)), cents = !active.every(c => whole(amt(c.estimatedAmount || c.remainingAmount)) && whole(amt(c.initialAmount)));
return active.map(c => {
  const left = amt(c.estimatedAmount || c.remainingAmount), total = amt(c.initialAmount);
  return { label: c.description.split(':')[0], icon: 'cloud', used: 100 * (1 - left / total), detail: `${usd(left, cents)} of ${usd(total, cents)} left`,
    ends: c.endDate ? date(c.endDate).toISOString() : null, credit: true };
});
