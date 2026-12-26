"""潮尺: serve a self-contained page and a read-only, process-local HKO cache."""

import argparse
from collections import deque
from datetime import datetime, timedelta, timezone
from http.client import HTTPException
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import math
from pathlib import Path
import re
import ssl
from threading import Lock
from time import monotonic
from urllib.error import HTTPError, URLError
from urllib.request import build_opener, HTTPRedirectHandler, HTTPSHandler, Request
import webbrowser

ROOT = Path(__file__).resolve().parent
HOST = '127.0.0.1'
PORT = 8765
SOURCE = 'https://data.weather.gov.hk/weatherAPI/hko_data/tide/ALL_sc.csv'
HK = timezone(timedelta(hours=8))
INTERVAL, RETRY = 300, 30
LIMIT = 65536
MARKER = b'<!--CHAOCHI_SERVICE-->'
SERVICE = b'<meta name="chaochi-service" content="1">'


def station_names(path):
    stations = json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(stations, list) or len(stations) != 7:
        raise ValueError('测站目录需要七个测站')
    names = [s.get('sourceName') for s in stations if isinstance(s, dict)]
    if not all(isinstance(n, str) and n for n in names) or len(set(names)) != 7:
        raise ValueError('测站目录需要七个不同的来源站名')
    return set(names)


def validate(raw, names, received):
    """Reject the whole response on schema drift. Leave the original string intact."""
    lines = raw.removeprefix('\ufeff').replace('\r\n', '\n').removesuffix('\n').split('\n')
    expected = set(names)
    for i, line in enumerate(lines, 1):
        fields = [field.strip(' \t') for field in line.split(',')]
        if len(fields) != 4 or '\r' in line or '"' in line:
            raise ValueError(f'潮汐资料第 {i} 行格式异常，应为四列')
        if i == 1:
            if fields != ['潮汐站', '日期', '时间', '高度（米）']:
                raise ValueError('潮汐资料表头或单位变化，请复核')
            continue
        name, date, hour, level = fields
        if name not in names:
            # Do not echo unexpected external text into the UI.
            raise ValueError(f'潮汐资料第 {i} 行站名无法匹配，请复核')
        if name not in expected:
            raise ValueError(f'潮汐资料重复列出{name}，请复核')
        expected.remove(name)
        stamp = f'{date} {hour}'
        try:
            if not re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}', stamp):
                raise ValueError
            measured = datetime.fromisoformat(stamp).replace(tzinfo=HK)
        except ValueError:
            raise ValueError(f'{name}测量时刻格式异常，请复核') from None
        if measured > received:
            raise ValueError(f'{name}测量时刻晚于本机接收时间，请检查系统时钟和来源')
        if level not in ('---', '----') and not re.fullmatch(r'-?[0-9]{1,3}(?:\.[0-9]{1,2})?', level):
            raise ValueError(f'{name}潮位格式异常，请复核')
    if expected:
        raise ValueError('潮汐资料缺少测站行，请复核 ' + '、'.join(sorted(expected)))


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def download():
    opener = build_opener(HTTPSHandler(context=ssl.create_default_context()), NoRedirect())
    request = Request(SOURCE, headers={'User-Agent': 'WindWorld-Chaochi/1.0',
                                       'Accept': 'text/csv, text/plain;q=0.9',
                                       'Cache-Control': 'no-cache'})
    try:
        with opener.open(request, timeout=8) as response:
            if response.status != 200 or response.url != SOURCE:
                raise ValueError('潮汐资料来源或响应状态异常')
            expected = response.getheader('Content-Length')
            data = response.read(LIMIT + 1)
            if expected is not None and expected != str(len(data)) and len(data) <= LIMIT:
                raise ValueError('潮汐资料传输不完整，请重试')
    except HTTPError as error:
        if error.fp is not None:
            error.close()
        raise ValueError(f'潮汐资料请求失败（HTTP {error.code}）') from None
    except (URLError, HTTPException, OSError):
        raise ValueError('未能获取天文台资料，请检查网络连接') from None
    if len(data) > LIMIT:
        raise ValueError('潮汐资料超过 64 KiB，请复核来源')
    try:
        return data.decode('utf-8')
    except UnicodeDecodeError:
        raise ValueError('潮汐资料并非 UTF-8，请复核来源') from None


class TideCache:
    """One in-flight download for all tabs. No polling when nobody is viewing the page."""

    def __init__(self, names):
        self.names = names
        self.lock = Lock()
        self.history = deque(maxlen=72)
        self.next_fetch = 0
        self.last_success = self.error = None

    def read(self):
        with self.lock:
            if monotonic() >= self.next_fetch:
                try:
                    raw = download()
                    now = datetime.now(HK)
                    validate(raw, self.names, now)
                    stamp = now.isoformat(timespec='milliseconds')
                    if self.last_success and stamp < self.last_success:
                        raise ValueError('本机时间回退，请检查系统时钟')
                    if not self.history or raw != self.history[-1]['raw']:
                        self.history.append(dict(version=None, url=SOURCE, receivedAt=stamp, raw=raw))
                    self.last_success = stamp
                    self.error = None
                except ValueError as error:
                    self.error = str(error)
                self.next_fetch = monotonic() + (RETRY if self.error else INTERVAL)
            return dict(snapshots=list(self.history), lastSuccess=self.last_success, error=self.error,
                        retryAfter=max(1, math.ceil(self.next_fetch - monotonic())))


class Handler(BaseHTTPRequestHandler):
    server_version = 'Chaochi'
    sys_version = ''
    timeout = 15

    def log_message(self, *args):
        # Do not print user-controlled request targets to the local terminal.
        pass

    def send_bytes(self, code, mime, data):
        self.send_response(code)
        self.send_header('Content-Type', mime + '; charset=utf-8')
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Cross-Origin-Resource-Policy', 'same-origin')
        self.send_header('Referrer-Policy', 'no-referrer')
        self.send_header('Content-Security-Policy',
                         "default-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'; "
                         "script-src 'unsafe-inline' blob:; style-src 'unsafe-inline'; img-src data: blob:; "
                         "font-src data:; worker-src blob:; connect-src 'self' data: blob:")
        self.end_headers()
        if self.command != 'HEAD':
            try:
                self.wfile.write(data)
            except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
                pass

    def do_GET(self):
        port = self.server.server_port
        host = HOST if port == 80 else f'{HOST}:{port}'
        origin = 'http://' + host
        if (self.headers.get_all('Host') != [host]
                or self.headers.get_all('Origin', [origin]) != [origin]
                or self.headers.get_all('Sec-Fetch-Site', ['none']) not in (['same-origin'], ['none'])):
            return self.send_bytes(403, 'text/plain', b'Local requests only')
        # Accept only literal paths, including on Python versions that normalize leading slashes.
        target = self.requestline.split()[1]
        if target.partition('?')[0] in ('/', '/index.html'):
            return self.send_bytes(200, 'text/html', self.server.html)
        if target == '/api/tides' and self.command == 'GET':
            body = json.dumps(self.server.cache.read(), ensure_ascii=False, separators=(',', ':'))
            return self.send_bytes(200, 'application/json', body.encode('utf-8'))
        return self.send_bytes(404, 'text/plain', b'Not found')

    do_HEAD = do_GET


def create_server(html, port=PORT):
    page = Path(html).read_bytes()
    if page.count(MARKER) != 1:
        raise ValueError('未找到唯一的潮尺服务标记，请重新导出网页')
    names = station_names(ROOT / 'data' / 'stations.json')
    if not 0 <= port <= 65535:
        raise ValueError('端口范围为 0 至 65535')
    server = ThreadingHTTPServer((HOST, port), Handler)
    server.html = page.replace(MARKER, SERVICE)
    server.cache = TideCache(names)
    return server


def serve(html: Path, port: int = PORT, open_browser: bool = True) -> int:
    with create_server(html, port) as server:
        url = f'http://{HOST}:{server.server_port}/'
        print(f'潮尺 · 本机只读服务 {url}   按 Ctrl+C 停止', flush=True)
        if open_browser:
            webbrowser.open(url)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
    return 0


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='启动潮尺本机只读服务')
    parser.add_argument('--port', type=int, default=PORT, help='监听端口，0 表示自动分配')
    parser.add_argument('--no-open', action='store_true', help='不自动打开浏览器')
    args = parser.parse_args()
    try:
        raise SystemExit(serve(ROOT / 'index.html', args.port, not args.no_open))
    except (ValueError, OSError) as error:
        parser.error(str(error))
