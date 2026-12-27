# name: Claude
# link: https://claude.ai/settings/usage
import json, re, subprocess, sys
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

def when(s, now=None):
    m = re.match(r"(?:(\w{3}) (\d+)(?:, (\d{4}))?(?:,? at |, ))?(\d+)(?::(\d+))?(am|pm) \((.+?)\)", s)
    if not m: return None
    mon, day, yr, hr, mi, ap, tz = m.groups()
    now = now or datetime.now(ZoneInfo(tz))
    t = now.replace(hour=int(hr) % 12 + 12 * (ap == "pm"), minute=int(mi or 0), second=0, microsecond=0)
    if mon:
        t = t.replace(year=int(yr or t.year), month=datetime.strptime(mon, "%b").month, day=int(day))
        if not yr and t < now - timedelta(days=180): t = t.replace(year=t.year + 1)
    elif t < now: t += timedelta(days=1)
    return t.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

def name(s):
    s = re.sub(r"week \((.+)\)", r"weekly, \1", s.replace("Current ", ""))
    return s[0].upper() + s[1:]

def parse(out, now=None):
    r = []
    for m in re.finditer(r"^(Current [^:\n]+): (\d+)% used(.*)$", out, re.M):
        e = re.search(r"resets (.+)$", m[3])
        r.append(dict(label=name(m[1]), used=int(m[2]),
                      detail=f"{100 - int(m[2])}% left", ends=e and when(e[1], now), credit=False, long="week" in m[1]))
    return r

if "--test" in sys.argv:
    now = datetime(2026, 12, 31, 23, 0, tzinfo=ZoneInfo("Asia/Shanghai"))
    r = parse("Current session: 5% used · resets 1:30am (Asia/Shanghai)\n"
              "Current week (all models): 2% used · day 6 of 7 · resets Jan 2 at 6pm (Asia/Shanghai)", now)
    assert [x["ends"] for x in r] == ["2026-12-31T17:30:00Z", "2027-01-02T10:00:00Z"], r
    assert when("Jan 3, 2027 at 6pm (Asia/Shanghai)", now) == "2027-01-03T10:00:00Z"
    print("ok"); sys.exit()
p = subprocess.run(["claude", "--no-session-persistence", "-p", "/usage"], capture_output=True, text=True, stdin=subprocess.DEVNULL)
r = parse(p.stdout)
if not r: sys.exit("No usage found. If needed, run: claude auth login\n" + (p.stderr or p.stdout)[-200:])
print(json.dumps(r))
