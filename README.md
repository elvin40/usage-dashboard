# Usage Dashboard

A Mac app that shows unused free credits and usage limits in one window: Claude, Codex, ChatGPT, Gemini, Grok, Modal, Kaggle, Google Cloud, and AWS. It reads everything automatically. A border marks credit that you will lose soon.

![The dashboard with example data](screenshot.png)

This is a personal project, shared as is, with no support. It reads your own accounts on your own Mac and sends the data nowhere.

## Run
- Built app: download the zip from Releases and unzip it. The app is not notarized, so allow it once in System Settings > Privacy & Security. It needs macOS 15 or later on Apple silicon.
- From source: `./build.sh` (needs Apple's free Swift compiler: `xcode-select --install`), then open `Usage Dashboard.app`.

## Setup (once)
Open Services (the check mark or ! at the top right). Switch off the services that you do not use.
- ChatGPT, Codex, Gemini, Grok, Google Cloud: click Sign in. The app keeps its own login, separate from your browser.
- Claude, Modal, Kaggle, Google Cloud, AWS: install and sign in to `claude`, `modal`, `kaggle`, `gcloud`, and `aws`. AWS also needs the `billing:GetCredits` permission.

## Agents and scripts
`./usage` prints the same data as a table, and `./usage --json` prints it for agents. The app must be open to keep it current. See [AGENTS.md](AGENTS.md).

## History
When a limit resets, the app adds its last reading to `~/Library/Application Support/Usage Dashboard/history.jsonl`. The app reads hourly and only while it is open, so the last hour before a reset can be missing.

## Add or change a service
Each file in `tools/` is one service, in JavaScript or Python. The app copies these files to `~/Library/Application Support/Usage Dashboard/tools` and runs them from there. Services > Open tools folder shows that folder. A new file there becomes a new service.

The header comments set `name`, `type` (compute or tokens), `link`, `hours` (minimum hours between refreshes), and either `cmd` (a command; its output is `out`) or nothing (the code runs inside the `link` page). The code returns a list of `{label, used, detail, ends, credit, long}`:
- `used`: percentage used.
- `ends`: when the credit ends or the limit resets.
- `credit`: true for credit that you lose at `ends`.
- `long`: true for a weekly or longer reset.

## Limits
- ChatGPT, Codex, Gemini, Grok, and Google Cloud are read from web pages or undocumented interfaces. They can stop working without notice, and automated access can be against a service's terms. Use them at your own risk.
- ChatGPT reports only what is left, so its percentages use the highest count the app has seen.
- `modal.js` assumes the $30 monthly Starter credit.
- `offers.js` and `duet.js` are time-limited promotions typed by hand. Use them as examples.

## License
MIT
