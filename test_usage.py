# Run: python3 test_usage.py
from datetime import datetime, timezone
from importlib.machinery import SourceFileLoader
import sys
sys.dont_write_bytecode = True
rows = SourceFileLoader("usage", "./usage").load_module().rows
now = datetime(2026, 1, 2, tzinfo=timezone.utc)
def svc(updated, error=None, items=None, hours=0):
    return dict(name="A", type="compute", hours=hours, updated=updated, error=error, items=items or [])
item = dict(label="x", detail="1 left", used=25, credit=True, ends="2026-01-03T00:00:00.000Z")
one = lambda *a, **k: rows({"services": [svc(*a, **k)]}, now)[0]
fresh, old = "2026-01-01T23:30:00Z", "2026-01-01T20:00:00Z"
assert one(fresh, items=[item])["left_percent"] == 75
assert not one(fresh, items=[item])["stale"]
assert one(old, items=[item])["stale"]
assert not one(old, items=[item], hours=6)["stale"]
assert one(fresh, "failed", [item])["stale"]
assert one(fresh, items=[{**item, "ends": "2026-01-01T23:59:00Z"}])["stale"]
assert one(None)["label"] is None
two = rows({"services": [svc(fresh, items=[{**item, "ends": None}, item])]}, now)
assert [r["ends"] for r in two] == [item["ends"], None]
print("ok")
