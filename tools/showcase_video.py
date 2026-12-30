#!/usr/bin/env python3
"""Gievran esittelyvideo valmentajalle: emulaattorilla nauhoitetut kohtaukset + suomenkieliset selitykset.

Vaaka 1920×1080: puhelin vasemmalla, selitys oikealla, alussa otsikko ja lopussa yhteenveto.
Kohtaukset nauhoitetaan demosovelluksesta (--dart-define=DEMO=true) adb screenrecordilla tiedostoiksi
s1.mp4 … s6.mp4. Tarvitsee ffmpegin (imageio-ffmpeg käy) ja Pillowin.

  python3 tools/showcase_video.py --scenes KANSIO --ffmpeg FFMPEG --out Gievra-esittely.mp4
"""
import argparse
import math
import os
import subprocess
import tempfile
import textwrap

from PIL import Image, ImageDraw, ImageFont

W, H = 1920, 1080
BG = (246, 244, 239)
TEXT = (23, 25, 29)
MUTED = (93, 99, 109)
SAMI = [(213, 43, 30), (0, 114, 41), (255, 206, 0), (0, 53, 173)]
FONT = "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf"
BOLD = "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (tiedosto, otsikko, selitys) — kirjoitettu valmentajalle: mitä ominaisuus tekee ja miksi.
TRAINER = [
    ("s1", "Etusivu",
     "Päivän treeni ehdotetaan ohjelmasta ja palautumisesta (eilen kuormittuneet lihasryhmät). "
     "Viikon treenit, viikkoputki ja kalenteri. Treenit tallentuvat tavallisiksi .md-tiedostoiksi "
     "asiakkaan omaan kansioon: ei tiliä, ei pilveä."),
    ("s2", "Ohjelma ja viikon kuorma",
     "Ohjelma rakennetaan tavoitteen, kokemuksen, treenipäivien ja keston mukaan. Tarkistus kertoo "
     "työntö/veto-tasapainon, liikemallit ja järjestyksen sekä sarjat viikossa lihasryhmittäin "
     "suhteessa suositukseen (lihaskasvu 10–20 sarjaa/vk; epäsuora kuorma puolikkaana)."),
    ("s3", "Sarjan kirjaus",
     "Lämmittelysarjat täytetään työpainon mukaan (esim. 20, 32,5 ja 45 kg ennen 62,5 kg:n työsarjoja). Painoehdotus "
     "tulee edellisestä kerrasta. Sarja tallentuu vastaamalla »jäikö varaa?« (reps in reserve). "
     "Palautusajastin: kevyet lämmittelyt lyhyesti, raskaat sarjat pidempään."),
    ("s4", "Treeni valmis ja palaute",
     "Kun treeni tuntui raskaalta, kysytään liikekohtainen tuntuma ja syyt (väsymys, huono uni, "
     "stressi, kipu). Seuraavan kerran painoehdotus ottaa ne huomioon eikä nosta kuormaa "
     "huonon päivän perusteella."),
    ("s5", "Juoksun kehitys",
     "Kestävyydelle oma näkymä, erillään salista: kilometrit ja keskivauhti viikoittain, kevyiden "
     "lenkkien vauhti ja syke neljän viikon jaksoissa, ennätykset sekä "
     "vertailu edelliseen samanpituiseen lenkkiin kellon sykkeineen."),
    ("s6", "Vammatila",
     "20 kehon aluetta: vältettävät ja muokattavat liikkeet, sopivat korvaavat liikkeet, "
     "kipuasteikko (kipua enintään 3–5/10, rauhoittuu seuraavaan aamuun) ja punaiset liput. "
     "Ei tee diagnoosia eikä korvaa fysioterapeuttia."),
]

# Käyttäjälle (Gievran kotisivu): mitä sovelluksella tehdään.
USER = [
    ("s1", "Treenipäiväkirja taskussa",
     "Etusivu kertoo päivän treenin ohjelmastasi, viikon treenit ja kalenterin. Ei tiliä eikä mainoksia: "
     "treenit tallentuvat tavallisiksi tiedostoiksi omaan kansioosi, ja sovellus toimii ilman verkkoa."),
    ("s2", "Valmis treeniohjelma",
     "Vastaa muutamaan kysymykseen (tavoite, kokemus, päivät, kesto), niin saat tutkimuksiin perustuvan "
     "ohjelman: voimanosto, lihaskasvu, kunto, kahvakuula tai kehonpaino. Viikon kuorma näyttää, saako "
     "jokainen lihasryhmä tarpeeksi."),
    ("s3", "Sarja yhdellä napautuksella",
     "Lämmittelysarjat ja paino ovat valmiina. Tee sarja ja vastaa »jäikö varaa?«, niin seuraavan kerran "
     "ehdotus osuu kohdalleen. Palautusajastin kertoo, milloin jatketaan."),
    ("u_watch", "Älykellon tiedot käsin",
     "Kalorit, syke, kesto ja askeleet Health Connectista tai käsin; myös kokonaiset harjoitukset "
     "ja salitreenit. Garmin Connectin suoritukset voi tuoda CSV-tiedostona."),
    ("u_run", "Juoksu ja muu liikunta",
     "GPS-lenkki tai aika ja matka käsin: vauhti, kilometrit ja nousut lasketaan heti, ja "
     "tallennus vertaa edelliseen samanpituiseen lenkkiin."),
    ("s5", "Näe kehityksesi",
     "Juoksulla on oma kehitysnäkymä: kilometrit ja vauhti viikoittain, kevyiden lenkkien vauhti ja "
     "syke sekä ennätykset. Salitreeneillä omat tilastonsa ja ennätykset."),
]
# Kotisivun video (0.8): kohtaukset v1 … v9 oikeasta sovelluksesta keksityillä tiedoilla, tiedostot v1_fi.mp4 / v1_en.mp4.
HOME = {
    "fi": [
        ("v1", "Oma etusivu",
         "Sali ja Liikunta yhdellä napautuksella. Viikko renkaina: lihaskunto, reipas liikunta ja askeleet. Valitse "
         "kortit ja niiden järjestys: seuraava treeni, viikkoputki, palautuminen, uni ja kehitys."),
        ("v2", "Sarja yhdellä napautuksella",
         "Ohjelman päivä ehdotetaan valmiiksi. Tavoite, ehdotus ja edellinen paras näkyvät päällekkäin. Vastaa "
         "»jäikö varaa?«, niin sarja tallentuu ja palautusajastin käynnistyy."),
        ("v3", "Ohjelma ja liikeohjeet",
         "Lihaskartta näyttää, mitä ohjelma kuormittaa ja saako jokainen lihasryhmä tarpeeksi sarjoja. Liikkeen "
         "ohjeessa on animaatio ja lyhyet vinkit."),
        ("v4", "Myös pelkät askeleet",
         "Salilla ei tarvitse käydä. Askeleet tulevat Health Connectista, esim. puhelimesta, kellosta tai "
         "sormuksesta: päivittäin, jaksoittain ja omaan tavoitteeseen verrattuna."),
        ("v5", "Palautuminen ja uni",
         "Valinnainen: yösyke, HRV, uni ja muut yöarvot omaan tavalliseen tasoosi verrattuna. Napauta ruutua, niin "
         "näet käyrän. Vain vihjeitä, ei diagnoosia."),
        ("v6", "Näe kehityksesi",
         "Viimeiset 30 päivää, 3 tai 6 kuukautta tai oma aikaväli, verrattuna edelliseen jaksoon. Ennätyksissä "
         "paras nosto ja arvioitu maksimi liikkeittäin."),
        ("v7", "GPS-reitti ja offline-kartat",
         "Reitti kartalla ilman verkkoa, nousut ja korkeusprofiili sekä vauhti kilometreittäin. Sijaintisi ei "
         "lähde puhelimesta. Kartat kahdeksaan maahan."),
        ("v8", "Liikuntapaikat lähellä",
         "Kuntosalit, kentät, uimapaikat, laavut, ladut ja reitit kartalla. Valitse, mitä näytetään, ja napauta "
         "paikkaa, niin saat tiedot. Suomessa lähimmät näkyvät myös listana."),
        ("v9", "Tiedot ovat sinun",
         "Tuo treenit Health Connectista, FitNotesista tai Garmin Connectista. Varmuuskopio ja taulukkovienti "
         "yhdellä napautuksella, ja treenit ovat tavallisia tiedostoja omassa kansiossasi."),
    ],
    "en": [
        ("v1", "Your own home screen",
         "Gym and Activity in one tap. Your week as rings: strength, brisk activity and steps. Choose the cards and "
         "their order: next workout, week streak, recovery, sleep and progress."),
        ("v2", "A set in one tap",
         "The program day is suggested for you. The target, today's suggestion and your previous best are shown "
         "together. Answer »Reps in reserve?« to save the set and start the rest timer."),
        ("v3", "Program and exercise guides",
         "The muscle map shows what your program trains and whether each muscle group gets enough sets. Every guide "
         "has an animation and short tips."),
        ("v4", "Or just your steps",
         "You don't have to go to the gym. Steps come from Health Connect, for example from your phone, watch or "
         "ring: per day, per period and against your own goal."),
        ("v5", "Recovery and sleep",
         "Optional: night heart rate, HRV, sleep and other night metrics compared with your usual level. Tap a tile "
         "to see the curve. Hints only, not a diagnosis."),
        ("v6", "See your progress",
         "The last 30 days, 3 or 6 months or your own period, compared with the one before. Records show your best "
         "lift and estimated max for each exercise."),
        ("v7", "GPS route and offline maps",
         "Your route on a map without a connection, climbs and an elevation profile, and pace per kilometre. Your "
         "location never leaves the phone. Maps for eight countries."),
        ("v8", "Places to exercise",
         "Gyms, sports fields, swimming spots, shelters, ski tracks and trails on a map. Choose what to show and tap "
         "a place for details. In Finland you also get a list of the nearest ones."),
        ("v9", "Your data is yours",
         "Import workouts from Health Connect, FitNotes or Garmin Connect. Backup and spreadsheet export are one "
         "tap away, and workouts are plain files in your own folder."),
    ],
}
SCENES = TRAINER
LANG = "fi"
FOOTER = {"fi": "Gievra – Treenipäiväkirja · keksityt esimerkkitiedot", "en": "Gievra – Training log · made-up example data"}


def font(size, bold=False):
    return ImageFont.truetype(BOLD if bold else FONT, size)


def band(d, y, h=10, x0=0, x1=W):
    w = (x1 - x0) / 4
    for i, c in enumerate(SAMI):
        d.rectangle([x0 + i * w, y, x0 + (i + 1) * w, y + h], fill=c)


def wrap(d, text, f, width):
    lines, line = [], ""
    for word in text.split():
        t = (line + " " + word).strip()
        if d.textlength(t, font=f) <= width:
            line = t
        else:
            lines.append(line)
            line = word
    return lines + [line]


def landscape(im, top):
    """Sovelluksen tunturimaisema kuvan alareunaan: kolme aaltoilevaa harjannetta ja lumi (y alkaen top)."""
    d = ImageDraw.Draw(im)
    for i, c in enumerate([(214, 226, 238), (186, 206, 226), (150, 180, 208), (236, 242, 245)]):
        y0 = top + i * (H - top) / 5
        pts = [(x, y0 + 26 * math.sin(x / (260 + 40 * i) + 1.7 * i) + 14 * math.sin(x / 97 + i)) for x in range(0, W + 8, 8)]
        d.polygon([(0, H), *pts, (W, H)], fill=c)


def screen_mask(path, w, h, r=36):
    """Puhelimen näytön pyöristetyt kulmat."""
    m = Image.new("L", (w * 2, h * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w * 2 - 1, h * 2 - 1], r * 2, fill=255)
    m.resize((w, h)).save(path)


def scene_bg(path, n, title, body, home=False):
    im = Image.new("RGB", (W, H), BG)
    if home:
        landscape(im, 760)
    d = ImageDraw.Draw(im)
    if home:
        d.rounded_rectangle([108, 28, 582, 1052], 48, fill=TEXT)  # puhelimen kehys 450×1000 näytön ympärille
    band(d, 0)
    x = 820
    d.text((x, 150), f"{n}/{len(SCENES)}", font=font(30, True), fill=MUTED)
    d.text((x, 195), title, font=font(64, True), fill=TEXT)
    y = 310
    for line in wrap(d, body, font(38), 1000):
        d.text((x, y), line, font=font(38), fill=TEXT)
        y += 58
    d.text((x, H - 90), FOOTER[LANG], font=font(26), fill=TEXT if home else MUTED)
    band(d, H - 10)
    im.save(path)


def card(path, lines, home=False):
    """lines: (teksti, koko, lihavointi, väri)"""
    im = Image.new("RGB", (W, H), BG)
    if home:
        landscape(im, 850)
    d = ImageDraw.Draw(im)
    band(d, 0, 14)
    band(d, H - 14, 14)
    logo = Image.open(os.path.join(ROOT, "assets/logo_icon.png")).convert("RGBA").resize((170, 170))
    total = 170 + 40 + sum(s * 1.5 for _, s, _, _ in lines)
    y = (H - total) / 2 - (90 if home else 0)  # maiseman yläpuolelle
    im.paste(logo, ((W - 170) // 2, int(y)), logo)
    y += 210
    for text, size, bold, color in lines:
        f = font(size, bold)
        for line in wrap(d, text, f, 1500):
            d.text(((W - d.textlength(line, font=f)) / 2, y), line, font=f, fill=color)
            y += size * 1.5
    im.save(path)


def run(ff, *args):
    subprocess.run([ff, "-loglevel", "error", "-y", *args], check=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--scenes", required=True)
    ap.add_argument("--ffmpeg", default="ffmpeg")
    ap.add_argument("--out", default="Gievra-esittely.mp4")
    ap.add_argument("--audience", choices=["valmentaja", "kayttaja", "kotisivu"], default="valmentaja")
    ap.add_argument("--lang", choices=["fi", "en"], default="fi", help="kotisivun video: kieli")
    ap.add_argument("--music", help="taustamusiikki (wav), esim. tools/video_music.py")
    ap.add_argument("--speed", type=float, default=1.0, help="nauhoitusten nopeutus (esim. 1.3)")
    a = ap.parse_args()
    global SCENES, LANG
    LANG = a.lang
    home = a.audience == "kotisivu"
    SCENES = HOME[a.lang] if home else USER if a.audience == "kayttaja" else TRAINER
    user = a.audience in ("kayttaja", "kotisivu")
    en = home and a.lang == "en"
    tmp = tempfile.mkdtemp()
    enc = ["-c:v", "libx264", "-pix_fmt", "yuv420p", "-r", "30", "-preset", "medium", "-crf", "20", "-an",
           "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv"]
    # Värit merkitään BT.709:ksi: ilman merkintää selaimet tulkitsevat HD-videon punaiset väärin.
    bt709 = "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p"
    parts = []

    card(f"{tmp}/title.png", [
        ("Gievra – Training log", 72, True, TEXT),
        ("Your training, your files.", 44, False, TEXT),
        ("Free and open source · no account · no ads · works offline", 32, False, MUTED),
    ] if en else [
        ("Gievra – Treenipäiväkirja", 72, True, TEXT),
        ("Sinun treenisi, sinun tiedostosi." if user else "Esittely valmentajalle", 44, False, TEXT),
        ("Maksuton ja avoin · ei tiliä · ei mainoksia · toimii ilman verkkoa", 32, False, MUTED),
    ], home)
    run(a.ffmpeg, "-loop", "1", "-t", "4", "-i", f"{tmp}/title.png", "-vf", bt709, *enc, f"{tmp}/p00.mp4")
    parts.append(f"{tmp}/p00.mp4")

    for n, (name, title, body) in enumerate(SCENES, 1):
        bg = f"{tmp}/{name}.png"
        scene_bg(bg, n, title, body, home)
        src = os.path.join(a.scenes, f"{name}_{a.lang}.mp4" if home else f"{name}.mp4")
        out = f"{tmp}/p{n:02d}.mp4"
        # Selitys luettavaksi ennen liikettä: 2 s pysäytyskuva alussa, 1,5 s lopussa (kotisivu 3,5 s: screenrecord
        # jättää paikallaan olevan lopun pois).
        pad = ("tpad=start_mode=clone:start_duration=2:stop_mode=clone:stop_duration="
               f"{3.5 if home else 1.5},setsar=1")
        if home:
            screen_mask(f"{tmp}/mask.png", 450, 1000)
            run(a.ffmpeg, "-loop", "1", "-i", bg, "-i", src, "-loop", "1", "-i", f"{tmp}/mask.png", "-filter_complex",
                f"[1:v]setpts=PTS/{a.speed},scale=450:1000,{pad},fps=30,format=yuva420p[v];[2:v]format=gray,fps=30[m];"
                f"[v][m]alphamerge=shortest=1[ph];[0:v][ph]overlay=120:40:shortest=1:format=rgb,{bt709}", *enc, out)
        else:
            run(a.ffmpeg, "-loop", "1", "-i", bg, "-i", src, "-filter_complex",
                f"[1:v]setpts=PTS/{a.speed},scale=-2:1000,{pad}[ph];[0:v][ph]overlay=120:40:shortest=1:format=rgb,{bt709}",
                *enc, out)
        parts.append(out)

    card(f"{tmp}/end.png", [
        ("Try it in your browser or download for Android", 52, True, TEXT),
        ("The web demo lets you try everything and build your own training program. The app is free and open "
         "source (GPL-3.0), with no account, ads or tracking. GPS with offline maps of the Nordic countries, the UK, "
         "Spain and Ireland. Also in Finnish and North Sámi.", 34, False, TEXT),
        ("In development: feedback and ideas are very welcome.", 30, False, MUTED),
        ("gievra.somby.fi/en · treeni@somby.fi", 36, True, (181, 36, 26)),
    ] if en else [
        ("Kokeile selaimessa tai lataa Androidille", 52, True, TEXT),
        ("Verkkodemossa voit kokeilla kaikkea ja tehdä oman treeniohjelman. Sovellus on maksuton ja avoin "
         "(GPL-3.0), eikä siinä ole tiliä, mainoksia tai seurantaa. GPS ja offline-kartat Pohjoismaihin, "
         "Iso-Britanniaan, Espanjaan ja Irlantiin.", 34, False, TEXT),
        ("Kehitysvaiheessa: palaute ja ideat ovat erittäin tervetulleita.", 30, False, MUTED),
        ("gievra.somby.fi · treeni@somby.fi", 36, True, (181, 36, 26)),
    ] if user else [
        ("Ohjelmapohjat valmentajalta asiakkaalle", 52, True, TEXT),
        ("Tee ohjelma selaimessa ja lähetä se .gmd-tiedostona: Androidilla se aukeaa suoraan Gievralla, "
         "eikä asiakkaan treenihistoria katoa.", 34, False, TEXT),
        ("Liikeohjeet, animaatiot ja ohjelmat perustuvat tutkimuksiin ja avoimiin oppikirjoihin. "
         "Ammattilaisen tarkistus ja palaute ovat erittäin tervetulleita.", 30, False, MUTED),
        ("gievra.somby.fi · treeni@somby.fi", 36, True, (181, 36, 26)),
    ], home)
    run(a.ffmpeg, "-loop", "1", "-t", "7", "-i", f"{tmp}/end.png", "-vf", bt709, *enc, f"{tmp}/p99.mp4")
    parts.append(f"{tmp}/p99.mp4")

    with open(f"{tmp}/list.txt", "w") as f:
        f.writelines(f"file '{p}'\n" for p in parts)
    if a.music:
        run(a.ffmpeg, "-f", "concat", "-safe", "0", "-i", f"{tmp}/list.txt", "-i", a.music, "-map", "0:v", "-map",
            "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "128k", "-shortest", "-movflags", "+faststart", a.out)
    else:
        run(a.ffmpeg, "-f", "concat", "-safe", "0", "-i", f"{tmp}/list.txt", "-c", "copy", "-movflags",
            "+faststart", a.out)
    print(a.out)


if __name__ == "__main__":
    main()
