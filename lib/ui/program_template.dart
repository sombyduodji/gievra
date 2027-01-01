import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;

import '../app_state.dart';
import '../exercises.dart' show exerciseLabel;
import '../l10n.dart';
import '../program.dart';
import '../temp_cleanup.dart';
import '../picker_guard.dart';

/// Ohjelmapohjan (.gmd) tallennus: nimi ja tekijä valinnaisia; maksimit ja aloituspäivä jäävät pois.
Future<void> exportTemplate(BuildContext context, Program p) async {
  final name = TextEditingController(text: p.displayTitle.split(' · ').first);
  final author = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true, // suuri teksti ja näppäimistö (yötesti 31.12.)
      title: Text(t('Tallenna ohjelmapohja')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(
              'Ohjelmapohja (.gmd) on tavallinen tekstitiedosto, jonka voi lähettää toiselle. Siinä ovat päivät, '
              'liikkeet, sarjat ja toistot, ei maksimeja, treenejä eikä aloituspäivää.',
            ),
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            inputFormatters: programNameLimit,
            decoration: InputDecoration(labelText: t('Ohjelman nimi')),
          ),
          TextField(
            controller: author,
            decoration: InputDecoration(labelText: t('Tekijä (vapaaehtoinen)')),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Tallenna'))),
      ],
    ),
  );
  if (ok != true) return;
  // Oletusnimi (tavoite käyttöliittymän kielellä) jätetään pois: vastaanottaja näkee sen omalla kielellään.
  final defaultName = p.displayTitle.split(' · ').first;
  final text = programToTemplate(p, name: name.text.trim() == defaultName ? null : name.text, author: author.text);
  final base = safeProgramName(name.text);
  final saved = await pickOnce(
    () => FilePicker.saveFile(
      dialogTitle: t('Tallenna ohjelmapohja'),
      fileName: '$base.$templateExtension',
      bytes: Uint8List.fromList(utf8.encode(text)),
    ),
  );
  if (saved != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Ohjelmapohja tallennettu.'))));
  }
}

/// Ohjelmapohjan enimmäiskoko: pohja on pieni tekstitiedosto.
const templateMaxBytes = 1000000;

/// Ohjelmapohjan tuonti tiedostosta tai (Androidilla) "Avaa sovelluksella" -toiminnosta saadusta tekstistä.
/// Palauttaa true, jos pohja otettiin käyttöön.
/// [activate] false: pohja tallennetaan vain ohjelmaluetteloon (☰ → Asetukset → Ohjelmat).
Future<bool> importTemplate(BuildContext context, {String? text, bool activate = true}) async {
  if (text == null) {
    holdPickedFiles();
    try {
      final files =
          (await pickOnce(() => FilePicker.pickFiles(dialogTitle: t('Valitse ohjelmapohja (.gmd)'))) ?? const []);
      if (files.isEmpty) return false;
      // Pohja on pieni tekstitiedosto: yli 1 Mt ei ole pohja (sama raja kuin avatuilla ja jaetuilla tiedostoilla).
      text = await files.first.xFile.length() > templateMaxBytes
          ? ''
          : utf8.decode(await files.first.xFile.readAsBytes(), allowMalformed: true);
    } finally {
      await releasePickedFiles();
    }
  }
  final p = looksLikeProgram(text) ? parseProgram(text) : null;
  if (!context.mounted) return false;
  if (p == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Tiedosto ei ole Gievran ohjelmapohja.'))));
    return false;
  }
  final meta = {
    for (final m in RegExp(r'^(name|author): (.+)$', multiLine: true).allMatches(text)) m[1]!: m[2]!.trim(),
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(meta['name'] ?? p.displayTitle),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (meta['author'] != null) Text(t('Tekijä: {0}', [meta['author']])),
          Text(p.kindTitle, style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
          // Käsin kirjoitettu pohja, jonka tavoitetta ei tunneta (esim. "goal: voima"): kerrotaan, ettei se ole virhe
          // mutta suositukset lasketaan yleiskunnon mukaan (testikierros 16.11.).
          if (!goals.containsKey(p.goal))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '⚠️ ${t('Tuntematon tavoite "{0}". Ohjelma toimii, mutta viikon kuorman suositukset lasketaan '
                'yleiskunnon mukaan. Tavoitteen voi vaihtaa tekemällä uuden ohjelman.', [p.goal])}',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          const SizedBox(height: 10),
          for (final d in p.plan) ...[
            Text(d.uiName, style: const TextStyle(fontWeight: FontWeight.w700)),
            for (final i in d.items)
              Text(
                '  ${exerciseLabel(i.exercise)}  ${switch (i.kind) {
                  'H' => t('raskas, viikon mukaan'),
                  'V' => t('volyymi, viikon mukaan'),
                  _ => '${i.sets} × ${i.lo == i.hi ? i.lo : '${i.lo}–${i.hi}'}',
                }}${(i.note ?? '').isEmpty ? '' : '\n      ${trNote(i.note!)}'}',
              ),
            const SizedBox(height: 6),
          ],
          // Ohjelman muistiinpanot ennen hyväksymistä: kaikki, mitä tiedosto tuo ohjelmaan, näkyy (käyttäjä 1.1.2027).
          if (p.notes.isNotEmpty) ...[
            Text(t('Muistiinpanot'), style: const TextStyle(fontWeight: FontWeight.w700)),
            for (final n in p.notes)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('•  ${tr(n)}', style: const TextStyle(fontSize: 13)),
              ),
            const SizedBox(height: 6),
          ],
          const SizedBox(height: 6),
          Text(
            !activate
                ? t('Pohja lisätään tallennettuihin ohjelmiin.')
                : settings.program == null
                ? t('Ohjelma otetaan käyttöön tänään.')
                : t('Nykyinen ohjelma korvataan tällä. Arvioidut maksimit säilyvät.'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
        // Tallennettuihin lisättäessä painike ei lupaa käyttöönottoa (testi 16.11.).
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(activate ? t('Ota käyttöön') : t('Lisää'))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  if (!activate) {
    final name = meta['name'] ?? p.displayTitle.split(' · ').first;
    if (!await confirmProgramOverwrite(context, name)) return false;
    await saveProgramAs(p, name);
    return true;
  }
  if (!await askSaveCurrent(context)) return false;
  // Omat maksimit säilyvät (pohjassa niitä ei ole).
  if (settings.program != null) p.maxes = {...settings.program!.maxes, ...p.maxes};
  await settings.setProgram(p);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Ohjelmapohja otettu käyttöön.'))));
  }
  return true;
}

/// Tallennetut ohjelmat treenikansion ohjelmat/-kansiossa (.gmd). Treenit eivät muutu ohjelmaa vaihdettaessa.
const savedProgramsDir = 'ohjelmat';

/// Ohjelman nimen enimmäispituus: tiedostonimi saa olla enintään 255 tavua (käyttäjä 1.1.2027).
const programNameMax = 80;

/// Nimikentän raja (näppäily ja liittäminen).
final programNameLimit = [LengthLimitingTextInputFormatter(programNameMax)];

/// Ohjelman nimi tiedostonimeksi ilman päätettä.
String safeProgramName(String s, {String empty = 'ohjelma'}) {
  // Kaikki kirjaimet säilyvät (testi 16.11.: saamen á, č, đ, ŋ, š, ŧ, ž katosivat tiedostonimestä).
  final n = s.trim().replaceAll(RegExp(r'[^\p{L}\p{N}_\- ]', unicode: true), '').trim();
  var short = n.characters.take(programNameMax).toString().trim();
  // Kirjoitusjärjestelmät, joissa merkki vie 3–4 tavua: raja myös tavuina (pääte ja väliaikainen tiedosto mahtuvat).
  while (utf8.encode(short).length > 230) {
    short = short.characters.skipLast(1).toString().trim();
  }
  return short.isEmpty ? empty : short;
}

/// Ennen ohjelman vaihtoa: tallennetaanko nykyinen myöhempää käyttöä varten? false = peruttiin.
Future<bool> askSaveCurrent(BuildContext context) async {
  final cur = settings.program;
  if (cur == null) return true;
  final name = TextEditingController(text: cur.displayTitle.split(' · ').first);
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true, // suuri teksti ja näppäimistö (yötesti 31.12.)
      title: Text(t('Tallennetaanko nykyinen ohjelma?')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(
              'Voit vaihtaa siihen myöhemmin takaisin: Ohjelma → Tallennetut ohjelmat. '
              'Treenisi säilyvät joka tapauksessa.',
            ),
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: name,
            inputFormatters: programNameLimit,
            decoration: InputDecoration(labelText: t('Ohjelman nimi')),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, 'cancel'), child: Text(t('Peruuta'))),
        TextButton(onPressed: () => Navigator.pop(ctx, 'skip'), child: Text(t('Älä tallenna'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: Text(t('Tallenna'))),
      ],
    ),
  );
  if (r == null || r == 'cancel') return false;
  if (r == 'save') {
    if (!context.mounted || !await confirmProgramOverwrite(context, name.text)) return false;
    await saveProgramAs(cur, name.text);
  }
  return true;
}

/// Tallennetun ohjelman tiedostopolku nimelle.
String savedProgramPath(String name) => '$savedProgramsDir/${safeProgramName(name)}.$templateExtension';

/// Tallentaa ohjelman nimellä (koko ohjelma maksimeineen ja aloituspäivineen, jotta viikot jatkuvat).
Future<void> saveProgramAs(Program p, String name) async {
  final md = programToMarkdown(p, name: name);
  await files.write(savedProgramPath(name), md);
}

/// Kysyy, ennen kuin samanniminen tallennettu ohjelma korvataan (käyttäjä 15.11.: kysy). [keep]: polku, jonka
/// saa korvata kysymättä (sama ohjelma, esim. nimen kirjainkoon muutos). false = ei tallenneta.
Future<bool> confirmProgramOverwrite(BuildContext context, String name, {String? keep}) async {
  final target = savedProgramPath(name);
  if (target.toLowerCase() == keep?.toLowerCase() || !await files.exists(target)) return true;
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t('Korvataanko ohjelma?')),
      content: Text(t('Nimellä ”{0}” on jo tallennettu ohjelma. Se korvataan tällä.', [name.trim()])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
        FilledButton(
          key: const ValueKey('overwriteProgram'),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(t('Korvaa')),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Tallennetut ohjelmat: (polku, nimi, ohjelma).
Future<List<(String, String, Program)>> savedPrograms() async {
  final out = <(String, String, Program)>[];
  for (final e in (await files.all()).entries) {
    if (!e.key.startsWith('$savedProgramsDir/') || !e.key.endsWith('.$templateExtension')) continue;
    final p = parseProgram(e.value);
    if (p == null) continue;
    final name =
        RegExp(r'^name: (.+)$', multiLine: true).firstMatch(e.value)?[1]?.trim() ??
        e.key.split('/').last.replaceAll('.$templateExtension', '');
    out.add((e.key, name, p));
  }
  out.sort((a, b) => a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));
  return out;
}

/// Vaihtaa tallennettuun ohjelmaan (kysyy ensin nykyisen tallennuksen).
Future<void> switchToSaved(BuildContext context, String path, Program p) async {
  if (!await askSaveCurrent(context)) return;
  await settings.setProgram(p);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Ohjelma vaihdettu. Treenisi säilyivät.'))));
  }
}
