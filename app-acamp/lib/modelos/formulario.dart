import '../regras/datas.dart';

/// Arquivo guardado numa pergunta do tipo "arquivo" (só os dados; o arquivo
/// em si só abre no painel da organização).
class ArquivoEnviado {
  const ArquivoEnviado({
    required this.id,
    required this.nome,
    required this.pdf,
    required this.tamanho,
    this.enviadoEm,
  });

  final int id;
  final String nome;
  final bool pdf;

  /// Em bytes.
  final num tamanho;
  final DateTime? enviadoEm;

  static ArquivoEnviado? fromJson(dynamic json) {
    if (json is! Map) return null;
    return ArquivoEnviado(
      id: numeroDaApi(json['id']).toInt(),
      nome: (json['nome'] ?? '') as String,
      pdf: json['tipo'] == 'pdf',
      tamanho: numeroDaApi(json['tamanho']),
      enviadoEm: dataDaApi(json['enviado_em']),
    );
  }
}

class Opcao {
  const Opcao(this.id, this.texto);

  final int id;
  final String texto;
}

/// Uma pergunta do formulário.
class Pergunta {
  const Pergunta({
    required this.id,
    required this.texto,
    required this.tipo,
    required this.obrigatoria,
    this.sensivel = false,
    this.dependeDaOpcao,
    this.opcoes = const [],
    this.resposta,
    this.arquivo,
  });

  final int id;
  final String texto;

  /// 'texto_curto', 'texto', 'numero', 'data', 'sim_nao', 'unica_escolha',
  /// 'multipla_escolha', 'lista_suspensa', 'arquivo'.
  final String tipo;
  final bool obrigatoria;

  /// Dado sensível da LGPD (saúde, religião…): o envio pede autorização.
  final bool sensivel;

  /// Pergunta condicional: só aparece quando esta opção (de outra pergunta)
  /// está marcada.
  final int? dependeDaOpcao;
  final List<Opcao> opcoes;

  /// Escolha: id da opção (múltipla: JSON de ids). Arquivo: id do arquivo.
  final String? resposta;
  final ArquivoEnviado? arquivo;

  bool get ehEscolha => const {
    'sim_nao',
    'unica_escolha',
    'multipla_escolha',
    'lista_suspensa',
  }.contains(tipo);

  factory Pergunta.fromJson(Map<String, dynamic> json) => Pergunta(
    id: numeroDaApi(json['id']).toInt(),
    texto: (json['text'] ?? '') as String,
    tipo: (json['type'] ?? 'texto_curto') as String,
    obrigatoria: verdadeiro(json['isRequired']),
    sensivel: verdadeiro(json['isSensitive']),
    dependeDaOpcao: json['dependsOnOptionId'] == null
        ? null
        : numeroDaApi(json['dependsOnOptionId']).toInt(),
    opcoes: [
      for (final o in (json['options'] as List? ?? []))
        if (o is Map) Opcao(numeroDaApi(o['id']).toInt(), '${o['text']}'),
    ],
    resposta: json['answer']?.toString(),
    arquivo: ArquivoEnviado.fromJson(json['arquivo']),
  );
}

class Secao {
  const Secao(this.id, this.titulo, this.perguntas);

  final int id;
  final String titulo;
  final List<Pergunta> perguntas;
}

/// Os dados do cadastro, mostrados na primeira etapa ("Seus dados").
class Perfil {
  const Perfil({
    required this.nome,
    required this.cpf,
    this.telefone,
    this.email,
    this.nascimento,
    this.sexo,
    this.estadoCivil,
    this.cidade,
  });

  final String nome;
  final String cpf;
  final String? telefone;
  final String? email;
  final DateTime? nascimento;
  final String? sexo;
  final String? estadoCivil;
  final String? cidade;
}

/// Correção pedida pela organização (reabre o formulário até o prazo dela).
class Correcao {
  const Correcao({
    required this.motivo,
    this.pedidaEm,
    this.perguntas = const {},
    this.prazo,
  });

  final String motivo;
  final DateTime? pedidaEm;

  /// Perguntas que a organização marcou para corrigir.
  final Set<int> perguntas;
  final DateTime? prazo;
}

class PagamentoDoFormulario {
  const PagamentoDoFormulario({
    required this.necessario,
    required this.valor,
    required this.pago,
    required this.ehSuplente,
    required this.prazoVencido,
    this.prazo,
  });

  final bool necessario;
  final num valor;
  final bool pago;
  final bool ehSuplente;
  final bool prazoVencido;
  final DateTime? prazo;
}

/// `GET /inscricoes/{id}/formulario`.
class Formulario {
  const Formulario({
    required this.status,
    required this.ehEvento,
    required this.disponivel,
    required this.montado,
    required this.editavel,
    required this.respondido,
    required this.perfil,
    required this.secoes,
    this.atividadeId,
    this.atividadeNome,
    this.local,
    this.inicio,
    this.fim,
    this.peloResponsavel = false,
    this.motivoIndisponivel,
    this.enviadoEm,
    this.consentimentoEm,
    this.prazo,
    this.prazoVencido = false,
    this.correcao,
    this.pagamento,
  });

  final String status;

  /// Evento: o formulário faz parte da inscrição, que só conclui no envio.
  final bool ehEvento;

  /// Existe formulário para esta pessoa ver (tem vaga e há perguntas).
  final bool disponivel;

  /// A organização já cadastrou as perguntas.
  final bool montado;

  /// Ainda dá para responder ou alterar (prazo aberto).
  final bool editavel;
  final bool respondido;
  final Perfil perfil;
  final List<Secao> secoes;
  final int? atividadeId;
  final String? atividadeNome;
  final String? local;
  final DateTime? inicio;
  final DateTime? fim;

  /// Regra da categoria (Mirim): o responsável preenche, na conta da criança.
  final bool peloResponsavel;

  /// Por que não dá para responder agora (texto pronto do servidor).
  final String? motivoIndisponivel;
  final DateTime? enviadoEm;

  /// Quando autorizou o uso das respostas sensíveis (LGPD); null = ainda não.
  final DateTime? consentimentoEm;
  final DateTime? prazo;
  final bool prazoVencido;
  final Correcao? correcao;
  final PagamentoDoFormulario? pagamento;

  List<Pergunta> get todasAsPerguntas => [
    for (final s in secoes) ...s.perguntas,
  ];

  factory Formulario.fromJson(Map<String, dynamic> json) {
    final atividade = json['atividade'];
    final perfil = json['perfil'] is Map ? json['perfil'] as Map : const {};
    final endereco = perfil['endereco'];
    final prazo = json['prazo'];
    final correcao = json['correcao'];
    final pagamento = json['pagamento'];
    String? texto(dynamic v) => v is String && v.trim().isNotEmpty ? v : null;
    return Formulario(
      status: (json['status'] ?? '') as String,
      ehEvento: verdadeiro(json['eh_evento']),
      disponivel: verdadeiro(json['formulario_disponivel']),
      montado: verdadeiro(json['formulario_montado']),
      editavel: verdadeiro(json['editavel']),
      respondido: verdadeiro(json['respondido']),
      atividadeId: atividade is Map
          ? numeroDaApi(atividade['id']).toInt()
          : null,
      atividadeNome: atividade is Map ? texto(atividade['nome']) : null,
      local: atividade is Map ? texto(atividade['local']) : null,
      inicio: atividade is Map ? dataDaApi(atividade['inicio']) : null,
      fim: atividade is Map ? dataDaApi(atividade['fim']) : null,
      peloResponsavel:
          atividade is Map &&
          verdadeiro(atividade['preenchidoPeloResponsavel']),
      motivoIndisponivel: texto(json['motivo_indisponivel']),
      enviadoEm: dataDaApi(json['enviado_em']),
      consentimentoEm: dataDaApi(json['consentimento_em']),
      prazo: prazo is Map ? dataDaApi(prazo['limite']) : null,
      prazoVencido: prazo is Map && verdadeiro(prazo['vencido']),
      perfil: Perfil(
        nome: '${perfil['nome'] ?? ''}',
        cpf: '${perfil['cpf'] ?? ''}',
        telefone: texto(perfil['telefone']),
        email: texto(perfil['email']),
        nascimento: dataDaApi(perfil['data_nascimento']),
        sexo: texto(perfil['sexo']),
        estadoCivil: texto(perfil['estado_civil']),
        cidade: endereco is Map ? texto(endereco['cidade']) : null,
      ),
      correcao: correcao is Map
          ? Correcao(
              motivo: '${correcao['motivo'] ?? ''}',
              pedidaEm: dataDaApi(correcao['pedida_em']),
              perguntas: {
                for (final p in (correcao['perguntas'] as List? ?? []))
                  numeroDaApi(p).toInt(),
              },
              prazo: dataDaApi(correcao['prazo']),
            )
          : null,
      pagamento: pagamento is Map
          ? PagamentoDoFormulario(
              necessario: verdadeiro(pagamento['necessario']),
              valor: numeroDaApi(pagamento['valor']),
              pago: verdadeiro(pagamento['pago']),
              ehSuplente: verdadeiro(pagamento['eh_suplente']),
              prazoVencido: verdadeiro(pagamento['prazo_vencido']),
              prazo: dataDaApi(pagamento['prazo']),
            )
          : null,
      secoes: [
        for (final s in (json['sections'] as List? ?? []))
          if (s is Map)
            Secao(numeroDaApi(s['id']).toInt(), '${s['title'] ?? ''}', [
              for (final q in (s['questions'] as List? ?? []))
                if (q is Map<String, dynamic>) Pergunta.fromJson(q),
            ]),
      ],
    );
  }
}
