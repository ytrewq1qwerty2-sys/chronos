"""Resample the Copernicus GLO-30 N56 E037 point grid for Godot."""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
LAT, LON = 56.301, 37.499952
STEP, HALF = 5, 320


def sample(path):
    with Image.open(path) as tif:
        # ModelTiepointTag specifies the centre of the first PixelIsPoint sample.
        keys = np.asarray(tif.tag_v2[34735][4:]).reshape(-1, 4)
        codes = {key: value for key, tag, count, value in keys if tag == 0}
        if codes.get(1025) != 2 or codes.get(2048) != 4326:
            raise ValueError("Expected a WGS84 PixelIsPoint GeoTIFF")
        i, j, _, west, north, _ = tif.tag_v2[33922]
        dx, dy, _ = tif.tag_v2[33550]
        elevation = np.asarray(tif)

    # Local tangent approximation on WGS84, in metres per radian.
    a = 6378137.0
    f = 1 / 298.257223563
    e2 = f * (2 - f)
    lat = np.radians(LAT)
    w = np.sqrt(1 - e2 * np.sin(lat) ** 2)
    meridian = a * (1 - e2) / w**3
    parallel = a * np.cos(lat) / w
    offsets = np.arange(-HALF, HALF + STEP, STEP)
    rows = j + (north - LAT - np.degrees(offsets / meridian)) / dy
    cols = i + (LON - west + np.degrees(offsets[:, None] / parallel)) / dx
    r, c = np.floor(rows).astype(int), np.floor(cols).astype(int)
    if r.min() < 0 or c.min() < 0 or r.max() + 1 >= elevation.shape[0] or c.max() + 1 >= elevation.shape[1]:
        raise ValueError("Requested area exceeds source tile")
    # Rows are east (+X), columns are north (-Z).
    dr, dc = rows - r, cols - c
    left = (1 - dr) * elevation[r, c] + dr * elevation[r + 1, c]
    right = (1 - dr) * elevation[r, c + 1] + dr * elevation[r + 1, c + 1]
    result = (1 - dc) * left + dc * right
    assert result.shape == (129, 129) and np.isfinite(result).all()
    # On N56 E037 the requested centre is at raw row 2516.4 and column 1199.8848.
    centre = elevation[2516:2518, 1199:1201]
    assert np.isclose(result[64, 64], [0.6, 0.4] @ centre @ [0.1152, 0.8848])
    return result


if __name__ == "__main__":
    heights = sample(ROOT / "output/godot/terrain.tif")
    print("minimum, maximum, centre:", heights.min(), heights.max(), heights[64, 64])
    print("west, east:", heights[0, 64], heights[-1, 64])
    target = ROOT / "Godot/art/terrain.json"
    target.parent.mkdir(exist_ok=True, parents=True)
    target.write_text(
        json.dumps(heights.round(3).ravel().tolist(), separators=(",", ":")) + "\n",
        encoding="utf-8",
    )
