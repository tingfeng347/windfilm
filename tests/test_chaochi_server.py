"""Offline transport and fault checks. The network source is never contacted here."""

from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta
from http.client import HTTPConnection, IncompleteRead
from io import BytesIO
import json
from pathlib import Path
import ssl
from tempfile import TemporaryDirectory
from threading import Event, Thread
import unittest
from unittest.mock import Mock, patch
from urllib.error import HTTPError, URLError

from twins.chaochi import server


# HKO via DATA.GOV.HK, archive version 2025-09-24 10:40 HKT. The copy here keeps the
# transport tests independent of the export bundle. See docs/digital-twin-review.md.
CSV = '\ufeff' + """潮汐站,日期,时间,高度（米）
鰂鱼涌,2025-09-24,10:35,3.40
石壁,2025-09-24,10:35,3.41
尖鼻咀,2025-09-24,10:35,3.14
大庙湾,2025-09-24,10:35,3.13
大埔滘,2025-09-24,10:35,3.42
大澳,2025-09-24,10:30,3.40
横澜岛,2025-09-24,10:35,----"""
NEXT = CSV.replace('10:30,3.40', '10:35,3.45')
NAMES = {row.split(',')[0] for row in CSV.splitlines()[1:]}
NOW = datetime(2025, 9, 24, 10, 40, tzinfo=server.HK)


class Source(unittest.TestCase):
    def test_source_contract(self):
        lines = CSV.removeprefix('\ufeff').replace('----', '---').replace('3.13', '-0.01').splitlines()
        mixed = '\r\n'.join([lines[0], *reversed(lines[1:])]) + '\r\n'
        for text in (CSV, NEXT, mixed, mixed.replace(',', ' \t, ')):
            server.validate(text, NAMES, NOW)

    def test_reject_whole_batch_on_schema_or_clock_errors(self):
        for bad, message in [
            (CSV.replace('（米）', '（厘米）'), '表头'),
            (CSV.replace('大澳', '未知站'), '第 7 行站名'),
            (CSV.replace('石壁', '大澳'), '重复'),
            (CSV.rsplit('\n', 1)[0], '横澜岛'),
            (CSV.replace('大埔滘,', '大埔滘,,'), '四列'),
            (CSV.replace('2025-09-24', '2025-02-29'), '时刻'),
            (CSV.replace('10:35', '24:00'), '时刻'),
            (CSV.replace('10:35', '10:41'), '系统时钟'),
            (CSV.replace('10:35', '1:35'), '时刻'),
            (CSV.replace('鰂鱼涌', '"鰂鱼涌"'), '四列'),
            (CSV + '\r', '四列'),
            (CSV + '\n\n', '四列'),
        ]:
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                server.validate(bad, NAMES, NOW)
        for value in ('', '--', '-----', '0.333', '3.2m', '5e3', 'Inf', '１００', '1000'):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, '潮位'):
                server.validate(CSV.replace('3.13', value), NAMES, NOW)

    def test_fixed_url_verified_tls_no_redirect_and_bounded_read(self):
        payload = CSV.encode('utf8')
        response = BytesIO(payload)
        response.status, response.url = 200, server.SOURCE
        response.getheader = Mock(return_value=str(len(payload)))
        with patch.object(server, 'build_opener') as opener:
            opener.return_value.open.return_value = response
            self.assertEqual(server.download(), CSV)
        https, redirect = opener.call_args.args
        self.assertTrue(https._context.check_hostname)
        self.assertEqual(https._context.verify_mode, ssl.CERT_REQUIRED)
        self.assertIsNone(redirect.redirect_request(None, None, 302, '', {}, 'http://example.invalid'))
        args = opener.return_value.open.call_args
        self.assertEqual(args.args[0].full_url, server.SOURCE)
        self.assertGreater(args.kwargs['timeout'], 0)
        self.assertTrue(response.closed)

    def test_bad_responses_and_failures_are_actionable(self):
        with patch.object(server, 'build_opener') as opener:
            request = opener.return_value.open
            for payload, declared, code, message in [
                (b'\xff', '1', 200, 'UTF-8'),
                (b'X' * (server.LIMIT + 1), None, 200, '64 KiB'),
                (b'x', '2', 200, '不完整'),
                (b'x', '1', 206, '状态异常')
            ]:
                with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                    response = request.return_value = BytesIO(payload)
                    response.status, response.url = code, server.SOURCE
                    response.getheader = Mock(return_value=declared)
                    server.download()
            for failure in (URLError('offline'), TimeoutError(), IncompleteRead(b'')):
                request.side_effect = failure
                with self.assertRaisesRegex(ValueError, '网络'):
                    server.download()
            request.side_effect = HTTPError(server.SOURCE, 302, 'redirect', {}, None)
            with self.assertRaisesRegex(ValueError, 'HTTP 302'):
                server.download()


class Cache(unittest.TestCase):
    def test_cold_failure_recovery_repeat_corrupt_repeat_recovery(self):
        cache = server.TideCache(NAMES)
        with patch.object(server, 'download', side_effect=[
                ValueError('网络中断'), CSV, CSV, CSV.replace('石壁', '未知'), NEXT
        ]) as source, patch.object(server, 'monotonic') as clock, patch.object(server, 'datetime', wraps=datetime) as wall:
            clock.return_value = 0
            wall.now.return_value = NOW
            first = cache.read()
            self.assertEqual(first, dict(snapshots=[], lastSuccess=None, error='网络中断', retryAfter=30))
            clock.return_value = 29.6
            self.assertEqual(cache.read()['retryAfter'], 1)
            self.assertEqual(source.call_count, 1)
            clock.return_value = 30
            success = cache.read()
            self.assertIsNone(success['error'])
            self.assertEqual(success['retryAfter'], 300)
            self.assertEqual(success['snapshots'], [
                dict(raw=CSV, url=server.SOURCE, version=None, receivedAt='2025-09-24T10:40:00.000+08:00')
            ])
            wall.now.return_value = NOW + timedelta(minutes=5)
            clock.return_value = 330
            repeated = cache.read()
            self.assertNotEqual(repeated['lastSuccess'], success['lastSuccess'])
            self.assertEqual(repeated['snapshots'], success['snapshots'])
            clock.return_value = 630
            failed = cache.read()
            self.assertIn('站名', failed['error'])
            self.assertEqual(failed['snapshots'], repeated['snapshots'])
            self.assertEqual(failed['lastSuccess'], repeated['lastSuccess'])
            self.assertEqual(failed['retryAfter'], 30)
            wall.now.return_value = NOW + timedelta(minutes=11)
            clock.return_value = 660
            recovered = cache.read()
            self.assertEqual([s['raw'] for s in recovered['snapshots']], [CSV, NEXT])
            self.assertIsNone(recovered['error'])
            self.assertEqual(source.call_count, 5)

    def test_bounded_window_and_host_clock_regression(self):
        cache = server.TideCache(NAMES)
        with patch.object(server, 'download', side_effect=[CSV, NEXT] * 40), \
                patch.object(server, 'monotonic') as clock, patch.object(server, 'datetime', wraps=datetime) as wall:
            for i in range(75):
                clock.return_value = 300 * i
                wall.now.return_value = NOW + timedelta(seconds=300 * i)
                before = cache.read()
            self.assertEqual(len(before['snapshots']), 72)
            self.assertEqual(before['snapshots'][0]['raw'], NEXT)
            clock.return_value = 300 * 75
            wall.now.return_value = NOW
            after = cache.read()
            self.assertIn('时间回退', after['error'])
            self.assertEqual(after['lastSuccess'], before['lastSuccess'])
            self.assertEqual(after['snapshots'], before['snapshots'])


class LocalHTTP(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        root = Path(folder.name)
        patcher = patch.object(server, 'ROOT', root)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.file = root / 'index.html'
        self.file.write_bytes(b'<html><head>' + server.MARKER + b'</head></html>')
        self.names = root / 'data' / 'stations.json'
        self.names.parent.mkdir()
        self.names.write_text(json.dumps([dict(sourceName=name) for name in NAMES]), encoding='utf8')
        service = server.create_server(self.file, 0)
        self.addCleanup(service.server_close)
        self.host, self.port = service.server_address
        self.assertEqual(self.host, '127.0.0.1')
        thread = Thread(target=service.serve_forever, args=(.01,), daemon=True)
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(service.shutdown)

    def request(self, path='/api/tides', method='GET', **headers):
        client = HTTPConnection(self.host, self.port, timeout=5)
        try:
            client.request(method, path, headers=headers)
            reply = client.getresponse()
            return reply.status, reply.headers, reply.read()
        finally:
            client.close()

    def test_page_marker_routing_and_read_only_surface(self):
        with patch.object(server, 'download') as source:
            for path in ('/', '/?backend=webgl2', '/index.html'):
                status, headers, body = self.request(path)
                self.assertEqual(status, 200)
                self.assertIn(server.SERVICE, body)
                self.assertNotIn(server.MARKER, body)
                self.assertIsNone(headers.get('Access-Control-Allow-Origin'))
                self.assertEqual(headers['Cache-Control'], 'no-store')
                self.assertIn("frame-ancestors 'none'", headers['Content-Security-Policy'])
            self.assertIn(server.MARKER, self.file.read_bytes())
            self.assertEqual(self.request('/', 'HEAD')[2], b'')
            for path in ('/server.py', '/data/stations.json', '/api/tides?url=x', '//api/tides', '/%2e%2e/'):
                self.assertEqual(self.request(path)[0], 404, path)
            for headers in [{'Host': 'localhost'}, {'Origin': 'null'}, {'Origin': 'http://127.0.0.1:81'},
                            {'Sec-Fetch-Site': 'cross-site'}, {'Sec-Fetch-Site': 'same-site'}]:
                self.assertEqual(self.request(**headers)[0], 403)
            for method in ('POST', 'PUT', 'DELETE', 'OPTIONS'):
                self.assertGreaterEqual(self.request(method=method)[0], 400)
            source.assert_not_called()

    def test_concurrent_windows_share_one_download(self):
        arrived, release = Event(), Event()

        def fetch():
            arrived.set()
            self.assertTrue(release.wait(4))
            return CSV

        with patch.object(server, 'download', side_effect=fetch) as source, ThreadPoolExecutor(4) as pool:
            futures = [pool.submit(self.request, Origin=f'http://{self.host}:{self.port}',
                                   **{'Sec-Fetch-Site': 'same-origin'}) for _ in range(4)]
            self.assertTrue(arrived.wait(4))
            release.set()
            results = [future.result() for future in futures]
            source.assert_called_once_with()
        for status, headers, body in results:
            self.assertEqual(status, 200)
            self.assertIn('application/json', headers['Content-Type'])
            self.assertEqual(json.loads(body)['snapshots'][0]['raw'], CSV)
        self.assertEqual(len({json.loads(body)['lastSuccess'] for _, _, body in results}), 1)

    def test_reject_unusable_bundle(self):
        for bad in (None, {}, [], [None] * 7, [{'sourceName': '重复'}] * 7):
            self.names.write_text(json.dumps(bad), encoding='utf8')
            with self.assertRaisesRegex(ValueError, '测站目录'):
                server.create_server(self.file, 0)
        for bad in (b'', server.MARKER * 2):
            self.file.write_bytes(bad)
            with self.assertRaisesRegex(ValueError, '标记'):
                server.create_server(self.file, 0)
