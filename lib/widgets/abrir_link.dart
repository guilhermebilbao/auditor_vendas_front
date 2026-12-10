import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'estados.dart';

/// Abre [url] no navegador do aparelho. Se não abrir, avisa num snack.
Future<void> abrirLink(BuildContext context, String url) =>
    abrirUri(context, Uri.parse(url), erro: 'Não foi possível abrir $url');

/// Quem abre o endereço fora do app. Os testes trocam por um falso.
@visibleForTesting
Future<bool> Function(Uri uri) abridorDeLinks = (uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Abre [uri] fora do app (navegador, WhatsApp). Se não abrir, mostra [erro].
Future<bool> abrirUri(
  BuildContext context,
  Uri uri, {
  required String erro,
}) async {
  final abriu = await abridorDeLinks(uri).catchError((_) => false);
  if (!abriu && context.mounted) snack(context, erro);
  return abriu;
}
