# name: Kaggle
# type: compute
# link: https://www.kaggle.com/settings
import csv, io, json, subprocess
from datetime import datetime, timezone
out = subprocess.check_output(["kaggle", "-W", "quota", "--csv"], text=True)
rows = csv.DictReader(io.StringIO(out[out.index("resource"):]))
h = lambda s: float(s.rstrip("h"))
print(json.dumps([dict(label=r["resource"] + " hours", used=100 * h(r["used"]) / h(r["total"]),
    detail=f'{round(h(r["remaining"]), 1):g} of {h(r["total"]):g} h left', credit=True, long=True,
    ends=datetime.fromisoformat(r["refreshAt"]).astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")) for r in rows]))
