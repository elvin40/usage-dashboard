# name: Modal
# type: compute
# link: https://modal.com/settings/usage
import json, subprocess
from datetime import datetime, timezone
MONTHLY = 30.0  # Starter plan credit, modal.com/pricing (2026-12-26); the CLI does not report it
d = json.loads(subprocess.check_output(["modal", "billing", "summary", "--json"], text=True))
used = abs(float(d["adjustments"]["credits"]))
n = datetime.now(timezone.utc)
end = datetime(n.year + n.month // 12, n.month % 12 + 1, 1, tzinfo=timezone.utc)
left = max(0, MONTHLY - used)
money = lambda x: f"${x:.0f}" if left == int(left) else f"${x:.2f}"
print(json.dumps([dict(label="Monthly credit", used=100 * used / MONTHLY, detail=f"{money(left)} of {money(MONTHLY)} left",
                       ends=end.strftime("%Y-%m-%dT%H:%M:%SZ"), credit=True)]))
