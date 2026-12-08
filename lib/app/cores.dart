import 'package:flutter/material.dart';

/// Tokens de cor da EmplaKey, nos temas escuro e claro.
///
/// Regra da marca: o laranja ([marca]) só aparece em elementos interativos e
/// no medidor, nunca como alerta. Alertas usam [atencao] (âmbar) e [critico]
/// (vermelho claro). A cor do cliente não entra na interface: a identidade da
/// loja fica no logo e no nome.
///
/// Uso: `CoresEmplaKey.de(context).marca`.
@immutable
class CoresEmplaKey extends ThemeExtension<CoresEmplaKey> {
  const CoresEmplaKey({
    required this.fundo,
    required this.superficie,
    required this.superficieElevada,
    required this.superficieNavegacao,
    required this.borda,
    required this.bordaControle,
    required this.divisoria,
    required this.textoPrincipal,
    required this.textoApoio,
    required this.textoSuave,
    required this.textoTenue,
    required this.marca,
    required this.marcaTexto,
    required this.sobreMarca,
    required this.marcaFundo,
    required this.atencao,
    required this.atencaoFundo,
    required this.atencaoSuperficie,
    required this.atencaoBorda,
    required this.critico,
    required this.criticoFundo,
    required this.trilhoMedidor,
    required this.ponteiroMedidor,
  });

  final Color fundo;
  final Color superficie;

  /// Cabeçalho de grupo de lista e avatar sem logo.
  final Color superficieElevada;
  final Color superficieNavegacao;
  final Color borda;

  /// Borda de chips e segmentos não selecionados.
  final Color bordaControle;
  final Color divisoria;
  final Color textoPrincipal;
  final Color textoApoio;
  final Color textoSuave;
  final Color textoTenue;

  /// Laranja EmplaKey para preenchimentos (fundo de botão, filtro
  /// selecionado, arco do medidor). Texto sobre ele usa [sobreMarca].
  final Color marca;

  /// Laranja para texto, ícone e borda sobre [superficie]. No escuro é o
  /// próprio [marca]; no claro, um tom mais fechado, porque o #FF8C00 sobre
  /// branco não chega a 3:1.
  final Color marcaTexto;
  final Color sobreMarca;

  /// Fundo do item ativo da barra inferior.
  final Color marcaFundo;
  final Color atencao;
  final Color atencaoFundo;
  final Color atencaoSuperficie;
  final Color atencaoBorda;
  final Color critico;
  final Color criticoFundo;
  final Color trilhoMedidor;
  final Color ponteiroMedidor;

  static const escuro = CoresEmplaKey(
    fundo: Color(0xFF0F1216),
    superficie: Color(0xFF171B21),
    superficieElevada: Color(0xFF1B2028),
    superficieNavegacao: Color(0xFF1A1F27),
    borda: Color(0xFF262C35),
    bordaControle: Color(0xFF2E3540),
    divisoria: Color(0xFF222831),
    textoPrincipal: Color(0xFFEEF1F5),
    textoApoio: Color(0xFFC9CFD6),
    textoSuave: Color(0xFF9AA3AE),
    textoTenue: Color(0xFF7D8691),
    marca: Color(0xFFFF8C00),
    marcaTexto: Color(0xFFFF8C00),
    sobreMarca: Color(0xFF1A1106),
    marcaFundo: Color(0xFF2A1E0C),
    atencao: Color(0xFFF5C24B),
    atencaoFundo: Color(0xFF3A2E10),
    atencaoSuperficie: Color(0xFF1C1810),
    atencaoBorda: Color(0xFF4A3A1A),
    critico: Color(0xFFFF8A8A),
    criticoFundo: Color(0xFF3A1518),
    trilhoMedidor: Color(0xFF2A303A),
    ponteiroMedidor: Color(0xFFFFFFFF),
  );

  /// Derivado do escuro, com contraste de pelo menos 4,5:1 nos textos.
  static const claro = CoresEmplaKey(
    fundo: Color(0xFFF4F6F8),
    superficie: Color(0xFFFFFFFF),
    superficieElevada: Color(0xFFF1F3F6),
    superficieNavegacao: Color(0xFFFFFFFF),
    borda: Color(0xFFE2E6EB),
    bordaControle: Color(0xFFD3D9E0),
    divisoria: Color(0xFFEBEEF2),
    textoPrincipal: Color(0xFF141A22),
    textoApoio: Color(0xFF3B4450),
    textoSuave: Color(0xFF5C6573),
    textoTenue: Color(0xFF646D79),
    marca: Color(0xFFFF8C00),
    marcaTexto: Color(0xFFA65200),
    sobreMarca: Color(0xFF1A1106),
    marcaFundo: Color(0xFFFFEBD2),
    atencao: Color(0xFF8A5A00),
    atencaoFundo: Color(0xFFFFF3D1),
    atencaoSuperficie: Color(0xFFFFF8E8),
    atencaoBorda: Color(0xFFF0D9A0),
    critico: Color(0xFFB3261E),
    criticoFundo: Color(0xFFFDE8E8),
    trilhoMedidor: Color(0xFFE2E6EB),
    // Marinho do logo EmplaKey.
    ponteiroMedidor: Color(0xFF0E2140),
  );

  static CoresEmplaKey de(BuildContext context) =>
      Theme.of(context).extension<CoresEmplaKey>() ??
      (Theme.of(context).brightness == Brightness.dark ? escuro : claro);

  @override
  CoresEmplaKey copyWith() => this;

  @override
  CoresEmplaKey lerp(CoresEmplaKey? outro, double t) {
    if (outro == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return CoresEmplaKey(
      fundo: l(fundo, outro.fundo),
      superficie: l(superficie, outro.superficie),
      superficieElevada: l(superficieElevada, outro.superficieElevada),
      superficieNavegacao: l(superficieNavegacao, outro.superficieNavegacao),
      borda: l(borda, outro.borda),
      bordaControle: l(bordaControle, outro.bordaControle),
      divisoria: l(divisoria, outro.divisoria),
      textoPrincipal: l(textoPrincipal, outro.textoPrincipal),
      textoApoio: l(textoApoio, outro.textoApoio),
      textoSuave: l(textoSuave, outro.textoSuave),
      textoTenue: l(textoTenue, outro.textoTenue),
      marca: l(marca, outro.marca),
      marcaTexto: l(marcaTexto, outro.marcaTexto),
      sobreMarca: l(sobreMarca, outro.sobreMarca),
      marcaFundo: l(marcaFundo, outro.marcaFundo),
      atencao: l(atencao, outro.atencao),
      atencaoFundo: l(atencaoFundo, outro.atencaoFundo),
      atencaoSuperficie: l(atencaoSuperficie, outro.atencaoSuperficie),
      atencaoBorda: l(atencaoBorda, outro.atencaoBorda),
      critico: l(critico, outro.critico),
      criticoFundo: l(criticoFundo, outro.criticoFundo),
      trilhoMedidor: l(trilhoMedidor, outro.trilhoMedidor),
      ponteiroMedidor: l(ponteiroMedidor, outro.ponteiroMedidor),
    );
  }
}

/// Raios e espaçamentos do Painel (spec do redesenho, seção 3).
abstract final class Medidas {
  static const margemTela = 20.0;
  static const espacoBlocos = 18.0;
  static const espacoGrade = 12.0;
  static const raioCartaoGrande = 18.0;
  static const raioCartao = 16.0;
  static const raioControle = 12.0;
  static const alvoToque = 44.0;
}
