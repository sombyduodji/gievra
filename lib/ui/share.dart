import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../theme.dart';
import '../models.dart';
import '../share_text.dart';
import '../l10n.dart';
import 'landscape.dart';
import 'share_card.dart';
import 'widgets.dart' show ScrollSafeArea, WordFit;
import '../picker_guard.dart';

/// Jaa treeni: kuvana, yhteenveto tekstinä tai .md-tiedostona.
Future<void> shareWorkout(BuildContext context, Workout w) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => ScrollSafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: IconTile(Icons.image_outlined, blueText(ctx), size: 38),
            title: WordFit(t('Jaa kuvana')),
            subtitle: WordFit(t('Siisti kuva treenistä (WhatsApp ym.)')),
            onTap: () => Navigator.pop(ctx, 'image'),
          ),
          ListTile(
            leading: IconTile(Icons.chat_outlined, greenText(ctx), size: 38),
            title: WordFit(t('Jaa yhteenveto')),
            subtitle: WordFit(t('Liikkeet, parhaat sarjat, ennätykset ja fiilis tekstinä')),
            onTap: () => Navigator.pop(ctx, 'text'),
          ),
          ListTile(
            leading: IconTile(Icons.description_outlined, yellowText(ctx), size: 38),
            title: WordFit(t('Jaa .md-tiedosto')),
            subtitle: WordFit(t('Koko treeni tiedostona (aukeaa muistiinpanosovelluksissa)')),
            onTap: () => Navigator.pop(ctx, 'file'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice == 'image') {
    final name = '${isoDate(w.date)}${w.session > 1 ? '-${w.session}' : ''}.png';
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ShareCardScreen(card: WorkoutShareCard(w), fileName: name),
      ),
    );
    return;
  }
  if (choice == 'text') {
    await pickOnce(
      () => SharePlus.instance.share(
        ShareParams(
          text: shareText(w),
          subject: '${w.activity != null ? sportName(w.activity!) : trName(w.title)} ${isoDate(w.date)}',
        ),
      ),
    );
    return;
  }
  final dir = await getTemporaryDirectory();
  final name = '${isoDate(w.date)}${w.session > 1 ? '-${w.session}' : ''}.md';
  final f = File(p.join(dir.path, name));
  await f.writeAsString(workoutToMarkdown(w));
  await pickOnce(
    () => SharePlus.instance.share(
      ShareParams(
        files: [XFile(f.path, mimeType: 'text/markdown')],
        subject: name,
      ),
    ),
  );
}
