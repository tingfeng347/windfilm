"""Re-fetch the reviewed window without overwriting the archived evidence."""

from datetime import datetime
from hashlib import sha256
import json
from pathlib import Path
from urllib.parse import quote
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parent
CSV = "https://data.weather.gov.hk/weatherAPI/hko_data/tide/ALL_sc.csv"
API = "https://app.data.gov.hk/v1/historical-archive/"
LAYER = ("https://portal.csdi.gov.hk/server/rest/services/common/"
         "hko_rcd_1634874483073_96594/FeatureServer/0/query"
         "?where=1%3D1&outFields=*&outSR=4326&returnGeometry=true&f=json")


def fetch(url):
    with urlopen(url, timeout=30) as response:
        return response.read()


def main():
    sources = json.loads((ROOT / "sources.json").read_bytes())
    records = json.loads((ROOT / "archive.json").read_bytes())
    query = "?url=" + quote(CSV, safe="")
    versions = API + "list-file-versions" + query + "&start=20250924&end=20250924"
    if sources["tides"]["versions"]["url"] != versions:
        raise ValueError("Archive index URL changed")
    stamps = json.loads(fetch(versions))["timestamps"]
    window = sorted(t for t in stamps if "20250924-1034" <= t <= "20250924-1055")
    if window != [datetime.fromisoformat(r["version"]).strftime("%Y%m%d-%H%M") for r in records]:
        raise ValueError(f"Archive window changed: {window}")
    for stamp, record in zip(window, records):
        url = API + "get-file" + query + "&time=" + stamp
        raw = fetch(url)
        if (record["url"] != url or record["sha256"] != sha256(raw).hexdigest()
                or (ROOT / f"{stamp[-4:]}.csv").read_bytes() != raw):
            raise ValueError(f"{stamp}: URL, digest or source bytes changed")
        print(f"{stamp}  {len(raw)} bytes  OK")

    # The server can reorder features and reformat JSON. Compare station identities
    # and unrounded WGS84 positions, preserving the captured response on disk.
    def positions(raw):
        doc = json.loads(raw)
        if doc["spatialReference"]["wkid"] != 4326:
            raise ValueError("Unexpected spatial reference")
        return sorted((f["attributes"]["TideStation_sc"], f["geometry"]["x"], f["geometry"]["y"])
                      for f in doc["features"])

    meta = sources["coordinates"]
    raw = (ROOT / "csdi.json").read_bytes()
    if (meta["url"] != LAYER or meta["sha256"] != sha256(raw).hexdigest()
            or positions(raw) != positions(fetch(LAYER))):
        raise ValueError("CSDI source or coordinates changed")
    print(f"CSDI  {len(positions(raw))} station positions  OK")


if __name__ == "__main__":
    main()
