# For agents

## Read the data
Run `usage --json` (or `./usage --json` here). It prints one row per credit or limit, soonest end first. Without `--json` it prints a short table. Filters: `--type compute|tokens`, `--service NAME`.

- `left_percent`: percentage left; null if unknown. `detail` has the raw amount.
- `ends`: when the credit ends or the limit resets, in UTC.
- `expires`: true for credit that is lost at `ends`; false for a limit that resets.
- `applies_to`: the row is an offer for that service, not a balance.
- `stale`: do not rely on the row. `error` has the reason if the last read failed.

The data is a snapshot, not a reservation. Check the service itself before you start a large job.

The app writes `~/Library/Application Support/Usage Dashboard/status.json` after each read, only while it is open. Do not edit `status.json` or `cache.json`. Do not parse `cache.json`; its dates count from 2001.

`history.jsonl` in the same folder has one line for each limit whose reset passed: `used` is the last reading before the reset, and `read` is when the app took it.

## Change the code
- `Main.swift` is the app, `tools/` has one script per service (format: README), and `usage` is the command.
- Check: `python3 test_usage.py`. Build: `./build.sh`.
- The repo is public. Keep account data, host names, and keys out of it.
