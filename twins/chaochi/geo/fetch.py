"""Fetch the public Lands Department inputs for an optional cartography refresh.

The normal build uses the small pinned resource and never fetches these inputs.
"""
import hashlib
import json
import os
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import Request, urlopen

CACHE = Path(__file__).resolve().parents[3] / 'build/chaochi/sources'
TERRAIN = 'https://www.landsd.gov.hk/landsd_psi_data/SMO/data/Whole_HK_DTM_5m.zip'
BUILDINGS = ('https://portal.csdi.gov.hk/server/rest/services/common/'
             'landsd_rcd_1637211194312_35158/FeatureServer/0/query')
FILTER = 'Storeys>=7 OR (Shape__Area>1200 AND TopHeight>BaseHeight+4)'
HK = timezone(timedelta(hours=8))


def retrieve(url, name):
    path = CACHE / name
    if not path.exists():
        for attempt in range(4):
            try:
                with urlopen(Request(url, headers={'Accept-Encoding': 'identity'}), timeout=60) as response:
                    data = response.read()
                if name.endswith('json') and 'features' not in json.loads(data):
                    raise ValueError(data[:300])
                if name.endswith('zip') and not data.startswith(b'PK'):
                    raise ValueError('地形档案错误')
                path.write_bytes(data)
                break
            except (ValueError, OSError):
                if attempt == 3:
                    raise
                time.sleep(2 ** attempt)
    raw = path.read_bytes()
    print(name, len(raw), flush=True)
    return raw, dict(receivedAt=datetime.fromtimestamp(os.stat(path).st_mtime, HK).isoformat(timespec='seconds'),
                     sha256=hashlib.sha256(raw).hexdigest())


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    _, terrain = retrieve(TERRAIN, 'Whole_HK_DTM_5m.zip')
    horizon = []
    for lon in (113, 114):
        name = f'N22E{lon}.hgt.gz'
        _, metadata = retrieve('https://s3.amazonaws.com/elevation-tiles-prod/skadi/N22/'+name, name)
        horizon.append(dict(name=name, **metadata))
    pages = []
    seen = set()
    for page in range(100):
        params = dict(where=FILTER, outFields='OBJECTID,BaseHeight,TopHeight,Storeys', orderByFields='OBJECTID ASC',
                      outSR=2326, geometryPrecision=1, maxAllowableOffset=1, returnGeometry='true',
                      resultRecordCount=1500, resultOffset=1500 * page, f='json')
        raw, info = retrieve(BUILDINGS + '?' + urlencode(params), f'buildings-{page:03}.json')
        payload = json.loads(raw)
        if payload['spatialReference'].get('latestWkid', payload['spatialReference']['wkid']) != 2326:
            raise ValueError('建筑坐标系不匹配')
        for item in payload['features']:
            oid = item['attributes']['OBJECTID']
            if oid in seen:
                raise ValueError('分页返回重复建筑，请重新获取同一数据发布批次')
            seen.add(oid)
        pages.append(info)
        if not payload.get('exceededTransferLimit'):
            break
        time.sleep(.45)
    else:
        raise ValueError('建筑图层超出预期页数')
    (CACHE / 'inputs.json').write_text(json.dumps(dict(terrain=terrain, pages=pages, count=len(seen), horizon=horizon), indent=2), 'utf8')


if __name__ == '__main__':
    main()
