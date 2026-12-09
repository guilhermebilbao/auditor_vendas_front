import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'estados.dart';

/// Abre [url] no navegador do aparelho. Se não abrir, avisa num snack.
Future<void> abrirLink(BuildContext context, String url) async {
  final abriu = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!abriu && context.mounted) snack(context, 'Não foi possível abrir $url');
}
