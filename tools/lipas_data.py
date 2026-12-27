#!/usr/bin/env python3
"""Suomen liikuntapaikat ja -reitit sovelluksen mukaan: Lipas (Jyväskylän yliopisto, CC BY 4.0, lipas.fi).

  tools/lipas_data.py --fetch SIVUT       hakee rekisterin sivuina kansioon SIVUT (noin 600 sivua, muutama minuutti)
  tools/lipas_data.py --check-hosts SIVUT kokeilee kotisivujen palvelimet nimipalvelusta (SIVUT/../palvelimet.json)
  tools/lipas_data.py SIVUT               kirjoittaa assets/lipas/lipas.bin

Kuolleen kotisivun verkkotunnuksen voi rekisteröidä kuka tahansa, joten sen linkki jätetään pois. Hetkellinen häiriö ei
riitä: palvelimen pitää puuttua kahdesta viimeisestä kokeesta, jotka on tehty eri päivinä. Paikka itse jää mukaan.

Mukaan tulevat vain nimi, laji, sijainti, reitin viiva ja pituus sekä kotisivu; ei yhteystietoja eikä kommentteja.
Pois jäävät lakkautetut ja suunnitellut paikat, koulujen liikuntasalit, ampuma-, moottori- ja koiraurheilu ym.

Tiedosto: "GLP1", hakemiston pituus (uint32 le), hakemisto (JSON: date, cells {"rivi,sarake": [alku, pituus]}) ja
ruudut raakana deflatena. Ruutu on 0,25° x 0,5°. Rivit (sarkain erottaa):
  P laji urheilulaji lat lon nimi kotisivu           (asteet x 1e5 kokonaislukuina)
  L tunniste laji pituus_m nimi kotisivu viivat      (viivat: Google-polyline 1/20000 asteen tarkkuudella, välilyönti erottaa)
  R ruutu tunniste                                   (reitti kulkee tästä, tiedot sen alkupisteen ruudussa)
"""
import argparse
import datetime
import json
import math
import os
import re
import socket
import struct
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import zlib
from concurrent.futures import ThreadPoolExecutor

API = 'https://api.lipas.fi/v2/sports-sites?page-size=100&page='
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'lipas', 'lipas.bin')
CELL_LAT, CELL_LON = 0.25, 0.5

# Lipaksen tyyppikoodi -> (laji, urheilulaji), lib/maps/places.dart.
POINTS = {
    1130: ('fitness_station', ''), 1110: ('activity_park', ''), 1120: ('activity_park', ''),
    2110: ('fitness_centre', ''), 2120: ('fitness_centre', ''), 2130: ('fitness_centre', ''),
    1140: ('pitch', 'parkour'), 2380: ('pitch', 'parkour'),
    2370: ('pitch', 'climbing'), 4710: ('pitch', 'climbing'), 4720: ('pitch', 'climbing'),
    1210: ('pitch', 'athletics'), 1220: ('pitch', 'athletics'), 2310: ('pitch', 'athletics'),
    2140: ('sports_hall', ''), 2210: ('sports_hall', ''), 2220: ('sports_hall', ''), 2240: ('sports_hall', ''),
    2260: ('sports_hall', ''), 2270: ('sports_hall', ''), 2290: ('sports_hall', ''), 2320: ('sports_hall', ''),
    2350: ('sports_hall', ''),
    1340: ('pitch', ''), 1310: ('pitch', 'basketball'), 1320: ('pitch', 'volleyball'),
    1330: ('pitch', 'beachvolleyball'), 1360: ('pitch', 'pesäpallo'), 1350: ('stadium', ''), 2230: ('pitch', 'soccer'),
    1370: ('pitch', 'tennis'), 2280: ('pitch', 'tennis'), 1390: ('pitch', 'padel'), 2295: ('pitch', 'padel'),
    1395: ('pitch', 'table_tennis'), 2330: ('pitch', 'table_tennis'),
    1150: ('pitch', 'skateboard'), 2250: ('pitch', 'skateboard'), 1160: ('pitch', 'cycling'),
    1180: ('disc_golf_course', ''), 1610: ('golf_course', ''), 1620: ('golf_course', ''), 1630: ('golf_course', ''),
    1650: ('golf_course', ''), 1640: ('miniature_golf', ''), 2610: ('bowling_alley', ''),
    3220: ('beach', ''), 3230: ('bathing_place', ''), 3240: ('winter_swim', ''),
    3110: ('sports_centre', 'swimming'), 3120: ('sports_centre', 'swimming'), 3130: ('sports_centre', 'swimming'),
    3210: ('sports_centre', 'swimming'), 3250: ('sports_centre', 'swimming'),
    301: ('shelter', ''), 302: ('hut', ''), 304: ('lodge', ''), 206: ('firepit', ''), 202: ('camp_site', ''),
    204: ('bird_hide', ''), 103: ('nature_area', ''), 106: ('nature_area', ''), 109: ('nature_area', ''),
    110: ('nature_area', ''), 111: ('nature_area', ''),
    1510: ('ice_rink', ''), 1520: ('ice_rink', ''), 1530: ('ice_rink', ''), 1540: ('ice_rink', ''),
    1550: ('ice_rink', ''), 2510: ('ice_rink', ''), 2520: ('ice_rink', ''),
    1190: ('sledding', ''), 4110: ('ski', ''), 4220: ('ski', ''), 4630: ('ski', ''), 4640: ('ski', ''),
}
ROUTES = {
    4402: 'ski_track', 4401: 'fitness_trail', 4405: 'hiking_trail', 4404: 'nature_trail', 4403: 'outdoor_route',
    4406: 'outdoor_route', 4412: 'cycling_route', 4411: 'mtb_route', 4451: 'canoe_route', 4452: 'canoe_route',
}
STATUS = {'active', 'out-of-service-temporarily'}


def fetch(folder):
    os.makedirs(folder, exist_ok=True)

    def page(n):
        path = os.path.join(folder, f'{n}.json')
        for attempt in range(4):
            try:
                req = urllib.request.Request(API + str(n), headers={'User-Agent': 'open-data-fetch'})
                with urllib.request.urlopen(req, timeout=60) as r:
                    data = r.read()
                total = json.loads(data)['pagination']['total-pages']
                with open(path, 'wb') as f:
                    f.write(data)
                time.sleep(0.2)
                return total
            except Exception as e:  # noqa: BLE001 (verkkovirhe: uusi yritys)
                err = e
                time.sleep(2 * (attempt + 1))
        sys.exit(f'sivu {n}: {err}')

    total = page(1)
    with ThreadPoolExecutor(3) as ex:
        list(ex.map(page, range(2, total + 1)))
    print(f'{total} sivua')


def simplify(pts, eps):
    """Douglas–Peucker metreinä."""
    if len(pts) < 3:
        return pts
    k = math.cos(math.radians(pts[0][1])) * 111320
    xy = [(lon * k, lat * 110574) for lon, lat in pts]
    keep, stack = {0, len(pts) - 1}, [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        (ax, ay), (bx, by) = xy[a], xy[b]
        dx, dy = bx - ax, by - ay
        l2, worst, at = dx * dx + dy * dy, 0, 0
        for i in range(a + 1, b):
            px, py = xy[i][0] - ax, xy[i][1] - ay
            t = max(0, min(1, (px * dx + py * dy) / l2)) if l2 else 0
            d = math.hypot(px - t * dx, py - t * dy)
            if d > worst:
                worst, at = d, i
        if worst > eps:
            keep.add(at)
            stack += [(a, at), (at, b)]
    return [pts[i] for i in sorted(keep)]


def polyline(pts):
    out, py, px = [], 0, 0
    for lon, lat in pts:
        y, x = round(lat * 2e4), round(lon * 2e4)
        for v in (y - py, x - px):
            v = ~(v << 1) if v < 0 else v << 1
            while v >= 0x20:
                out.append(chr((0x20 | (v & 0x1f)) + 63))
                v >>= 5
            out.append(chr(v + 63))
        py, px = y, x
    return ''.join(out)


def meters(pts):
    s = 0
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        s += math.hypot((x2 - x1) * math.cos(math.radians(y1)) * 111320, (y2 - y1) * 110574)
    return s


def cell(lat, lon):
    return f'{math.floor(lat / CELL_LAT)},{math.floor(lon / CELL_LON)}'


def clean(s):
    return ' '.join((s or '').split())


def url(s):
    """Vain oikea verkko-osoite: osa kentistä on sähköpostiosoitteita tai puhelinnumeroita, ja ne jäävät pois."""
    s = clean(s)
    if s and '://' not in s:
        s = 'https://' + s
    s = re.sub(r'^https?://(https?):?/+', r'\1://', s)
    ok = re.match(r'https?://([\w-]+\.)+[^\W\d_]{2,}(:\d+)?([/?#]|$)', s)
    return s if ok and ' ' not in s and len(s) < 300 else ''


def host(www):
    """Palvelimen nimi nimipalvelun muodossa (ä ja ö punycodena), tyhjä jos osoite on viallinen."""
    try:
        return (urllib.parse.urlsplit(www).hostname or '').encode('idna').decode()
    except (UnicodeError, ValueError):
        return ''


def read_sites(folder):
    sites = {}
    for name in os.listdir(folder):
        if name.endswith('.json'):
            with open(os.path.join(folder, name), encoding='utf-8') as f:
                for x in json.load(f)['items']:
                    sites[x['lipas-id']] = x
    return sites


def used(x):
    code = x['type']['type-code']
    return x['status'] in STATUS and (code in POINTS or code in ROUTES)


def hosts_file(folder):
    return os.path.join(os.path.dirname(os.path.abspath(folder)), 'palvelimet.json')


def resolves(name):
    """Löytyykö osoite: koneen oma nimipalvelu, sitten kaksi julkista (oma verkko voi suodattaa nimiä)."""
    try:
        socket.getaddrinfo(name, 443, proto=socket.IPPROTO_TCP)
        return True
    except OSError:
        pass
    for server in ('1.1.1.1', '9.9.9.9'):
        for kind in ('A', 'AAAA'):
            out = subprocess.run(['dig', '+short', '+time=3', '+tries=2', f'@{server}', name, kind], capture_output=True,
                                 text=True, check=False).stdout
            if any(re.match(r'[0-9a-fA-F.:]+$', li) and ('.' in li or ':' in li) for li in out.split()):
                return True
    return False


def check_hosts(folder):
    names = sorted({host(url(x.get('www'))) for x in read_sites(folder).values() if used(x)} - {''})
    with ThreadPoolExecutor(24) as ex:
        bad = [n for n, ok in zip(names, ex.map(resolves, names)) if not ok]
    if len(bad) > len(names) / 10:
        sys.exit(f'{len(bad)}/{len(names)} ei löydy: verkko tai nimipalvelu ei toimi, ei tallennettu')
    path = hosts_file(folder)
    checks = {}
    if os.path.exists(path):
        with open(path, encoding='utf-8') as f:
            checks = json.load(f)
    checks[datetime.date.today().isoformat()] = bad
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(checks, f, ensure_ascii=False, indent=1)
    print(f'{len(names)} palvelinta, {len(bad)} ei löydy; kokeita {len(checks)}, pois jää {len(dead_hosts(folder))}')


def dead_hosts(folder):
    """Palvelimet, jotka puuttuivat kahdesta viimeisestä kokeesta (yksi koe päivää kohden)."""
    path = hosts_file(folder)
    if not os.path.exists(path):
        return set()
    with open(path, encoding='utf-8') as f:
        checks = json.load(f)
    last = sorted(checks)[-2:]
    return set(checks[last[0]]) & set(checks[last[1]]) if len(last) == 2 else set()


def center(ring):
    """Alueen keskikohta kärkien rajoista."""
    xs, ys = [p[0] for p in ring], [p[1] for p in ring]
    return (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2


def build(folder, out, eps):
    cells, n, skipped = {}, {'P': 0, 'L': 0}, 0
    date = datetime.date.fromtimestamp(os.path.getmtime(os.path.join(folder, '1.json'))).isoformat()
    sites, dead, dropped = read_sites(folder), dead_hosts(folder), 0
    for i in sorted(sites):
        x = sites[i]
        code = x['type']['type-code']
        if not used(x):
            skipped += 1
            continue
        name, www = clean(x['name']), url(x.get('www'))
        if www and host(www) in dead:
            www, dropped = '', dropped + 1
        geoms = [f['geometry'] for f in x['location']['geometries']['features']]
        if code in ROUTES:
            lines = [[p[:2] for p in g['coordinates']] for g in geoms if g['type'] == 'LineString']
            lines = [li for li in lines if len(li) > 1]
            if not lines:
                skipped += 1
                continue
            km = (x.get('properties') or {}).get('route-length-km')
            length = round(km * 1000) if isinstance(km, (int, float)) and 0 < km < 2000 else round(sum(map(meters, lines)))
            thin = [simplify(li, eps) for li in lines]
            row = '\t'.join(['L', str(i), ROUTES[code], str(length), name, www, ' '.join(map(polyline, thin))])
            home = cell(lines[0][0][1], lines[0][0][0])
            cells.setdefault(home, []).append(row)
            for c in {cell(lat, lon) for li in lines for lon, lat in li} - {home}:
                cells.setdefault(c, []).append(f'R\t{home}\t{i}')
            n['L'] += 1
        else:
            g = geoms[0]
            c = g['coordinates']
            if g['type'] == 'Polygon':
                c = center([p for gg in geoms for p in gg['coordinates'][0]])
            elif g['type'] != 'Point':
                skipped += 1
                continue
            kind, sport = POINTS[code]
            row = '\t'.join(['P', kind, sport, str(round(c[1] * 1e5)), str(round(c[0] * 1e5)), name, www])
            cells.setdefault(cell(c[1], c[0]), []).append(row)
            n['P'] += 1
    index, blob = {}, bytearray()
    for c in sorted(cells):
        z = zlib.compressobj(9, zlib.DEFLATED, -15)
        data = z.compress('\n'.join(cells[c]).encode()) + z.flush()
        index[c] = [len(blob), len(data)]
        blob += data
    head = json.dumps({'date': date, 'cells': index}, separators=(',', ':')).encode()
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, 'wb') as f:
        f.write(b'GLP1' + struct.pack('<I', len(head)) + head + blob)
    print(f"{n['P']} paikkaa, {n['L']} reittiä, {skipped} pois, {dropped} kuollutta linkkiä pois, {len(index)} ruutua, {os.path.getsize(out) / 1e6:.2f} Mt")


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('folder')
    ap.add_argument('--fetch', action='store_true')
    ap.add_argument('--check-hosts', action='store_true')
    ap.add_argument('--out', default=OUT)
    ap.add_argument('--eps', type=float, default=12, help='reittiviivan yksinkertaistus metreinä')
    a = ap.parse_args()
    if a.fetch:
        fetch(a.folder)
    elif a.check_hosts:
        check_hosts(a.folder)
    else:
        build(a.folder, a.out, a.eps)
