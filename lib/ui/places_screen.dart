import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Theme;
import 'package:flutter/material.dart' as m show Theme;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' show Theme;

import '../app_info.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../maps/lipas.dart';
import '../maps/map_store.dart';
import '../maps/map_view.dart';
import '../maps/places.dart';
import '../maps/places_layer.dart';
import '../maps/pmtiles.dart';
import '../theme.dart';
import 'locate.dart';
import 'maps_screen.dart';
import 'widgets.dart';

/// Liikuntapaikat: ladatut kartat ilman treeniä (käyttäjä 26.12.). Kuntosalit, kentät, uimapaikat, laavut ja talvipaikat
/// kartalla ja lähimmät listana. Kaikki luetaan ladatuista kartoista ja Suomessa sovelluksen mukana tulevista tiedoista
/// (Lipas): ei verkkoliikennettä, sijainti pysyy puhelimessa. Ilman karttaa Suomen paikat näkyvät listana.
class PlacesScreen extends StatefulWidget {
  const PlacesScreen({super.key});

  /// Testeissä pois: karttapohjan piirto omissa isolaateissaan peruuntuu poikkeuksella, kun näkymä suljetaan.
  @visibleForTesting
  static bool drawMap = true;

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  final _store = MapStore.instance;
  final _map = MapController();
  final _closed = Completer<void>();
  List<PmTilesFile>? _files; // null = avataan
  PlaceFinder? _finder;
  LipasData? _lipas;
  bool _hasMaps = false; // tarkkoja karttoja ladattu
  Theme? _theme;
  Brightness? _brightness;
  (double, double)? _here;
  LatLng _center = const LatLng(65, 26);
  bool _mapReady = false;
  bool _panned = false; // käyttäjä siirsi karttaa: etäisyydet kartan keskeltä
  bool _locating = false;
  bool _wasDownloading = false;
  MapPlace? _selected;
  (double, double) _spot = (0, 0); // valitun paikan (reitin lähin) kohta
  Timer? _settle;

  @override
  void initState() {
    super.initState();
    _store.addListener(_storeChanged);
    _open(first: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final b = m.Theme.of(context).brightness;
    if (b == _brightness) return;
    _brightness = b;
    mapTheme(b).then((x) {
      if (mounted && b == _brightness) setState(() => _theme = x);
    });
  }

  @override
  void dispose() {
    _closed.complete();
    _settle?.cancel();
    _store.removeListener(_storeChanged);
    _finder?.dispose();
    _map.dispose();
    super.dispose();
  }

  void _storeChanged() {
    if (!mounted) return;
    final busy = _store.downloads.isNotEmpty;
    // Lataus valmistui (täällä tai Kartat-näkymässä): uudet kartat käyttöön.
    if (_wasDownloading && !busy) _open();
    _wasDownloading = busy;
    setState(() {});
  }

  /// Tarkat kartat, joista paikat löytyvät (yleiskartassa niitä ei ole).
  bool _covers(double lat, double lon) {
    if (_store.catalogs.isNotEmpty && _store.covers(lat, lon)) return true;
    // Ilman luetteloa (vain tuotuja tiedostoja) riittää tiedoston rajaus.
    return _store.catalogs.isEmpty &&
        (_files ?? const <PmTilesFile>[]).any((f) {
          final (w, s, e, n) = f.bounds;
          return f.maxZoom >= 14 && lon >= w && lon <= e && lat >= s && lat <= n;
        });
  }

  Future<void> _open({bool first = false}) async {
    var files = <PmTilesFile>[];
    try {
      await _store.load(network: false);
      files = await _store.openFiles();
      if (first) _here = await lastLocation();
      _lipas ??= await LipasData.load();
    } catch (_) {
      // Lukuvirhe: sama kuin ei karttoja, latausta voi yrittää uudelleen.
    }
    if (!mounted) return;
    final fresh = !_hasMaps; // ensimmäiset kartat: kartan aloituskohta
    _finder?.dispose();
    _files = files;
    final detailed = files.where((f) => f.maxZoom >= 14).toList();
    _hasMaps = detailed.isNotEmpty;
    _finder = PlaceFinder(PlaceCache(files), lipas: _lipas)..addListener(_found);
    final here = _here;
    if (!_hasMaps && here != null) _center = LatLng(here.$1, here.$2);
    if (fresh && _hasMaps) {
      if (here != null && _covers(here.$1, here.$2)) {
        _center = LatLng(here.$1, here.$2);
      } else {
        // Sijaintia ei tiedetä tai sen kohdalla ei ole karttaa: ladatun alueen keskelle.
        final (w, s, e, n) = detailed.first.bounds;
        _center = LatLng((s + n) / 2, (w + e) / 2);
      }
    }
    setState(() {});
    if (_hasMaps || here != null) _search();
    // Ensimmäisen latauksen jälkeen: alueen haku tyytyi karkeaan sijaintiin, tarkennetaan se.
    if ((first || fresh) && detailed.isNotEmpty) unawaited(_locate(quiet: true));
  }

  void _found() {
    if (mounted) setState(() {});
  }

  bool _shown(MapPlace p) => !settings.placesHidden.contains(p.group.name);

  void _search() {
    final f = _finder;
    if (f == null) return;
    unawaited(f.focus(_center.latitude, _center.longitude, enough: () => f.places.where(_shown).length >= 8));
  }

  /// [area]: vain oma alue latausta varten (karkea sijainti riittää).
  Future<void> _locate({bool quiet = false, bool area = false}) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final loc = await locateOnce(
        context,
        purpose: t('Lähimpien liikuntapaikkojen näyttämiseen'),
        // Ilman ladattua karttaa ei ole mitä selata: neuvotaan painike, jolla kartat voi valita.
        denied: _hasMaps
            ? t('Sijaintilupaa ei annettu. Voit silti selata karttaa.')
            : t('Sijaintilupaa ei annettu. Voit valita kartat itse.'),
        notFound: _hasMaps
            ? t('Sijaintia ei löytynyt. Voit silti selata karttaa.')
            : t('Sijaintia ei löytynyt. Voit valita kartat itse.'),
        cancel: _closed.future,
        quiet: quiet,
        area: area,
      );
      if (loc == null || !mounted) return;
      setState(() => _here = loc);
      // Hiljainen haku ei siirrä karttaa, jota käyttäjä jo selaa.
      if (!quiet || (!_panned && _selected == null)) _toHere(quiet: quiet);
    } catch (_) {
      // Paikannusta ei ole (esim. testit): kartta toimii ilman.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Kartta omaan sijaintiin. [quiet]: ei alueelle, jolla ei ole karttaa (napista kyllä: siellä tarjotaan latausta).
  void _toHere({bool quiet = false}) {
    final h = _here;
    if (h == null || (quiet && !_covers(h.$1, h.$2))) return;
    _panned = false;
    _moveTo(LatLng(h.$1, h.$2), math.max(_mapReady ? _map.camera.zoom : 13, 13));
  }

  void _moveTo(LatLng to, double zoom) {
    _settle?.cancel();
    setState(() => _center = to);
    if (_mapReady) _map.move(to, zoom);
    _search();
  }

  void _moved(MapCamera cam, bool gesture) {
    if (!gesture) return;
    _panned = true;
    // Haku ja lista vasta, kun kartta pysähtyy.
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() => _center = cam.center);
      _search();
    });
  }

  /// Etäisyydet omasta sijainnista, kunnes karttaa siirretään muualle.
  (bool, double, double) get _from {
    final here = _here;
    final mine = !_panned && here != null && (_covers(here.$1, here.$2) || _center == LatLng(here.$1, here.$2));
    return mine ? (true, here.$1, here.$2) : (false, _center.latitude, _center.longitude);
  }

  void _select(MapPlace p) {
    final (_, lat, lon) = _from;
    _spot = p.spotFrom(lat, lon);
    setState(() => _selected = p);
    if (_mapReady && _hasMaps) {
      _map.move(LatLng(_spot.$1, _spot.$2), math.max(_map.camera.zoom, p is RoutePlace ? 13 : 15));
    }
  }

  String get _at => '${_spot.$1.toStringAsFixed(6)},${_spot.$2.toStringAsFixed(6)}';

  /// Reittiohjeet toisessa sovelluksessa: vain tästä painikkeesta, ja mukana on vain paikan sijainti ja nimi.
  Future<void> _directions(MapPlace p) =>
      _openMaps('geo:$_at?q=$_at(${Uri.encodeComponent(p.name.isEmpty ? placeKindLabel(p) : p.name)})');

  /// Paikan omat tiedot (aukiolo, arvostelut, kotisivu) karttasovelluksesta: haku nimellä paikan kohdalta. Pelkkä
  /// sijainti avaisi vain nastan ilman tietoja.
  Future<void> _details(MapPlace p) => _openMaps('geo:$_at?q=${Uri.encodeComponent(p.name)}');

  /// Kotisivu selaimeen (osoite Lipaksesta, vain http ja https).
  Future<void> _homePage(MapPlace p) async {
    final u = Uri.tryParse(p.www);
    if (u == null || !(u.isScheme('https') || u.isScheme('http'))) return;
    var ok = false;
    try {
      ok = await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Sivua ei voitu avata.'))));
    }
  }

  /// Haku ilman ladattua karttaa. Sijainti 0,0 = karttasovellus hakee itse tietämänsä paikan läheltä: Gievra ei
  /// anna sijaintia.
  Future<void> _searchElsewhere(String query) => _openMaps('geo:0,0?q=${Uri.encodeComponent(query)}');

  Future<void> _openMaps(String uri) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t('Karttasovellusta ei löytynyt tästä puhelimesta.'))));
    }
  }

  Future<void> _download(MapPack pack) async {
    // Yleiskartta (noin 100 Mt) ei tule mukaan: paikat löytyvät ilman sitä, ja sen voi ladata erikseen.
    final packs = withElev([pack]);
    final failed = await _store.download(packs, overview: false);
    if (!mounted || failed.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t('Karttoja ei voitu ladata: {0}', [failed.first.error]))));
  }

  /// [manage]: ladatut kartat (poisto), muuten lataus.
  Future<void> _chooseMaps({bool manage = false}) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MapsScreen(initialTab: manage ? null : 0)));
    if (mounted) await _open();
  }

  /// Oma alue ensimmäistä karttaa varten: sijainti ja karttaluettelo (verkosta vain tästä painikkeesta).
  Future<void> _findArea() async {
    await _locate(area: true);
    if (!mounted || _here == null) return;
    setState(() => _locating = true);
    try {
      await _store.load(refresh: true, maxAge: MapStore.catalogMaxAge);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _locating = false);
    if (_store.catalogs.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t('Karttaluetteloa ei saatu. Tarkista verkkoyhteys.'))));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: BarTitle(Text(t('Liikuntapaikat'))),
        actions: [
          IconButton(
            key: const ValueKey('places_maps'),
            icon: const Icon(Icons.map_outlined),
            tooltip: t('Kartat'),
            onPressed: () => _chooseMaps(manage: true),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: SamiBand(height: 4, pattern: false)),
          Expanded(
            child: _files == null || _theme == null
                ? const Center(child: CircularProgressIndicator())
                : !_hasMaps && (_here == null || _finder!.places.isEmpty)
                ? _noMaps(context)
                : !_hasMaps
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _filters(context),
                      Expanded(child: _list(context)),
                    ],
                  )
                : LayoutBuilder(
                    builder: (context, box) {
                      final wide = box.maxWidth > box.maxHeight;
                      final parts = [
                        Expanded(flex: wide ? 1 : 5, child: _mapView(context)),
                        Expanded(flex: wide ? 1 : 4, child: _list(context)),
                      ];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _filters(context),
                          Expanded(
                            child: wide ? Row(children: parts) : Column(children: parts),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );

  Widget _filters(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
    child: Row(
      children: [
        for (final g in PlaceGroup.values)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FilterChip(
              key: ValueKey('places_${g.name}'),
              showCheckmark: false,
              avatar: Icon(placeGroupIcon(g), size: 18, color: placeColor(context, g)),
              label: Text(placeGroupLabel(g)),
              selected: !settings.placesHidden.contains(g.name),
              onSelected: (_) {
                settings.togglePlaces(g.name);
                if (_selected != null && !_shown(_selected!)) setState(() => _selected = null);
                _search();
              },
            ),
          ),
      ],
    ),
  );

  Widget _mapView(BuildContext context) {
    final cs = m.Theme.of(context).colorScheme;
    final files = _files!;
    final covered = _covers(_center.latitude, _center.longitude);
    // Ladattujen karttojen ulkopuolella suurennetaan yleiskarttaa, ettei kartta jää tyhjäksi (kuten RouteMap).
    final tileZoom = covered ? 15 : files.map((f) => f.maxZoom).reduce(math.min).clamp(0, 15);
    final here = _here;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _center,
                initialZoom: 13,
                // Kuntien kartat alkavat tasolta 11: ilman yleiskarttaa kauempaa näkyisi tyhjää.
                minZoom: files.map((f) => f.minZoom).reduce(math.min).clamp(4, 11).toDouble(),
                maxZoom: 18,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onMapReady: () => _mapReady = true,
                onPositionChanged: _moved,
                onTap: (_, _) => setState(() => _selected = null),
              ),
              children: [
                if (PlacesScreen.drawMap)
                  VectorTileLayer(
                    key: ValueKey('$tileZoom ${files.length}'),
                    theme: _theme!,
                    tileProviders: TileProviders({'protomaps': OfflineTileProvider(files, maxZoom: tileZoom)}),
                    fileCacheMaximumSizeInBytes: 20 << 20,
                    layerMode: VectorTileLayerMode.vector, // ks. map_view.dart
                  ),
                if (here != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(here.$1, here.$2),
                        width: 22,
                        height: 22,
                        child: Semantics(
                          label: t('Oma sijainti'),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Sami.blue,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                PolylineLayer(
                  polylines: [
                    for (final p in _finder!.places)
                      if (p is RoutePlace && _shown(p))
                        for (final l in p.lines)
                          Polyline(
                            points: [for (final (lat, lon) in l) LatLng(lat, lon)],
                            color: placeColor(context, p.group).withValues(alpha: identical(p, _selected) ? 1 : .55),
                            strokeWidth: identical(p, _selected) ? 5 : 2.5,
                          ),
                  ],
                ),
                PlaceMarkers(
                  places: [
                    for (final p in _finder!.places)
                      if (_shown(p)) p,
                  ],
                  selected: _selected,
                  onTap: _select,
                  onGroup: (at, zoom) {
                    _panned = true;
                    _moveTo(at, zoom);
                  },
                ),
              ],
            ),
            Positioned(
              right: 6,
              bottom: 4,
              child: GestureDetector(
                onTap: () => launchUrl(Uri.parse(MapCredits.osmUrl), mode: LaunchMode.externalApplication),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  color: cs.surface.withValues(alpha: .75),
                  child: Text(MapCredits.osm, style: TextStyle(fontSize: 10, color: cs.onSurface)),
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: IconButton.filledTonal(
                key: const ValueKey('placesLocate'),
                tooltip: t('Oma sijainti'),
                onPressed: _locating
                    ? null
                    : () {
                        // Tunnettu sijainti heti, tarkempi perässä.
                        _panned = false;
                        if (_here != null) _toHere();
                        _locate();
                      },
                icon: _locating
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.my_location),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kartan keskikohdan alueen lataus, kun sen karttaa ei ole. Koko näkyy ennen latausta.
  Widget _offer(BuildContext context) {
    if (_store.downloads.isNotEmpty) return const MapDownloadCard();
    final pack = _store.packAt(_center.latitude, _center.longitude);
    // Yleiskartta näyttää maan karkeasti myös ladattujen alueiden ulkopuolella.
    final c = _store.catalogs[pack?.country];
    final over =
        !_hasMaps || c == null || _store.isInstalled(c.overview) || (c.all != null && _store.isInstalled(c.all!))
        ? null
        : c.overview;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t('Tämän alueen karttaa ei ole ladattu')),
            const SizedBox(height: 8),
            pack == null
                ? OutlinedButton(onPressed: _chooseMaps, child: Text(t('Valitse kartat itse')))
                : FilledButton(
                    onPressed: () => _download(pack),
                    child: Text(
                      t('Lataa {0} · {1}', [
                        pack.label(uiLang),
                        mapSizeText([pack], overview: false),
                      ]),
                    ),
                  ),
            if (over != null) ...[
              const SizedBox(height: 4),
              TextButton(
                key: const ValueKey('placesOverview'),
                onPressed: () => _download(over),
                child: Text(t('Lataa yleiskartta · {0}', [fmtBytes(over.size)]), textAlign: TextAlign.center),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _selectedCard(BuildContext context, MapPlace sel) {
    final sub = TextStyle(fontSize: 12, color: m.Theme.of(context).colorScheme.onSurfaceVariant);
    final here = _here;
    return Card(
      margin: const EdgeInsets.fromLTRB(14, 2, 14, 4),
      key: const ValueKey('placeSelected'),
      child: Column(
        children: [
          ListTile(
            leading: Icon(placeIcon(sel), color: placeColor(context, sel.group)),
            title: Text(sel.name.isEmpty ? placeKindLabel(sel) : sel.name),
            subtitle: Text(
              [
                if (sel.name.isNotEmpty || sel is RoutePlace) placeKindText(sel),
                if (here != null) placeDistance(sel.metersTo(here.$1, here.$2)),
              ].join(' · '),
              style: sub,
            ),
            trailing: IconButton(
              tooltip: t('Sulje'),
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _selected = null),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Flex(
              direction: bigText(context) ? Axis.vertical : Axis.horizontal,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: bigText(context) ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
              spacing: 8,
              children: [
                for (final (key, icon, label, open) in [
                  ('placeRoute', Icons.directions_outlined, t('Reittiohjeet'), _directions),
                  if (sel.name.isNotEmpty) ('placeInfo', Icons.info_outline, t('Tiedot ja arvostelut'), _details),
                ])
                  Flexible(
                    flex: bigText(context) ? 0 : 1,
                    fit: bigText(context) ? FlexFit.loose : FlexFit.tight,
                    child: OutlinedButton.icon(
                      key: ValueKey(key),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                      onPressed: () => open(sel),
                      icon: Icon(icon),
                      label: Text(label, textAlign: TextAlign.center),
                    ),
                  ),
              ],
            ),
          ),
          if (sel.www.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('placeWww'),
                  onPressed: () => _homePage(sel),
                  icon: const Icon(Icons.public),
                  label: Text(t('Kotisivu')),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context) {
    final cs = m.Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    final sel = _selected;
    final (fromHere, lat, lon) = _from;
    final near = [
      for (final p in _finder!.places)
        if (_shown(p)) (p, p.metersTo(lat, lon)),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    final covered = _covers(_center.latitude, _center.longitude);
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      children: [
        if (!covered) _offer(context),
        Row(
          children: [
            Expanded(child: SectionLabel(fromHere ? t('Lähimmät') : t('Lähimmät kartan keskeltä'))),
            if (_finder!.busy) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ),
        if (near.isEmpty && !_finder!.busy)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              PlaceGroup.values.every((g) => settings.placesHidden.contains(g.name))
                  ? t('Valitse ylhäältä, mitä paikkoja näytetään.')
                  : t('Ladatuista kartoista ei löytynyt näitä paikkoja läheltä.'),
              style: sub,
            ),
          ),
        for (final (p, d) in near.take(40))
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            minVerticalPadding: 6,
            selected: identical(p, sel),
            leading: Icon(placeIcon(p), color: placeColor(context, p.group)),
            title: Text(p.name.isEmpty ? placeKindLabel(p) : p.name),
            subtitle: p.name.isEmpty && p is! RoutePlace ? null : Text(placeKindText(p), style: sub),
            trailing: Text(placeDistance(d), style: const TextStyle(fontSize: 14)),
            onTap: () => _select(p),
          ),
        const SizedBox(height: 8),
        Text(
          _lipas == null
              ? t('Paikat ovat OpenStreetMapista, ja osa voi puuttua.')
              : t(
                  'Paikat: OpenStreetMap ja Suomessa Lipas (Jyväskylän yliopisto, CC BY 4.0, tiedot {0}). Osa voi '
                  'puuttua, eikä latujen kuntoa näy.',
                  [numDate(DateTime.parse(_lipas!.date), year: true)],
                ),
          style: sub,
        ),
        if (!_hasMaps) ..._searches(context),
      ],
    );
    // Valitun tiedot listan yläpuolella eikä listassa: näkyvät, vaikka lista olisi vieritetty alas. Suurella tekstillä
    // tai vaakanäytöllä kortti vie enintään osan tilasta ja vierii itse.
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sel != null)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * .65),
              child: SingleChildScrollView(child: _selectedCard(context, sel)),
            ),
          Expanded(child: list),
        ],
      ),
    );
  }

  /// Haut puhelimen karttasovelluksessa.
  List<Widget> _searches(BuildContext context) => [
    const SizedBox(height: 28),
    Text(t('Tai etsi ilman latausta'), style: const TextStyle(fontWeight: FontWeight.w700)),
    const SizedBox(height: 4),
    Text(
      t('Haku avautuu puhelimesi karttasovelluksessa. Gievra ei anna sille sijaintiasi.'),
      style: TextStyle(fontSize: 12, color: m.Theme.of(context).colorScheme.onSurfaceVariant),
    ),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        // Hakusana suomeksi tai englanniksi: karttasovellukset eivät tunne saamenkielisiä.
        for (final (group, label, fi, en) in [
          (PlaceGroup.gym, t('Kuntosalit'), 'kuntosali', 'gym'),
          (PlaceGroup.gym, t('Ulkokuntosalit'), 'ulkokuntosali', 'outdoor gym'),
          (PlaceGroup.games, t('Urheilukentät'), 'urheilukenttä', 'sports field'),
          (PlaceGroup.swim, t('Uimapaikat'), 'uimapaikka', 'swimming'),
          (PlaceGroup.hike, t('Laavut'), 'laavu', 'lean-to shelter'),
          (PlaceGroup.winter, t('Hiihtoladut'), 'hiihtolatu', 'ski trail'),
        ])
          ActionChip(
            key: ValueKey('placesFind_$en'),
            avatar: Icon(placeGroupIcon(group), color: placeColor(context, group)),
            label: Text(label),
            onPressed: () => _searchElsewhere(isEnglish ? en : fi),
          ),
      ],
    ),
  ];

  /// Ei vielä yhtään tarkkaa karttaa: oma alue sijainnin mukaan tai valinta itse.
  Widget _noMaps(BuildContext context) {
    final cs = m.Theme.of(context).colorScheme;
    final here = _here;
    final pack = here == null ? null : _store.packAt(here.$1, here.$2);
    final busy = _store.downloads.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.map_outlined, size: 56, color: cs.onSurfaceVariant),
        const SizedBox(height: 12),
        Text(
          t('Lataa ensin kartta'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          t(
            'Kartalla näkyvät kuntosalit, kentät, uimapaikat, laavut ja muut liikuntapaikat. Kartta toimii ladattuna '
            'ilman verkkoa, eikä sijaintiasi lähetetä minnekään.',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        if (busy)
          const MapDownloadCard()
        else ...[
          if (pack != null)
            FilledButton(
              key: const ValueKey('placesDownload'),
              onPressed: () => _download(pack),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  t('Lataa {0} · {1}', [
                    pack.label(uiLang),
                    mapSizeText([pack], overview: false),
                  ]),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            FilledButton.icon(
              key: const ValueKey('placesFindArea'),
              onPressed: _locating ? null : _findArea,
              icon: _locating
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location),
              label: Text(_locating ? t('Haetaan sijaintia…') : t('Etsi oma alueeni')),
            ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _chooseMaps, child: Text(t('Valitse kartat itse'))),
        ],
        ..._searches(context),
      ],
    );
  }
}

/// Paikat merkkeinä; kaukaa lähekkäiset yhdistetään luvuksi, jota napauttamalla kartta lähenee.
class PlaceMarkers extends StatelessWidget {
  final List<MapPlace> places;
  final MapPlace? selected;
  final void Function(MapPlace) onTap;

  /// Ryhmän napautus: ryhmän keskikohta ja uusi zoomitaso.
  final void Function(LatLng, double) onGroup;
  const PlaceMarkers({super.key, required this.places, required this.onTap, required this.onGroup, this.selected});

  /// Ryhmittely ruutuihin, joiden koko on [cell] pistettä kokonaisella zoomitasolla: ryhmät pysyvät samoina
  /// karttaa siirrettäessä.
  static List<List<MapPlace>> cluster(Iterable<MapPlace> places, double zoom, {double cell = 56}) {
    if (zoom >= 16) {
      return [
        for (final p in places) [p],
      ];
    }
    final n = 256 * math.pow(2, zoom.floor()) / cell;
    final out = <(int, int), List<MapPlace>>{};
    for (final p in places) {
      final r = p.lat.clamp(-85.0, 85.0) * math.pi / 180;
      final x = (p.lon + 180) / 360 * n;
      final y = (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * n;
      (out[(x.floor(), y.floor())] ??= []).add(p);
    }
    return out.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final cam = MapCamera.of(context);
    final cs = m.Theme.of(context).colorScheme;
    final b = cam.visibleBounds;
    final sel = selected;
    // Koko ruutu mukaan, vaikka vain osa siitä näkyisi: muuten luku vaihtuisi kartan reunassa.
    final groups = cluster([
      for (final p in places)
        if (!identical(p, sel)) p,
    ], cam.zoom);
    Marker one(MapPlace p, {bool big = false}) => Marker(
      point: LatLng(p.lat, p.lon),
      width: 44,
      height: 44,
      child: Semantics(
        button: true,
        label: placeLabel(p),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(p),
          child: Center(
            child: Container(
              width: big ? 38 : 28,
              height: big ? 38 : 28,
              decoration: BoxDecoration(
                color: cs.surface,
                shape: BoxShape.circle,
                border: Border.all(color: placeColor(context, p.group), width: big ? 3 : 1.5),
              ),
              child: Icon(placeIcon(p), size: big ? 22 : 16, color: placeColor(context, p.group)),
            ),
          ),
        ),
      ),
    );
    return MarkerLayer(
      markers: [
        for (final g in groups)
          if (g.any((p) => b.contains(LatLng(p.lat, p.lon))))
            if (g.length == 1)
              one(g.first)
            else
              () {
                final at = LatLng(
                  g.fold<double>(0, (a, p) => a + p.lat) / g.length,
                  g.fold<double>(0, (a, p) => a + p.lon) / g.length,
                );
                return Marker(
                  point: at,
                  width: 48,
                  height: 48,
                  child: Semantics(
                    button: true,
                    label: t('{0} paikkaa, lähennä', [g.length]),
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onGroup(at, math.min(cam.zoom.floor() + 2, 16).toDouble()),
                      child: Center(
                        child: Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: cs.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: cs.onSurface, width: 1.5),
                          ),
                          child: Text(
                            '${g.length}',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cs.onSurface),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }(),
        if (sel != null) one(sel, big: true),
      ],
    );
  }
}
