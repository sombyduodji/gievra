import 'package:flutter/material.dart';

import '../app_state.dart';
import '../exercises.dart' show exerciseLabel;
import '../injuries.dart';
import '../theme.dart';
import 'widgets.dart';
import '../l10n.dart';
import 'landscape.dart';

/// Vammatila: valitse alueet. [picker] = palauttaa valinnan (aloituskysely), muuten tallentaa asetuksiin.
class InjuryScreen extends StatefulWidget {
  final List<String> initial;
  final bool picker;
  const InjuryScreen({super.key, required this.initial, this.picker = false});
  @override
  State<InjuryScreen> createState() => _InjuryScreenState();
}

class _InjuryScreenState extends State<InjuryScreen> {
  late final Set<String> _sel = {...widget.initial};

  /// Valintoja muutettu tallentamatta (Takaisin kysyy ensin; ennen valinta hylättiin hiljaa, yötesti 15.11.).
  bool get _dirty => _sel.length != widget.initial.toSet().length || !_sel.containsAll(widget.initial);
  bool _leaving = false;

  Future<void> _confirmLeave() async {
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Tallennetaanko muutokset?')),
        content: Text(t('Muuten muutokset hylätään.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'discard'), child: Text(t('Hylkää'))),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Peruuta'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: Text(t('Tallenna'))),
        ],
      ),
    );
    if (!mounted || r == null) return;
    if (r == 'save') {
      await _save();
    } else {
      setState(() => _leaving = true);
      Navigator.pop(context);
    }
  }

  Future<void> _save() async {
    final ids = [
      for (final r in injuryRegions)
        if (_sel.contains(r.id)) r.id,
    ];
    setState(() => _leaving = true);
    if (widget.picker) {
      Navigator.pop(context, ids);
      return;
    }
    // Väliaikaiset korvaukset (käyttäjä 16.11.): ohjelmaa ei luoda uudelleen (ennen omat muutokset katosivat).
    // Treeni käyttää korvaavia liikkeitä niin kauan kuin vammatila on päällä; poisto palauttaa alkuperäiset.
    settings.setInjuries(ids);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    return PopScope(
      canPop: _leaving || !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: LandscapeBar(
          title: BarTitle(Text(t('Vammatila'))),
          actions: [TextButton(onPressed: _save, child: Text(widget.picker ? t('Valmis') : t('Tallenna')))],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            const SizedBox(height: 12),
            LangNotice(
              settings.healthLang == 'se'
                  ? t(
                      'Saamenkieliset ohjeet on tarkistettu vain kielityökaluilla, ei natiivipuhujalla. Jos jokin on epäselvää, vaihda ne asetuksista suomeksi tai englanniksi.',
                    )
                  : t('Vammatilan ohjeet saa nyt myös saameksi: Asetukset → Vammatilan ohjeet ja liikevinkit.'),
              show: uiLang == 'se',
            ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Sami.red.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Sami.red.withValues(alpha: .6)),
              ),
              child: Text(
                t(
                  'Vammatila ei tee diagnoosia eikä korvaa fysioterapeutin tai lääkärin arviota. Se ehdottaa '
                  'varovaisia muutoksia harjoitteluun. Jos kipu on kova, pahenee tai ei helpota parissa '
                  'viikossa, hakeudu ammattilaisen arvioon.',
                ),
                style: TextStyle(fontSize: 13),
              ),
            ),
            // Oma avain jokaiselle: ilman sitä avattu kohta sulkeutui, kun se vieritettiin pois näkyvistä (yötesti 29.12.).
            CardGroup(
              margin: const EdgeInsets.only(top: 10),
              padding: EdgeInsets.zero,
              children: [
                ExpansionTile(
                  key: const PageStorageKey('injuryRedFlags'),
                  shape: const Border(),
                  childrenPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: IconTile(Icons.warning_amber, redText(context), size: 38),
                  title: WordFit(t('Punaiset liput: milloin lääkäriin')),
                  children: [Padding(padding: const EdgeInsets.only(bottom: 8), child: _Rules(injuryRedFlags))],
                ),
              ],
            ),
            CardGroup(
              margin: const EdgeInsets.only(top: 10),
              padding: EdgeInsets.zero,
              children: [
                ExpansionTile(
                  key: const PageStorageKey('injuryPainScale'),
                  shape: const Border(),
                  childrenPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: IconTile(Icons.speed, blueText(context), size: 38),
                  title: WordFit(t('Kipuasteikko ja paluu kuormaan')),
                  children: [Padding(padding: const EdgeInsets.only(bottom: 8), child: _Rules(injuryGeneralRules))],
                ),
              ],
            ),
            SectionLabel(t('Missä vaiva on?')),
            for (final r in injuryRegions)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ExpansionTile(
                  key: PageStorageKey('injury_${r.id}'),
                  shape: const Border(),
                  // Ruudulle alueen nimi: TalkBack luki pelkän "Valintaruutu" (uiautomator NAF, yötesti 18.11.).
                  leading: Semantics(
                    label: t(r.name),
                    child: Checkbox(
                      value: _sel.contains(r.id),
                      onChanged: (v) => setState(() => v == true ? _sel.add(r.id) : _sel.remove(r.id)),
                    ),
                  ),
                  title: WordFit(t(r.name)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t(r.explanation), style: const TextStyle(fontSize: 13)),
                    if (r.avoid.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(t('Vältä aluksi: {0}', [r.avoid.map(exerciseLabel).join(', ')]), style: sub),
                    ],
                    if (r.recommended.isNotEmpty)
                      Text(t('Yleensä hyvin siedetyt: {0}', [r.recommended.map(exerciseLabel).join(', ')]), style: sub),
                    if (r.tendon.isNotEmpty) ...[const SizedBox(height: 6), Text(t(r.tendon), style: sub)],
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(t('Lähteet: JOSPT-hoitosuositukset, Käypä hoito, BJSM ym.'), style: sub),
          ],
        ),
      ),
    );
  }
}

/// Ohjeteksti otsikoittain käyttöliittymän (tai ohjeiden) kielellä; **lihavointi** tekstin sisällä.
class _Rules extends StatelessWidget {
  final List<(String, List<String>)> sections;
  const _Rules(this.sections);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, (title, items)) in sections.indexed) ...[
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 8, bottom: 4),
          child: Text(t(title), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        for (final x in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text.rich(
              // Numeroidut vaiheet ilman luettelomerkkiä.
              _rich(x.startsWith(RegExp(r'\d+\. ')) ? t(x) : '• ${t(x)}'),
              style: const TextStyle(fontSize: 13),
            ),
          ),
      ],
    ],
  );

  TextSpan _rich(String s) {
    final parts = s.split('**');
    return TextSpan(
      children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i],
            style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null,
          ),
      ],
    );
  }
}
