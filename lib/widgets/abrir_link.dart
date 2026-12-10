import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'estados.dart';

/// Abre [url] no navegador do aparelho. Se não abrir, avisa num snack.
Future<void> abrirLink(BuildContext context, String url) =>
    abrirUri(context, Uri.parse(url), erro: 'Não foi possível abrir $url');

/// Abre [uri] fora do app (navegador, WhatsApp). Se não abrir, mostra [erro].
Future<bool> abrirUri(
  BuildContext context,
  Uri uri, {
  required String erro,
}) async {
  final abriu = await launchUrl(
    uri,
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!abriu && context.mounted) snack(context, erro);
  return abriu;
}
