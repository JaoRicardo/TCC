import '../regras/datas.dart';

/// Pagamento direto com a organização (PagamentoService::resumo no servidor).
class ResumoPagamento {
  const ResumoPagamento({
    required this.valor,
    this.situacao,
    this.precisaPagar = false,
    this.prazo,
    this.pagoEm,
    this.herdado = false,
  });

  final num valor;

  /// 'nao_pago', 'pago', 'perdeu_vaga'; null = não entra no pagamento.
  final String? situacao;

  /// Já chegou a hora de pagar (o prazo vale para esta inscrição).
  final bool precisaPagar;
  final DateTime? prazo;
  final DateTime? pagoEm;

  /// Entrou numa vaga já paga por quem saiu: não precisa pagar.
  final bool herdado;

  static ResumoPagamento? fromJson(dynamic json) {
    if (json is! Map) return null;
    return ResumoPagamento(
      valor: numeroDaApi(json['valor']),
      situacao: json['situacao'] as String?,
      precisaPagar: verdadeiro(json['precisaPagar']),
      prazo: dataDaApi(json['prazo']),
      pagoEm: dataDaApi(json['pagoEm']),
      herdado: verdadeiro(json['herdado']),
    );
  }
}

/// Uma inscrição da pessoa, como vem de `GET /me/inscricoes`.
class MinhaInscricao {
  const MinhaInscricao({
    required this.id,
    required this.tipo,
    required this.status,
    this.isPago = false,
    this.prazoFormulario,
    this.formularioEnviado = false,
    this.formularioPendente = false,
    this.temFormulario = false,
    this.perdeuPrazo = false,
    this.motivoOrganizacao,
    this.motivoEm,
    this.prazoCorrecao,
    this.perdeuPor,
    this.pagoEm,
    this.pagamento,
    this.naoSorteado = false,
    this.conjuge,
    this.euConfirmoOCasal = false,
    this.aguardandoConjuge = false,
    this.atividadeId,
    this.atividadeNome,
    this.atividadeTipo,
    this.atividadeCategoria,
  });

  final int id;

  /// 'Campista', 'Servo' ou 'Participante'.
  final String tipo;

  /// 'Inscrito', 'Sorteado', 'Indicado', 'Formulário Enviado', 'Suplente',
  /// 'Prazo Perdido', 'Correção pedida', 'Cancelada pela organização',
  /// 'Recusada', 'Retirado do sorteio', 'Desistência',
  /// 'Inscrição em andamento', 'Aguardando cônjuge', 'Casal não confirmado'.
  final String status;
  final bool isPago;
  final DateTime? prazoFormulario;
  final bool formularioEnviado;

  /// Está selecionado (ou com correção pedida) e falta enviar o formulário.
  final bool formularioPendente;

  /// A organização já montou o formulário desta inscrição.
  final bool temFormulario;
  final bool perdeuPrazo;

  /// Motivo da correção, do cancelamento ou da recusa, escrito pela organização.
  final String? motivoOrganizacao;
  final DateTime? motivoEm;
  final DateTime? prazoCorrecao;

  /// "Prazo Perdido": 'formulario' ou 'pagamento'.
  final String? perdeuPor;
  final DateTime? pagoEm;
  final ResumoPagamento? pagamento;

  /// Acampamento: continua "Inscrito" depois de o sorteio ser feito.
  final bool naoSorteado;

  /// Acampamento de Casais esperando o cônjuge: o nome dele…
  final String? conjuge;

  /// …e se é esta pessoa quem precisa confirmar.
  final bool euConfirmoOCasal;
  final bool aguardandoConjuge;

  final int? atividadeId;
  final String? atividadeNome;

  /// 'Acampamento' ou 'Evento'.
  final String? atividadeTipo;
  final String? atividadeCategoria;

  bool get servo => tipo == 'Servo';
  bool get evento => atividadeTipo == 'Evento';

  factory MinhaInscricao.fromJson(Map<String, dynamic> json) {
    final casal = json['casal'];
    final atividade = json['activity'];
    String? texto(dynamic v) => v is String && v.trim().isNotEmpty ? v : null;
    return MinhaInscricao(
      id: numeroDaApi(json['id']).toInt(),
      tipo: (json['tipo'] ?? '') as String,
      status: (json['status'] ?? '') as String,
      isPago: verdadeiro(json['isPago']),
      prazoFormulario: dataDaApi(json['prazoFormulario']),
      formularioEnviado: verdadeiro(json['formularioEnviado']),
      formularioPendente: verdadeiro(json['formularioPendente']),
      temFormulario: verdadeiro(json['temFormulario']),
      perdeuPrazo: verdadeiro(json['perdeuPrazo']),
      motivoOrganizacao: texto(json['motivoOrganizacao']),
      motivoEm: dataDaApi(json['motivoEm']),
      prazoCorrecao: dataDaApi(json['prazoCorrecao']),
      perdeuPor: json['perdeuPor'] as String?,
      pagoEm: dataDaApi(json['pagoEm']),
      pagamento: ResumoPagamento.fromJson(json['pagamento']),
      naoSorteado: verdadeiro(json['naoSorteado']),
      aguardandoConjuge: casal is Map,
      conjuge: casal is Map ? texto(casal['conjuge']) : null,
      euConfirmoOCasal: casal is Map && verdadeiro(casal['euConfirmo']),
      atividadeId: atividade is Map
          ? numeroDaApi(atividade['id']).toInt()
          : null,
      atividadeNome: atividade is Map ? texto(atividade['nome']) : null,
      atividadeTipo: atividade is Map ? texto(atividade['tipo']) : null,
      atividadeCategoria: atividade is Map
          ? texto(atividade['categoria'])
          : null,
    );
  }
}

/// Pode se inscrever nesta trilha? (`GET /activities/{id}/elegibilidade`)
class Elegibilidade {
  const Elegibilidade({required this.pode, this.codigo, this.mensagem});

  final bool pode;

  /// nunca_campista, nao_pode_servir, ja_campista, inscrito_em_outro, idade,
  /// nao_aceita_casados, so_casados, pre_requisito, fora_faixa_etaria,
  /// sem_nascimento…
  final String? codigo;
  final String? mensagem;

  factory Elegibilidade.fromJson(Map json) => Elegibilidade(
    pode: verdadeiro(json['pode']),
    codigo: json['codigo'] as String?,
    mensagem: json['mensagem'] as String?,
  );
}
