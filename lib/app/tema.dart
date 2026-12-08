import 'package:flutter/material.dart';

import 'cores.dart';

/// Tema do app com a paleta EmplaKey (ver [CoresEmplaKey]).
///
/// O `primary` do Material é o laranja da marca: botões, filtros, campos em
/// foco e item ativo saem nele. No claro, o `primary` é o laranja fechado
/// ([CoresEmplaKey.marcaTexto]), porque o Material também o usa como cor de
/// texto (TextButton, links) e o #FF8C00 sobre branco ficaria ilegível.
ThemeData tema(Brightness brilho) {
  final escuro = brilho == Brightness.dark;
  final c = escuro ? CoresEmplaKey.escuro : CoresEmplaKey.claro;
  final cores = ColorScheme.fromSeed(seedColor: c.marca, brightness: brilho)
      .copyWith(
        primary: escuro ? c.marca : c.marcaTexto,
        onPrimary: escuro ? c.sobreMarca : Colors.white,
        primaryContainer: c.marcaFundo,
        onPrimaryContainer: escuro ? c.marca : const Color(0xFF5C2E00),
        // Chip selecionado e botão tonal: laranja com texto escuro, nos dois
        // temas (branco sobre o #FF8C00 não chega a 3:1).
        secondaryContainer: c.marca,
        onSecondaryContainer: c.sobreMarca,
        surface: c.fundo,
        onSurface: c.textoPrincipal,
        onSurfaceVariant: c.textoSuave,
        surfaceContainerLowest: c.superficie,
        surfaceContainerLow: c.superficie,
        surfaceContainer: c.superficieNavegacao,
        surfaceContainerHigh: c.superficieElevada,
        surfaceContainerHighest: escuro
            ? const Color(0xFF252B34)
            : const Color(0xFFE6EAEE),
        outline: escuro ? const Color(0xFF59616C) : const Color(0xFF8A929C),
        outlineVariant: c.borda,
        error: c.critico,
        errorContainer: c.criticoFundo,
        onErrorContainer: c.critico,
      );

  return ThemeData(
    colorScheme: cores,
    useMaterial3: true,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: c.fundo,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.fundo,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: c.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Medidas.raioCartao),
        side: BorderSide(color: c.borda),
      ),
    ),
    dividerTheme: DividerThemeData(color: c.divisoria),
    // Filtro selecionado: fundo da marca. O texto vem do
    // onSecondaryContainer (escuro).
    chipTheme: ChipThemeData(
      selectedColor: c.marca,
      backgroundColor: Colors.transparent,
      side: WidgetStateBorderSide.resolveWith(
        (estados) => estados.contains(WidgetState.selected)
            ? BorderSide(color: c.marca)
            : BorderSide(color: c.bordaControle),
      ),
      checkmarkColor: c.sobreMarca,
      iconTheme: IconThemeData(color: c.textoPrincipal, size: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Medidas.raioControle),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (estados) => estados.contains(WidgetState.selected) ? c.marca : null,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (estados) => estados.contains(WidgetState.selected)
              ? c.sobreMarca
              : c.textoPrincipal,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: c.bordaControle)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Medidas.raioControle),
        ),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    // Alvos de toque com pelo menos 48px (F07, item 7).
    materialTapTargetSize: MaterialTapTargetSize.padded,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Largura a partir da qual a tela usa o layout de desktop (F07, item 6).
const larguraDesktop = 1024.0;

bool ehDesktop(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= larguraDesktop;
