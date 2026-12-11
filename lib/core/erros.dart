import 'api/api_exception.dart';
import 'config.dart';
import 'formatos.dart';

/// Mensagem ao usuário a partir do código da API (tabela da F07).
String mensagemDoErro(Object erro) {
  if (erro is! ApiException) return 'Erro inesperado no aplicativo.';
  final suporte = erro.requestId == null
      ? ''
      : ' Código de suporte: ${erro.requestId}.';

  switch (erro.codigo) {
    case ApiException.semConexao:
      return 'Sem conexão com o servidor.';
    case ApiException.tempoEsgotado:
      return 'O servidor demorou para responder.';
    case 'NAO_AUTENTICADO':
    case 'TOKEN_EXPIRADO':
      return 'Sua sessão expirou. Entre de novo.';
    case 'CREDENCIAIS_INVALIDAS':
      return 'E-mail ou senha incorretos.';
    case 'USUARIO_BLOQUEADO':
      final ate = DateTime.tryParse('${erro.detalhes['bloqueado_ate']}');
      return ate == null
          ? 'Muitas tentativas. Tente de novo em alguns minutos.'
          : 'Muitas tentativas. Tente de novo às ${formatarHora(ate)}.';
    case 'SEM_PERMISSAO':
      return 'Você não tem permissão para esta ação.';
    case 'LIMITE_EXCEDIDO':
      return 'Muitas solicitações em pouco tempo. Aguarde um minuto.';
    case 'REQUISICAO_INVALIDA':
    case 'CAMPO_OBRIGATORIO':
    case 'SENHA_FRACA':
    case 'JA_EXISTE':
      return erro.mensagem.isEmpty
          ? 'Confira os dados informados.'
          : erro.mensagem;
    case 'JSON_INVALIDO':
    case 'CURSOR_INVALIDO':
    case 'CORPO_MUITO_GRANDE':
      return 'Não foi possível processar a solicitação.';
    case 'TOKEN_SENHA_INVALIDO':
      return 'Este link expirou ou já foi usado.';
    case 'ROTA_NAO_ENCONTRADA':
    case 'METODO_NAO_PERMITIDO':
      return 'Erro no aplicativo.';
    case 'LEAD_NAO_ENCONTRADO':
      return 'Este lead não existe mais (pode ter sido excluído).';
    case 'LEAD_SEM_MENSAGENS':
      return 'Ainda não há mensagens para auditar.';
    case 'LEAD_PESSOAL':
      return 'Este é um contato pessoal do vendedor: a conversa não fica '
          'visível nem é analisada.';
    case 'PESSOAL_POR_ETIQUETA':
      return 'Marcado como pessoal pela etiqueta no WhatsApp do vendedor. Para '
          'desmarcar, ele precisa tirar a etiqueta lá.';
    case 'PESSOAL_POR_EQUIPE':
      return 'Este é o WhatsApp de alguém da equipe da loja. Para virar um '
          'contato comum, tire o telefone do perfil dessa pessoa.';
    case 'VENDEDOR_NAO_ENCONTRADO':
    case 'INSTANCIA_NAO_ENCONTRADA':
    case 'AUDITORIA_NAO_ENCONTRADA':
    case 'USUARIO_NAO_ENCONTRADO':
      return 'Registro não encontrado.';
    case 'VENDEDOR_INATIVO':
      return 'Reative o vendedor antes de conectar o WhatsApp.';
    case 'LIMITE_INSTANCIAS':
      final max = erro.detalhes['max_instancias'];
      return max == null
          ? 'A loja atingiu o limite de WhatsApps do plano. Remova um ou fale '
                'com o suporte.'
          : 'A loja atingiu o limite de $max WhatsApps. Remova um ou fale com '
                'o suporte.';
    case 'INSTANCIA_JA_ATIVA':
      return 'Este vendedor já tem um WhatsApp conectado ou pendente.';
    case 'INSTANCIA_JA_CONECTADA':
      return 'WhatsApp conectado!';
    case 'INSTANCIA_INDISPONIVEL':
      return 'Esta conexão foi removida ou deu erro. Crie uma nova.';
    case 'QRCODE_INDISPONIVEL':
      return 'Gerando QR code…';
    case 'EVOLUTION_INDISPONIVEL':
      return 'O serviço de WhatsApp não respondeu.';
    case 'IA_INDISPONIVEL':
      return 'A análise por IA está indisponível no momento.';
    case 'IA_RESPOSTA_INVALIDA':
      return 'A IA não conseguiu concluir a análise.';
    case 'IA_TIMEOUT':
      return 'A análise demorou demais.';
    case 'LOJA_INATIVA':
      return switch (erro.detalhes['estado']) {
        'suspensa' =>
          'A assinatura está suspensa: os dados estão disponíveis só para '
              'consulta.',
        'em_revisao' => 'Sua loja está em análise.',
        'trial_encerrado' when !vendaNoApp => 'O teste grátis terminou.',
        'trial_encerrado' =>
          'O teste grátis terminou. Conclua a assinatura para continuar.',
        _ when !vendaNoApp => 'A loja ainda não foi liberada.',
        _ => 'A loja ainda não foi liberada: falta confirmar o pagamento.',
      };
    case 'COTA_TRIAL_ESGOTADA':
      final limite = erro.detalhes['limite'];
      final quantas = limite == null || limite == 1
          ? '1 auditoria'
          : '$limite auditorias';
      return 'No teste grátis, dá para fazer $quantas por dia. A próxima fica '
          'liberada amanhã.';
    case 'LOJA_CANCELADA':
      return 'A assinatura desta loja foi cancelada.';
    case 'CADASTRO_INDISPONIVEL':
      return 'O cadastro pelo app não está disponível. Fale com o suporte.';
    case 'FIPE_INDISPONIVEL':
      return 'A consulta FIPE está fora do ar agora. Tente de novo em alguns '
          'minutos.';
    case 'AUDITORIA_SEM_PLANO':
      return 'Esta auditoria é antiga, sem Plano de ação. Refaça a auditoria '
          'para ouvir o resumo.';
    case 'FIPE_NAO_ENCONTRADO':
      return 'Veículo não encontrado na tabela FIPE.';
    case 'BANCO_INDISPONIVEL':
    case 'ERRO_INTERNO':
      return 'Erro no servidor.$suporte';
    default:
      return 'Erro inesperado (${erro.codigo}).$suporte';
  }
}

const _repetiveis = {
  ApiException.semConexao,
  ApiException.tempoEsgotado,
  'LIMITE_EXCEDIDO',
  'EVOLUTION_INDISPONIVEL',
  'IA_INDISPONIVEL',
  'IA_RESPOSTA_INVALIDA',
  'IA_TIMEOUT',
  'FIPE_INDISPONIVEL',
  'BANCO_INDISPONIVEL',
  'ERRO_INTERNO',
  ApiException.desconhecido,
};

/// Se a tela deve oferecer "Tentar de novo" para este erro.
bool podeTentarDeNovo(Object erro) =>
    erro is! ApiException || _repetiveis.contains(erro.codigo);
