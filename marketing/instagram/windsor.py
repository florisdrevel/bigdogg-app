"""Minimal Windsor.ai MCP client for scheduled runs that don't have the Windsor connector loaded.

The Windsor API key is NOT in this repo: it is saved as a network secret on the cloud environment for
host mcp.windsor.ai, and the session's proxy injects it into the Authorization header. The placeholder
below is replaced on the way out.

    python3 windsor.py tools                       # list tool names
    python3 windsor.py call <tool> '<json args>'   # call a tool, print its result
e.g.
    python3 windsor.py call get_connectors '{}'
    python3 windsor.py call execute_action '{"connector":"instagram","action":"create_carousel_post",
        "account":"17841424190572605","params":{...}}'
"""
import json, sys, urllib.request

URL = 'https://mcp.windsor.ai/social_media/'
HEADERS = {'Content-Type': 'application/json', 'Accept': 'application/json, text/event-stream',
           'Authorization': 'Bearer placeholder-replaced-by-proxy'}


def _post(body, session=None):
    h = dict(HEADERS)
    if session:
        h['Mcp-Session-Id'] = session
    req = urllib.request.Request(URL, data=json.dumps(body).encode(), headers=h, method='POST')
    with urllib.request.urlopen(req, timeout=300) as r:
        sid = r.headers.get('Mcp-Session-Id') or session
        raw = r.read().decode()
        ctype = r.headers.get('Content-Type', '')
    if not raw.strip():
        return None, sid
    if 'text/event-stream' in ctype:
        msgs = [json.loads(l[5:]) for l in raw.splitlines() if l.startswith('data:') and l[5:].strip()]
        msg = next((m for m in reversed(msgs) if 'id' in m), msgs[-1] if msgs else None)
    else:
        msg = json.loads(raw)
    return msg, sid


def session():
    msg, sid = _post({'jsonrpc': '2.0', 'id': 1, 'method': 'initialize', 'params': {
        'protocolVersion': '2025-06-18', 'capabilities': {}, 'clientInfo': {'name': 'bigdogg-ig', 'version': '1'}}})
    _post({'jsonrpc': '2.0', 'method': 'notifications/initialized'}, sid)
    return sid


def tools(sid):
    msg, _ = _post({'jsonrpc': '2.0', 'id': 2, 'method': 'tools/list'}, sid)
    return msg['result']['tools']


def call(sid, name, args):
    msg, _ = _post({'jsonrpc': '2.0', 'id': 3, 'method': 'tools/call', 'params': {'name': name, 'arguments': args}}, sid)
    if 'error' in msg:
        raise SystemExit(json.dumps(msg['error']))
    res = msg['result']
    text = '\n'.join(c.get('text', '') for c in res.get('content', []) if c.get('type') == 'text')
    if res.get('isError'):
        raise SystemExit(text)
    return text


if __name__ == '__main__':
    sid = session()
    if sys.argv[1] == 'tools':
        for t in tools(sid):
            print(t['name'])
    elif sys.argv[1] == 'call':
        print(call(sid, sys.argv[2], json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}))
