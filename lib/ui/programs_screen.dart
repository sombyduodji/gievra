import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../program.dart';
import 'choice_cards.dart';
import 'program_template.dart';
import 'widgets.dart';
import '../picker_guard.dart';
import 'landscape.dart';
import '../theme.dart';

/// ☰ → Asetukset → Ohjelmat: tallennetut ohjelmat (ohjelmat/*.gmd). Käyttöönotto, nimeäminen, vienti,
/// poisto ja tuonti. Treenit eivät muutu ohjelmaa vaihdettaessa.
class ProgramsScreen extends StatefulWidget {
  const ProgramsScreen({super.key});
  @override
  State<ProgramsScreen> createState() => _ProgramsScreenState();
}

class _ProgramsScreenState extends State<ProgramsScreen> {
  late Future<List<(String, String, Program)>> _list = savedPrograms();

  void _refresh() {
    if (mounted) setState(() => _list = savedPrograms());
  }

  // Ohjelma vaihtui muualta (esim. Avaa sovelluksella -pohja tämän näkymän päällä): Käytössä-rivi ja lista ajan
  // tasalle (testikierros 16.11.: vanha ohjelma näkyi, kunnes näkymä avattiin uudelleen).
  Program? _seen = settings.program;
  void _onSettings() {
    if (identical(settings.program, _seen)) return;
    _seen = settings.program;
    _refresh();
  }

  @override
  void initState() {
    super.initState();
    settings.addListener(_onSettings);
  }

  @override
  void dispose() {
    settings.removeListener(_onSettings);
    super.dispose();
  }

  Future<String?> _askName(String initial, String title) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          inputFormatters: programNameLimit,
          decoration: InputDecoration(labelText: t('Ohjelman nimi')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Peruuta'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(t('Tallenna'))),
        ],
      ),
    );
  }

  Future<void> _rename(String path, String name, Program p) async {
    final n = await _askName(name, t('Nimeä ohjelma'));
    if (n == null || n.isEmpty || n == name || !mounted) return;
    // Toisen ohjelman nimi: kysytään ennen korvaamista. Uusi kirjoitetaan ensin ja vanha poistetaan vasta sitten,
    // ettei epäonnistunut kirjoitus hävitä ohjelmaa.
    if (!await confirmProgramOverwrite(context, n, keep: path)) return;
    await saveProgramAs(p, n);
    // Vain kirjainkoko muuttui: Androidin jaettu tallennustila ei erota kirjainkokoa, joten uusi nimi kirjoitti
    // saman tiedoston päälle, eikä vanhaa saa poistaa (yötesti 16.11.: ohjelma katosi).
    if (savedProgramPath(n).toLowerCase() != path.toLowerCase()) await files.delete(path);
    _refresh();
  }

  Future<void> _export(String name, Program p) async {
    final text = programToTemplate(p, name: name);
    await pickOnce(
      () => FilePicker.saveFile(
        dialogTitle: t('Tallenna ohjelmapohja'),
        fileName: '$name.$templateExtension',
        bytes: Uint8List.fromList(utf8.encode(text)),
      ),
    );
  }

  Future<void> _delete(String path, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Poistetaanko "{0}"?', [name])),
        content: Text(t('Vain tallennettu ohjelma poistuu. Treenit säilyvät.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Poista'))),
        ],
      ),
    );
    if (ok != true) return;
    await files.delete(path);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cur = settings.program;
    final saveAs = cur == null
        ? null
        : TextButton(
            onPressed: () async {
              final n = await _askName(cur.displayTitle.split(' · ').first, t('Tallenna nimellä'));
              if (n == null || n.isEmpty || !context.mounted) return;
              if (!await confirmProgramOverwrite(context, n)) return;
              await saveProgramAs(cur, n);
              _refresh();
            },
            child: Text(t('Tallenna nimellä')),
          );
    return Scaffold(
      appBar: LandscapeBar(title: BarTitle(Text(t('Ohjelmat')))),
      body: FutureBuilder(
        future: _list,
        builder: (context, snap) {
          final list = snap.data ?? const <(String, String, Program)>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              SectionLabel(t('Käytössä')),
              CardGroup(
                children: [
                  ListTile(
                    leading: IconTile(Icons.check_circle_outline, greenText(context), size: 38),
                    title: WordFit(cur?.displayTitle ?? t('Treenaat vapaasti')),
                    // Painike omalla rivillään: vieressä se katkaisi ohjelman nimen keskeltä sanaa (30.12.).
                    subtitle: saveAs == null ? null : Align(alignment: AlignmentDirectional.centerStart, child: saveAs),
                  ),
                ],
              ),
              SectionLabel(t('Tallennetut ohjelmat')),
              if (list.isEmpty)
                EmptyCard(
                  Icons.event_note_outlined,
                  redText(context),
                  t('Ei vielä tallennettuja ohjelmia. Kun vaihdat ohjelmaa, sovellus tarjoutuu tallentamaan nykyisen.'),
                ),
              for (final (path, name, p) in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: IconTile(Icons.event_note_outlined, redText(context), size: 38),
                    title: WordFit(name),
                    subtitle: WordFit(p.kindTitle, style: const TextStyle(fontSize: 12)),
                    onTap: () async {
                      await switchToSaved(context, path, p);
                      _refresh();
                    },
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) => switch (v) {
                        'use' => switchToSaved(context, path, p).then((_) => _refresh()),
                        'rename' => _rename(path, name, p),
                        'export' => _export(name, p),
                        _ => _delete(path, name),
                      },
                      itemBuilder: (_) => [
                        menuRow(context, 'use', Icons.check_circle_outline, t('Ota käyttöön')),
                        menuRow(context, 'rename', Icons.edit_outlined, t('Nimeä')),
                        menuRow(context, 'export', Icons.file_upload_outlined, t('Vie pohjaksi (.gmd)')),
                        menuRow(context, 'delete', Icons.delete_outline, t('Poista'), danger: true),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  if (await importTemplate(context, activate: false)) _refresh();
                },
                icon: const Icon(Icons.file_open_outlined),
                label: Text(t('Tuo ohjelmapohja (.gmd)')),
              ),
              const SizedBox(height: 8),
              Text(
                t('Ohjelmat tallentuvat treenikansion ohjelmat-kansioon .gmd-tiedostoina.'),
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          );
        },
      ),
    );
  }
}
