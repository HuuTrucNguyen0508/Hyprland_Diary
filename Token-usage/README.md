# Local 24-hour token report

## Start here

This builds an offline HTML report from local Codex and Claude usage logs. It groups the preceding 24 hours by project, provider, model, and hour. The generator and template already existed before this October 2026 documentation update; neither was changed or rerun here.

Python 3 and its standard library are enough. Run from the diary checkout:

```bash
python3 Token-usage/generate.py
xdg-open Token-usage/last-24h.html
```

The only option is `--end`. It sets the window's exclusive end, with the start exactly 24 hours earlier. Use an explicit timezone for reproducibility:

```bash
python3 Token-usage/generate.py --end '2026-10-08T12:00:00+02:00'
```

Each run overwrites `Token-usage/last-24h.html` and `Token-usage/usage.json`, and prints totals and diagnostics to stdout. The script resolves its output directory from its own path, regardless of the current working directory. There is no service, refresh daemon, or output-directory option.

## Inputs and counting

| Input | Use |
|---|---|
| `~/.codex-pro/sessions/**/*.jsonl` | Codex Pro cumulative token events |
| `~/.codex/sessions/**/*.jsonl` | Codex Plus cumulative token events |
| `~/.claude/projects/**/*.jsonl` | Claude assistant message usage |
| `~/.t3/userdata/statev2.sqlite` | Optional read-only project/worktree lookup |

The generator attributes each event using its recorded working directory. T3's database supplies project names when available; otherwise known code/worktree roots or the directory name supply the label. Nested project roots take precedence.

Codex totals use differences between cumulative snapshots, suppress repeated snapshots and replayed fork events, and handle counter resets using the last usage entry when available. Claude messages deduplicate by message ID and retain the largest reported fields across repeated content blocks.

`input` includes cache reads, and for Claude also cache writes. `cached` and `written` are subsets, so do not add them to input again. `reasoning` is a detail of output when the log exposes it. `total` is input plus output. `requests` counts retained log events, not necessarily every backend request. The generator asserts the input/output identity and that cached input does not exceed input.

## Limits and privacy

This report measures the logs present on disk. Missing, removed, malformed, or zero-usage records can leave gaps. Inspect `diagnostics` before comparing runs. Event timestamps determine hour buckets; they do not show when every token inside a request was generated. Buckets begin at the rolling window start rather than a rounded clock hour. The display timezone is `Europe/Paris`.

The optional T3 database uses specific table names and has no schema fallback. A different schema can stop generation. The generator also scans files by modification time, so restored older files can escape the scan even if their records fall inside the window.

The `quota` field is the latest quota snapshot found in scanned Codex Pro logs. It can be stale and does not include live Claude quota. Token totals are not subscription usage percentages, dollar charges, or an authoritative quota check. Use the provider's current usage display for those limits.

Generated outputs contain project names, usage history, model names, and quota metadata. Keep them local. [.gitignore](.gitignore) excludes the two output files; the documentation update preserves existing reports without regenerating or publishing them.

## Files and canonical paths

This topic's source files live directly in the diary checkout, `~/Documents/Code/Hyprland_Diary/Token-usage`. Prefer that current source if another copy drifts.

| File | Role |
|---|---|
| [generate.py](generate.py) | Log reader and report generator |
| [dashboard.template.html](dashboard.template.html) | Offline page template with embedded report data |
| `last-24h.html` | Private generated report |
| `usage.json` | Private generated aggregates and diagnostics |

The HTML was not edited or visually rechecked during this documentation-only update. No usage logs or generated data are included in the write-up.

## Related

- [Diary index](../README.md) lists the desktop work whose local sessions may appear in the report.
