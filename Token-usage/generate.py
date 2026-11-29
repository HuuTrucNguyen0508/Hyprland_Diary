#!/usr/bin/env python3
"""Build a private, offline report from local Codex and Claude usage logs."""
import argparse
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
import sqlite3

HOME = Path.home()
HERE = Path(__file__).resolve().parent
FIELDS = ('input', 'cached', 'written', 'output', 'reasoning', 'total', 'requests')


def timestamp(value):
    try:
        return datetime.fromisoformat(value.replace('Z', '+00:00')).astimezone(timezone.utc)
    except (ValueError, AttributeError):
        return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--end', help='ISO timestamp; defaults to now')
    args = parser.parse_args()
    end = timestamp(args.end) if args.end else datetime.now(timezone.utc)
    if end is None:
        parser.error('--end must be an ISO timestamp')
    start = end - timedelta(hours=24)
    roots = {}
    database = HOME / '.t3/userdata/statev2.sqlite'
    if database.exists():
        with sqlite3.connect(f'file:{database}?mode=ro', uri=True) as connection:
            for title, root in connection.execute('select title, workspace_root from projection_projects'):
                roots[str(Path(root).resolve())] = title
            for title, root in connection.execute('select p.title,t.worktree_path from projection_threads t join projection_projects p using(project_id) where worktree_path is not null'):
                roots[str(Path(root).resolve())] = title

    def project(cwd):
        if not cwd:
            return 'Unknown project'
        cwd = str(Path(cwd).resolve())
        for root in sorted(roots, key=len, reverse=True):
            if cwd == root or cwd.startswith(root + '/'):
                return roots[root]
        if cwd.startswith('/tmp/t3code-claude-title-'):
            return 'T3 title generation'
        for prefix in [HOME / 'Documents/Code', HOME / 'orca/projects', HOME / '.t3/worktrees']:
            try:
                return Path(cwd).relative_to(prefix).parts[0]
            except (ValueError, IndexError):
                pass
        return 'Home directory' if cwd == str(HOME) else Path(cwd).name

    diagnostics = Counter()
    events = []
    quotas = []
    seen_codex = set()
    for account in ['.codex-pro', '.codex']:
        for file in sorted((HOME / account / 'sessions').rglob('*.jsonl')):
            if file.stat().st_mtime < start.timestamp():
                continue
            diagnostics['codex_files_scanned'] += 1
            previous = None
            cwd = None
            session = str(file)
            model = 'Unknown'
            created = None
            fork = False
            for line in file.open():
                try:
                    item = json.loads(line)
                except json.JSONDecodeError:
                    diagnostics['malformed_lines'] += 1
                    continue
                payload = item.get('payload', {})
                if item.get('type') == 'session_meta':
                    cwd = payload.get('cwd')
                    session = payload.get('id', session)
                    created = timestamp(payload.get('timestamp'))
                    fork = bool(payload.get('forked_from_id'))
                if item.get('type') == 'turn_context':
                    cwd = payload.get('cwd', cwd)
                    model = payload.get('model', model)
                if item.get('type') != 'event_msg' or payload.get('type') != 'token_count':
                    continue
                time = timestamp(item.get('timestamp'))
                if time and payload.get('rate_limits'):
                    quotas.append({'at': time.isoformat(), 'account': account, 'limits': payload['rate_limits']})
                info = payload.get('info') or {}
                cumulative = info.get('total_token_usage')
                if not time or not cumulative:
                    continue
                if previous == cumulative:
                    diagnostics['codex_repeated_snapshots'] += 1
                    continue
                keys = ['input_tokens', 'cached_input_tokens', 'cache_write_input_tokens', 'output_tokens', 'reasoning_output_tokens', 'total_tokens']
                if previous is None:
                    # A fork can begin with the parent's cumulative baseline.
                    usage = info.get('last_token_usage', cumulative) if fork else cumulative
                elif cumulative.get('total_tokens', 0) < previous.get('total_tokens', 0):
                    diagnostics['codex_counter_resets'] += 1
                    usage = info.get('last_token_usage')
                    if not usage:
                        previous = cumulative
                        diagnostics['codex_unusable_resets'] += 1
                        continue
                else:
                    usage = {key: max(0, cumulative.get(key, 0) - previous.get(key, 0)) for key in keys}
                previous = cumulative.copy()
                if fork and created and time < created:
                    diagnostics['codex_inherited_events'] += 1
                    continue
                if not start <= time < end or not usage.get('total_tokens', 0):
                    continue
                # Replayed fork history preserves timestamps and cumulative counters.
                identity = (time.isoformat(), tuple(cumulative.get(k, 0) for k in keys))
                if identity in seen_codex:
                    diagnostics['codex_replayed_events'] += 1
                    continue
                seen_codex.add(identity)
                events.append({'at': time.isoformat(), 'project': project(cwd), 'provider': 'Codex Pro' if account == '.codex-pro' else 'Codex Plus', 'session': session, 'model': model,
                               'input': usage.get('input_tokens', 0), 'cached': usage.get('cached_input_tokens', 0), 'written': usage.get('cache_write_input_tokens', 0), 'output': usage.get('output_tokens', 0), 'reasoning': usage.get('reasoning_output_tokens', 0), 'total': usage.get('total_tokens', 0), 'requests': 1})

    claude = {}
    for file in sorted((HOME / '.claude/projects').rglob('*.jsonl')):
        if file.stat().st_mtime < start.timestamp():
            continue
        diagnostics['claude_files_scanned'] += 1
        for line in file.open():
            try:
                item = json.loads(line)
            except json.JSONDecodeError:
                diagnostics['malformed_lines'] += 1
                continue
            if item.get('type') != 'assistant':
                continue
            message = item.get('message') or {}
            usage = message.get('usage') or {}
            time = timestamp(item.get('timestamp'))
            if not time or not start <= time < end:
                continue
            if not message.get('id'):
                diagnostics['claude_missing_message_id'] += 1
                continue
            cached = usage.get('cache_read_input_tokens', 0) or 0
            written = usage.get('cache_creation_input_tokens', 0) or 0
            input_tokens = (usage.get('input_tokens', 0) or 0) + cached + written
            output_tokens = usage.get('output_tokens', 0) or 0
            if not input_tokens + output_tokens:
                diagnostics['claude_zero_usage_messages'] += 1
                continue
            event = {'at': time.isoformat(), 'project': project(item.get('cwd')), 'provider': 'Claude', 'session': item.get('sessionId', str(file)), 'model': message.get('model', 'Unknown'), 'input': input_tokens, 'cached': cached, 'written': written, 'output': output_tokens, 'reasoning': (usage.get('output_tokens_details') or {}).get('thinking_tokens', 0) or 0, 'total': input_tokens + output_tokens, 'requests': 1}
            key = message['id']
            if key in claude:
                diagnostics['claude_duplicate_message_blocks'] += 1
                # Assistant content blocks repeat message-level usage. Keep the
                # most complete snapshot rather than summing each content block.
                current = claude[key]
                for field in FIELDS:
                    current[field] = max(current[field], event[field])
                current['total'] = current['input'] + current['output']
            else:
                claude[key] = event
    events.extend(claude.values())
    events.sort(key=lambda event: event['at'])
    projects = sorted({e['project'] for e in events})
    providers = sorted({e['provider'] for e in events})
    cells = defaultdict(lambda: dict.fromkeys(FIELDS, 0))
    sessions = defaultdict(set)
    models = defaultdict(Counter)
    for event in events:
        hour = int((timestamp(event['at']) - start).total_seconds() // 3600)
        key = (hour, event['project'], event['provider'])
        for field in FIELDS:
            cells[key][field] += event[field]
        sessions[(event['project'], event['provider'])].add(event['session'])
        models[event['provider']][event['model']] += event['total']
        assert event['input'] + event['output'] == event['total'], event
        assert 0 <= event['cached'] <= event['input'], event
    report = {'start': start.isoformat(), 'end': end.isoformat(), 'timezone': 'Europe/Paris', 'projects': projects, 'providers': providers,
              'hours': [(start + timedelta(hours=i)).isoformat() for i in range(24)],
              'cells': [{'hour': k[0], 'project': k[1], 'provider': k[2], **v} for k, v in sorted(cells.items())],
              'sessions': [{'project': k[0], 'provider': k[1], 'count': len(v)} for k, v in sorted(sessions.items())],
              'models': dict(models), 'diagnostics': dict(diagnostics), 'quota': max((q for q in quotas if q['account'] == '.codex-pro'), key=lambda q: q['at'], default=None)}
    totals = {field: sum(e[field] for e in events) for field in FIELDS}
    report['totals'] = totals
    data = json.dumps(report, ensure_ascii=False, separators=(',', ':')).replace('<', '\\u003c')
    template = (HERE / 'dashboard.template.html').read_text()
    (HERE / 'last-24h.html').write_text(template.replace('__USAGE_DATA__', data))
    (HERE / 'usage.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({'window': [report['start'], report['end']], 'totals': totals, 'projects': {p: sum(e['total'] for e in events if e['project'] == p) for p in projects}, 'providers': {p: sum(e['total'] for e in events if e['provider'] == p) for p in providers}, 'diagnostics': diagnostics}, indent=2))


if __name__ == '__main__':
    main()
