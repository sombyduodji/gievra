<p align="center">
  <img src="assets/logo_icon.png" width="120" alt="Gievra">
</p>

<h1 align="center">Gievra – Treenipäiväkirja</h1>

<p align="center">
  <b>Sinun treenisi, sinun tiedostosi.</b><br>
  Maksuton ja avoin treenipäiväkirja salille ja kuntoiluun · ei tiliä · ei mainoksia · toimii ilman verkkoa
</p>

<p align="center">
  <i>Gievra</i> on pohjoissaamea ja tarkoittaa <i>vahvaa</i>. Bures! 👋
</p>

<p align="center">
  <a href="https://gievra.somby.fi/"><b>Kotisivu</b></a> ·
  <a href="https://gievra.somby.fi/app/"><b>Kokeile selaimessa</b></a> ·
  <a href="https://github.com/sombyduodji/gievra/releases/latest/download/Gievra-android-arm64.apk"><b>Lataa Androidille</b></a> ·
  <a href="#palaute">Palaute</a>
</p>

<p align="center"><a href="https://gievra.somby.fi/">▶ Katso esittelyvideo (3 min)</a></p>

<p align="center">
  <img src="docs/screenshots/koti.png" width="200" alt="Etusivu">
  <img src="docs/screenshots/sarja.png" width="200" alt="Sarjan kirjaus">
  <img src="docs/screenshots/supersarja.png" width="200" alt="Supersarja yhdellä sivulla">
  <img src="docs/screenshots/levylaskuri.png" width="200" alt="Levylaskuri">
  <img src="docs/screenshots/ohjelma.png" width="200" alt="Treeniohjelma ja viikon kuorma">
  <img src="docs/screenshots/tilastot.png" width="200" alt="Tilastot: kehitys">
  <img src="docs/screenshots/kalorit.png" width="200" alt="Liikunnan yhteenveto ja kalorirengas">
</p>

---

## Mikä Gievra on?

Gievra on treenipäiväkirja, joka pitää treenisi sinun omissa tiedostoissasi. Jokainen treeni on tavallinen
Markdown-tiedosto valitsemassasi kansiossa, joten ne aukeavat millä tahansa tekstieditorilla ja kulkevat
laitteelta toiselle Nextcloudin, Syncthingin tai muun synkronoinnin mukana. Sovelluksessa ei ole tiliä,
mainoksia eikä analytiikkaa, eikä se lähetä tietojasi minnekään.

Gievrassa on saamelaishenkinen väriteema: värit tulevat saamen lipusta, koristenauha gáktin reunuksista ja
tervehdys on aina saameksi (*Buorre iđit!*, *Buorre eahket!*).

## Kokeile selaimessa

**[gievra.somby.fi/app](https://gievra.somby.fi/app/)** on sovelluksen demo:

- valmiina neljän viikon esimerkkitreenit: näet etusivun, kalenterin, tilastot ja treenin kirjauksen
- mitään ei tallenneta: kokeile vapaasti, sivun päivitys palauttaa demon alkuun
- **tee oma treeniohjelma**: *Tee oma treeniohjelma* -painike etusivulla (tai Ohjelma-välilehti →
  Tee ohjelma), lopuksi *Tallenna pohja*. Saat
  ohjelmapohjan (`.gmd`), jonka voit tuoda puhelimen sovellukseen tai lähettää kaverille
- verkkoversio ei ota yhteyttä Googleen tai muihin palveluihin: fontit ja emojit tulevat samalta palvelimelta

## Mitä se osaa

**Treenin kirjaus yhdellä kädellä**
- isot +/– -säätimet, edellinen kerta ja paras tulos näkyvissä, ennätykset 🏆
- sarja tallentuu yhdellä napautuksella samalla kun vastaat *jäikö varaa?* (Ei yhtään / Muutama / Reilusti)
- lämmittelysarjat omalla painikkeella: ne eivät vaikuta tavoitteeseen, ehdotuksiin eikä ennätyksiin
- painoehdotus seuraavaan kertaan edellisen treenin perusteella; asetuksista vaihtoehtoisesti paras sarja
  6 viikon ajalta tai ei ehdotusta lainkaan
- *Miltä tuntui?* viidellä hymiöllä 😫 😕 😐 🙂 🤩; raskaan treenin jälkeen voi kertoa, mikä liike oli liian
  raskas tai oliko vain rankka päivä, ja seuraava ehdotus ottaa sen huomioon
- palautusajastin (valinnainen): raskaissa ja lähellä maksimia pidempi tauko, lämmittelyissä ja kevennysviikolla
  lyhyempi, omat ajat kuormaluokittain ±15 s; ilmoitus valitulla äänellä ja värinällä myös näytön ollessa pois päältä
  tai toisessa sovelluksessa
- **sykevyö Bluetoothilla** (Polar H10, Verity Sense, Garmin HRM …): syke treenin ja palautuksen aikana, palautus
  voi odottaa sykkeen laskua, ja treeniin tallentuvat sykekäyrä, sykealueet ja tutkituilla menetelmillä lasketut
  kalorit; treeni-ilmoitus pitää Gievran käynnissä näytön ollessa pois päältä
- tekstin koko: Pieni, Normaali tai Suuri (myös puhelimen oma suuri fontti toimii)
- treenin ajastin, *Treeni valmis!* ja vertailu edelliseen kertaan, useampi treeni samana päivänä
  (*Lisää uusi treeni*), jakaminen
- kahden käsipainon liikkeet yhteispainona (alla kummankin käden paino), sarjat luetteloissa muodossa 12 × 10
  "kg kummassakin kädessä"; Farmer walk myös hex barilla omana liikkeenään
- valmis treeni lukittuu 🔒: avautuu yhteenvetona (liikkeet sarjoineen), Muokkaa avaa liikelistan ja kysyy ensin; ei palautusajastinta eikä painoehdotuksia;
  tallennettu liikunta avautuu yhteenvetona (aika, matka, vauhti, reitti, syke, rasitus sykkeestä ja fiilis)
- *Treeni valmis!* tallentaa heti ja avaa tiiviin yhteenvedon (luvut ruutuina, reitti, liikkeet, sykekäyrä);
  alareunassa fiilis tai *Ohita*, joka vie etusivulle; GPS-liikunnassa *Lopeta ja tallenna* vie suoraan yhteenvetoon,
  jossa *Korjaa reittiä*; kellon tiedot odotetaan samalla sivulla

**Valmiit treeniohjelmat**
- lyhyt aloituskysely: tavoite (voimanosto, lihaskasvu, rasvanpoltto, yleiskunto, fiiliksellä), kokemus,
  välineet, päivät, kesto ja toistoalue – tai lähtökohdaksi oma treenihistoria FitNotesista; ennätykset valinnaisia
  (historiasta löytyvät valmiina, muut *Lisää ennätys* -painikkeella)
- voimanoston 10 viikon sykli, kevennysviikot, painot arvioidusta maksimista
- kahvakuulaohjelmat painotuksen mukaan: voima, lihaskasvu, kunto tai perusta yhdellä kuulalla
- kehonpainolla treenaaminen ilman salia
- ohjelman tarkistus: työntö- ja vetoliikkeiden tasapaino, liikemallit, viikon kuorma lihasryhmittäin (olkapää ja
  selkä osineen, käsivarret ja jalat ryhminä, pohkeet, kyynärvarret, lähentäjät ja keskivartalo)
- valitse liikkeet itse, vaihda, lisää ja poista; jokainen muutos arvioidaan
- ohjelman muokkaus: järjestys vetämällä, päivien lisäys ja poisto, *tämä tai tuo* -vaihtoehdot liikkeelle (treenissä
  valitset, minkä teet tänään; jokaisella oma historia ja painoehdotus)
- jaa ohjelma tai treeni kuvana (WhatsApp ym.) tai pohjana (`.gmd`)

**Ohjelmapohjat ja ohjelmien vaihto**
- tallenna ohjelma `.gmd`-tiedostoksi ja lähetä toiselle, tuo valmentajan tai kaverin pohja
- Androidilla `.gmd` aukeaa suoraan Gievralla (*Avaa sovelluksella* tai *Jaa → Gievra*), samoin FitNotes- ja Gievran
  varmuuskopio, Garminin CSV ja `.md`-treenit: sovellus tunnistaa tiedoston kuten *Tuo tiedosto* -painikkeessa
- tallennetut ohjelmat: vaihda ohjelmaa milloin vain, treenihistoria säilyy

**Liikkeet ja ohjeet**
- 151 liikettä: voimanosto, vapaat painot, laitteet, kahvakuula (myös kahdella kuulalla) ja kehonpaino
- *Näin teet*: liikeanimaatio ja tekniikkavinkit jokaiselle liikkeelle, myös liikevalitsimessa (▶) ennen valintaa
- omat liikkeet: lihasvalinta (näkyy viikon kuormassa), ehdotus Gievraan ja poisto
- oikea mittaustapa: lankku sekunteina, askelkyykkykävely askelina, kannot edestakaisina
- sarjan kirjaus tiiviisti: paino ja toistot vierekkäin, ohje ja mittaustapa ?-painikkeesta; palautusajastin
  näyttää seuraavan sarjan; liikkeen pitkä painallus: lisää supersarjaan, pura supersarja tai poista tästä treenistä

**Seuranta ja ehdotukset, jotka voi ohittaa**
- yhteenveto 1, 3 tai 6 kuukaudelta tai omalta aikaväliltä (esim. ensimmäisestä treenistä tähän päivään): kaikki
  treenit yhdessä tai sali ja kestävyys erikseen (kerrat, aika, sarjat, volyymi, kilometrit, syke, lajeittain),
  treenit viikoittain, kuukausittain tai pitkällä aikavälillä vuosittain;
  mukana myös FitNotesista ja Garminista tuodut treenit; voimakehitys, fiilis viikonpäivittäin ja treeneittäin
- viikon kuorma lihasryhmittäin: suunniteltu ja toteutunut allekkain (keskiarvo viikossa valitulta jaksolta; olkapään, selän ym. osat
  alariveinä samoin: tehty / suunniteltu; lämmittelysarjoja ei lasketa)
- *Tilastot → Ennätykset*: liikkeittäin kortti, jossa paras nosto (painavin sarja millä tahansa toistomäärällä) ja
  arvioitu 1 toiston maksimi nyt (paras sarja 8 viikolta, Epley) rinnakkain; uusi-merkki vain, kun aiempi paras ylittyy
- kehonpainon seuranta (valinnainen): aamupaino kysytään etusivulla kerran päivässä (*Tallenna* tai *Ei tänään*),
  painon kehitys ja painoindeksi tilastoissa, punnitukset ja pituus asetuksissa; tallentuu `kehonpaino.md`:hen;
  FitNotesin punnitukset tuodaan mukana
- vammatila: 20 kehon aluetta, liikkeiden välttäminen ja korvaaminen; ohjelma valitsee vaivalle hyvin siedetyt liikkeet
  ensin ja pysyy valituissa välineissä
- sairas- ja lomatauko kevyemmällä paluulla, palautumisen huomiointi
- pelkkä treenipäiväkirja (terveys ja hyvinvointi pois): etusivulla treeniputki ohjelman treenipäivistä, viikon sarjat ja
  treeniaika renkaina sekä voiman kehitys heti ensimmäisestä treenistä
- etusivun kortit omassa järjestyksessä (*Asetukset → Etusivu*): seuraava ohjelman päivä, omat tavoitteet (myös
  juoksuvauhdin kehitys ja vauhti samalla sykkeellä), viikkoputki (montako viikkoa peräkkäin WHO:n suositukset
  täyttyivät), palautuminen, uni, viimeksi, voiman ja juoksun kehitys sekä kehonpaino; oma askeltavoite
- **Palautuminen** (valinnainen, oletus pois): ruudut yösykkeelle, HRV:lle, hengitykselle, happisaturaatiolle, ihon
  lämpötilalle, unelle ja kuormitukselle omaan tasoon verrattuna (vihreä, keltainen tai punainen reuna; ⚠-ruudusta
  neuvo); ruudun napautus näyttää arvon käyränä 30 päivältä tai 12 viikolta; ruudut ja järjestys valittavissa; rajat tutkimuksista (lähteet sovelluksen Tietoa-sivulla), vain vihjeitä,
  ei diagnoosia. Tiedot Health Connectista vain luettuina ja vain itse käyttöön otettuina
- **Uni** (valinnainen, oletus pois): viime yö, 7 yön keskiarvo, säännöllisyys ja yöt pylväinä omaan tavalliseen
  uneen verrattuna; `uni.md`-tiedostoon ja varmuuskopioihin. Kahden unimittarin (esim. sormus ja kello) öistä
  kysytään kerran oletuslähde; yksittäisen yön lähteen voi vaihtaa kalenterin päivästä. Yösyke ja HRV vain unen lähteestä
  (alin syke 5 minuutin jaksosta). Unen napautus (Palautuminen-ruutu, viime yö, kalenterin päivä) näyttää yön
  univaiheet Health Connectista (kevyt, syvä, REM, hereillä; vain näyttö, ei tallenneta)
- **Tilastot → Uni ja palautuminen** (näkyy, kun Uni- tai Palautuminen-kortti on käytössä): valitun jakson (1, 3, 6 kk
  tai oma) uni keskimäärin edelliseen jaksoon verrattuna, nukkumaanmeno ja herätys, säännöllisyys, tavoitteen alitukset,
  yöt pylväinä tuntiviivoin ja unitavoitteella (napautus: yön vaiheet), univaiheet keskimäärin, pisin ja lyhin yö,
  yösyke ja yöarvot jakson käyrinä sekä 12 viikon kehitys
- **Sali, Liikunta tai Molemmat:** valitse aloituksessa (tai asetuksista), mitä treenaat. Molemmissa
  etusivun Tänään-kortissa ovat Sali ja Liikunta rinnakkain (useammin tehty leveämpänä, Liikunta-puolella viimeksi tehdyn
  lajin kuvake); kestävyysnäkymässä lenkin lisäys yhdellä napautuksella, viikon kilometrit, vauhti ja syke
- urheilulajit (juoksu, hiihto, salibandy, squash …) sekä sykemittarin ja älykellon tiedot
  (kesto, kalorit, keski- ja maksimisyke, sykekäyrä ja -alueet sekä askeleet heti *Treeni valmis!* -näkymässä): käsin tai Androidilla
  **Health Connectista** – treenin jälkeen *Kellon tiedot → Health Connect*, Gievra etsii treenin aikaa lähellä
  olevan kellon harjoituksen ja kysyy *Onko tämä se?* (vain luku, vain tämän treenin aikaväli, ei koko historiaa);
  kävelyssä ja retkeilyssä valinta harjoituksen sovelluksen (esim. Oura) omien ja kaikkien lähteiden askelten välillä,
  ja ilman harjoitusta askeleet liikunnan ajalta (kun liikunnalla on aloitusaika)
- salitreenin kesto ja aloitusaika käsin: ⋮ → *Muokkaa kestoa* (kellon tiedot käytössä: *Kellon tiedot* -ruudusta,
  sama arvo)
- *Lisää tehty liikunta Health Connectista* (asetus, oletus pois): etusivun painikkeesta päivän (oletus tänään)
  harjoitukset, joita ei vielä ole Gievrassa – esim. kävelymaton tai kellon sovelluksen tallentamat – avautuvat
  valmiiksi täytettynä liikuntana (laji, aika, matka, syke, kalorit, askeleet); askeleet ja matka harjoituksen
  omasta sovelluksesta, myös salitreenit (kellon tiedot päivän salitreeniin tai uusi salitreeni) ja askeleet
  ilman harjoitusta (yhtenäinen kävely vähintään 10 min, esim. kävelymatolta)
- *Tuonti, vienti ja varmuuskopio → Tuo Health Connectista*: kaikki kellon tai muun sovelluksen Health Connectiin tallentamat
  harjoitukset kerralla (30 päivää, 12 kuukautta tai kaikki; vanhemmille historialupa), esim. sovelluksesta, jolla ei
  ole omaa vientiä; valitset listasta tuotavat; jo Gievrassa olevia ei tuoda toiste (myös kahdesti tuotaessa tai
  toisen sovelluksen kopiona), ja niihin voi täydentää puuttuvat tiedot (syke, kalorit, matka, askeleet,
  aloitusaika) korvaamatta mitään; tuonnin voi keskeyttää
- *Päivän askeleet* (asetus, oletus pois): päivän askeleet Health Connectista ilman päällekkäisyyksiä (puhelin, Oura
  ym.), kävelymaton puuttuvat askeleet lisättyinä; etusivun kortissa, kalenterissa renkaana ja tilastojen
  Askeleet-välilehdellä, `askeleet.md`-tiedostossa ja varmuuskopioissa. Kalenterin päivän napautus avaa päivän
  yhteenvedon (treenit, aika, matka, askeleet), jossa pyyhkäisy vaihtaa päivää
- *Viikon liikunta* etusivun kortin Viikko-puolella: reipas liikunta 150 minuutin viikkotavoitetta vasten (kova
  minuutti lasketaan kahdesti) ja lihaskuntopäivät (tavoite 2) WHO:n liikuntasuosituksen mukaan
- rasitusta ei kysytä: kun sykettä on, se lasketaan (keskisyke % maksimisykkeestä, ACSM-rajat) ja näkyy
  syke-kortissa, ja viikon reippaat minuutit tulevat sykkeestä; maksimisykkeeksi riittää syntymävuosi
- treenin lopussa yksi *Treeni valmis!* -painike: hymiö tallentaa yhdellä napautuksella; vain Raskas tai Tahmea kysyy
  *Mikä painoi?* (päivän syyt, salissa myös raskaat liikkeet); yhteenveto näyttää vain täytetyt tiedot; lajivalinta haulla ja ryhminä, ilman GPS:ää *Ajanotto* (aloita, tauko,
  lopeta, korjattava alku ja loppu) tai *Syötä itse*; käsin syötetyn matkan ja ajan mahdoton nopeus (esim. 1 km
  ajassa 0:10) kysytään ennen tallennusta; uinnin vauhti min/km tai min/100 m (*Asetukset → Harjoittelu*)
- GPS-tallennus alkaa 5 sekunnin laskennan jälkeen (ehdit laittaa puhelimen taskuun); askelpituus (matka /
  askeleet) liikunnan tiedoissa, kun askeleet ovat mukana
- yksi ilmoitus käynnissä olevasta treenistä (laji ja kulunut aika; salitreeni, ajanotto tai GPS-lenkki)
- juoksulle oma kehitysnäkymä, erillään salista: tarkka aika, vauhti min/km ja keskinopeus, kilometrit
  viikoittain, kevyiden lenkkien (rasitus Kevyt) vauhti ja syke neljän viikon välein sekä ennätykset (5 km, 10 km,
  puolimaraton, maraton)

**GPS ja offline-kartat (valinnainen)**
- juoksussa, kävelyssä ja pyöräilyssä valitaan *📍 GPS-tila* tai *Manuaalinen* (esim. juoksumatolla); manuaalisessa
  tilassa ajanotto, ja aikaa ja matkaa voi korjata kellon tiedoista
- huonot paikannukset, mahdottomat nopeudet ja piikit suodatetaan jo treenin aikana; paikallaanolo ei kasvata matkaa
- tallennus jatkuu taustalla näytön ollessa pois, ilman Googlen palveluita; keskeytynyt tallennus palautuu
- reitti näkyy kartalla ja tallentuu `.gpx`-tiedostona treenin viereen
- kyydin tunnistus kävelyssä ja juoksussa: jos reitillä on autolla tai bussilla ajettu pätkä, Gievra kysyy
  *Nousitko kyytiin?*, ja pätkän voi poistaa reitistä, matkasta ja ajasta
- reitin korjaus poluille treenin jälkeen ladatuilla kartoilla: kytkin ja 3–10 m -liukusäädin, matka ja vauhti
  päivittyvät (aika ei); jalan kävely- ja pyörätiet ja jalkakäytävät ennen autoteitä, metsässä ja kaukana poluista
  GPS-reittiin luotetaan; alkuperäinen reitti säilyy .gpx-tiedostossa, joten korjausta voi muuttaa myöhemmin
- OpenStreetMap-kartat ilman verkkoyhteyttä: Suomi (kaikki 308 kuntaa ja kaupunkia), Ruotsi, Norja, Tanska ja Islanti kunnittain, Iso-Britannia
  paikallishallinnon alueittain (council areas), Espanja maakunnittain (provincias) ja Irlanti kreivikunnittain (counties); lataus säteen mukaan (juoksu
  ja kävely 20 km, pyöräily 100 km, säädettävä, myös rajan yli), omat alueet tai koko maa; ladattujen karttojen
  poisto ja päivitys
- **Liikuntapaikat** (*Lisää → Liikuntapaikat*): lähimmät kuntosalit, kentät, uimapaikat, laavut ja muut paikat kartalla
  ja listana ilman treeniäkin; reittiohjeet ja arvostelut puhelimen karttasovelluksessa, kotisivu selaimessa. Suomen
  paikat, ladut ja reitit (Lipas) tulevat sovelluksen mukana ja toimivat myös ilman ladattua karttaa
- kartat myös kotisivun karttahausta tiedostoina; tuonnissa kartta tunnistetaan sisällöstä (SHA-256), myös vanhemmat
  versiot ja ilman verkkoa kotisivun tarkistetaulukolla; tunnistamattoman voi tuoda tarkistamattomana
- korkeustiedot alueittain karttojen tapaan (Suomi: Maanmittauslaitoksen korkeusmalli 25 m:n ruudukkona; Ruotsi,
  Norja, Tanska, Islanti, Iso-Britannia, Espanja ja Irlanti: Copernicus DEM GLO-30, noin 30 m): reitin alla nousu, lasku ja
  korkeusprofiili, jossa jokaisen kilometrin vauhti (pyöräilyssä km/h); ilman korkeustietoja kilometrien vauhti

**Tiedostot ovat sinun**
- treenit, asetukset ja ohjelma tavallisina `.md`-tiedostoina omassa kansiossasi
- tuonti yhdellä painikkeella (sovellus tunnistaa tiedoston): FitNotes, Garmin Connect (suoritusten CSV-vienti: laji,
  aika, matka, kesto, kalorit ja syke), Gievran varmuuskopio, `.md`-treenit ja ohjelmapohjat (`.gmd`);
  luettava CSV-vienti käyttöliittymän kielellä taulukkolaskentaan tai valmentajalle (valittava sisältö ja aikaväli);
  varmuuskopio zip-tiedostona (treenit, GPS-reitit, asetukset, ohjelma, punnitukset, askeleet, uni ja tallennetut ohjelmat;
  uuteen puhelimeen palautettaessa myös asetukset ja ohjelma sellaisinaan; käytössä olevaan päiväkirjaan sairas- ja
  lomatauot yhdistetään ja vammatilasta kysytään), yksittäisten `.md`-tiedostojen tuonti
- automaattinen varmuuskopio, kun uusi versio käynnistyy ensimmäisen kerran: treenikansion `backup/`-kansioon,
  enintään kolme, oma varmuuskopio korvaa ne; Lisää → Varmuuskopio: tallenna, jaa tai poista
- lukukelvottomat treenitiedostot (esim. vaurioitunut tai väärä merkistö) kerrotaan syineen: väärän merkistön voi
  korjata (alkuperäinen jää `.bak`-tiedostoksi), muut voi lähettää ongelmaraporttina; sama tarkistus tuonnissa

## Mihin sovellus ottaa yhteyttä?

Tarkistettu julkaisuversiolla 0.3 Android-emulaattorissa (marraskuu 2026): jokainen sovelluksen avaama
verkkoyhteys kirjattiin käytön aikana.

- käyttöönotto, ohjelma, salitreeni, GPS-lenkki, sijainnin haku, Health Connect, käynnistys ja taustalla:
  **ei yhteyksiä** (Health Connect luetaan puhelimesta)
- Kartat-näkymä ja karttojen lataus: **vain GitHub** (github.com, release-assets.githubusercontent.com; tuonnin
  *Tarkista verkosta* myös api.github.com); GitHub
  näkee IP-osoitteen ja ladatut kuntapaketit, ei sijaintia, laitteen tunnisteita eikä tiliä
- Liikuntapaikat: paikat luetaan puhelimesta; jos alueen karttaa ei ole ladattu, karttaluettelo haetaan GitHubista.
  Karttasovellus ja kotisivut avautuvat vain napauttamalla
- vikailmoitus ja varmuuskopio: Androidin jakovalikko, itse valitsemasi sovellus lähettää
- ei analytiikkaa, mainoksia, kaatumisraportointia eikä Googlen Play-palveluita
- ruudunlukija (TalkBack): painikkeet, sarjan paino ja toistot sekä kalenterin päivät nimettyinä; tallennettu sarja
  kerrotaan ääneen, ja tehdyn sarjan voi poistaa toiminnoista

## Kielet

| Kieli | Tila |
|---|---|
| **Suomi** | oletus, koko sovellus; liikkeiden ja lajien nimet suomeksi, englanniksi tai molemmilla (asetus) |
| **Davvisámegiella** (pohjoissaame) | kokeellinen käyttöliittymä, kaikki tekstit ja lajien nimet. Käännökset on tarkistettu vain kielityökaluilla, ei natiivipuhujalla, joten niissä voi olla virheitä. Liikkeiden nimet saameksi (suomi rinnalla) tai englanniksi; vammatilan ohjeet ja liikevinkit saameksi, suomeksi tai englanniksi (asetus). |
| **English** | koko käyttöliittymä (oikoluettu Hunspellilla); liikkeiden ja lajien nimet aina englanniksi; haku löytää molemmilla kielillä. Tiedostot tallentuvat aina samassa muodossa, joten kieltä voi vaihtaa milloin vain. |

Korjaukset käännöksiin ovat erityisen tervetulleita, ks. [docs/kaannokset.md](docs/kaannokset.md).

## Huomioitavaa

Liikeohjeet, animaatiot ja ohjelmat on koottu tutkimuksista ja avoimista oppikirjoista, mutta ammattilainen ei
ole vielä tarkistanut niitä. Varmista oikea tekniikka valmentajalta tai fysioterapeutilta ennen raskaita
painoja. Vammatila ei korvaa lääkärin tai fysioterapeutin arviota.

## Palaute

**Palaute on enemmän kuin tervetullutta!** Virheet, puuttuvat liikkeet, oudon näköiset liikeohjeet, ideat ja
käännöskorjaukset:

- sovelluksessa: Lisää → *Ilmoita ongelmasta* (vinkit siitä, mitä liittää; liitteeksi treenitiedostot, tuontitiedostot ja
  kuvakaappaukset; mukana puhelimen malli ja asetukset, ei sijaintia) tai *Lähetä palautetta*. Kirjoittaa voi suomeksi,
  saameksi tai englanniksi.
- sähköposti: [treeni@somby.fi](mailto:treeni@somby.fi)
- GitHubissa: [virheilmoitukset ja ehdotukset](../../issues)

## Avoin lähdekoodi

Gievra on vapaa ohjelma [GNU GPL v3.0](LICENSE) -lisenssillä: saat käyttää, tutkia, muokata ja jakaa sitä,
kunhan muokatut versiot jaetaan samalla lisenssillä. Sovelluksen käyttämien kirjastojen ja fonttien lisenssit
näkyvät sovelluksessa (Lisää → Tietoa, palaute ja tuki → Avoin lähdekoodi ja lisenssit).

**Kuvat:** treeni-ilmoituksen taustakuvat (`note_bg_*.png`) on piirretty Gievraa varten skriptillä
[`tools/make_note_bg.py`](tools/make_note_bg.py) (ei kolmannen osapuolen kuvia), ja ne ovat sovelluksen kanssa
samalla lisenssillä. Lihaskartan piirros: [Ryan Graves](https://www.figma.com/community/file/1320468164820924031),
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), muokattu skriptillä [`tools/body_map.py`](tools/body_map.py)
(lihakset ryhmitelty, yksityiskohtia karsittu, alaselkä lisätty).

**Kartat:** ladattavat karttapaketit perustuvat OpenStreetMap-aineistoon (© OpenStreetMap contributors) ja
ovat [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) -lisenssin alaisia (sovelluksen koodista
erillisinä tiedostoina). Rannikot ja rajat pienillä mittakaavoilla: Natural Earth (public
domain). Suomen kunta- ja maakuntarajat: Tilastokeskus, CC BY 4.0. Ruotsin, Norjan, Tanskan, Islannin,
Espanjan ja Irlannin aluerajat: OpenStreetMap (ODbL). Iso-Britannian alueet: Office for National Statistics, Open Government
Licence v3.0; sisältää OS:n aineistoa © Crown copyright and database right 2024. Korkeustiedot (Suomi):
Maanmittauslaitos, Korkeusmalli 10 m (2019), CC BY 4.0, keskiarvoistettu 25 metrin ruudukoksi. Muiden maiden
korkeustiedot: produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH
2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge
of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus
WorldDEM-30. Paketit tehdään työkaluilla
`tools/map_extract.py`, `tools/osm_bounds.py`, `tools/ons_bounds.py` ja `tools/map_country.py`.

**Suomen liikuntapaikat ja reitit:** [Lipas](https://www.lipas.fi/), Jyväskylän yliopisto,
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), muokattu skriptillä [`tools/lipas_data.py`](tools/lipas_data.py)
(osa lajeista ja tiedoista, reitit yksinkertaistettu, ei yhteystietoja).

Rakentaminen (Flutter):

```bash
flutter pub get
flutter test
flutter build apk --release
```

Lisää: [docs/KEHITYS.md](docs/KEHITYS.md) (tiedostomuoto, rakenne), [docs/verkkoversio.md](docs/verkkoversio.md)
(verkkoversio ja `.gmd`-muoto) ja [docs/tutkimus/](docs/tutkimus/) (lähteet).

**Lisälupa (GPL v3, kohta 7):** *If you modify this Program, or any covered work, by linking or combining it
with Google Play services libraries (or a modified version of those libraries), containing parts covered by the
terms of their licenses, the licensors of this Program grant you additional permission to convey the resulting
work.*

## Tue

Gievra on ja pysyy maksuttomana. Jos se on sinulle hyödyllinen, voit tarjota kahvit:
[buymeacoffee.com/sombyduodji](https://buymeacoffee.com/sombyduodji) ☕

---

**In English:** Gievra (North Sámi for *strong*) is a free, open-source training log for the gym and sports,
fully in Finnish and English, with an experimental North Sámi interface. Workouts are plain
Markdown files in a folder you choose; no account, no ads, no tracking. It builds evidence-based programs
(including kettlebell programs), separates warm-up sets, adapts suggestions to your feedback, and shares programs
as `.gmd` templates. Try the demo and program builder in your browser:
[gievra.somby.fi/app](https://gievra.somby.fi/app/?lang=en). English home page: [gievra.somby.fi/en](https://gievra.somby.fi/en/). Feedback is very welcome.

Tekijä: Juha Somby · [treeni@somby.fi](mailto:treeni@somby.fi)
