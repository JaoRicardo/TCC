import '../regras/datas.dart';
import '../regras/fase_atividade.dart';

/// Um acampamento ou evento, como vem de `GET /activities` e
/// `GET /activities/{id}` (os dois mandam os mesmos campos).
class Atividade {
  Atividade({
    required this.id,
    required this.acampamento,
    required this.nome,
    required this.datas,
    this.local,
    this.imagem,
    this.categoria,
    this.soCasais = false,
    this.publicoAlvo,
    this.criadaEm,
    this.idadeMinima,
    this.idadeMaxima,
    this.sobre,
    this.vagasTotais = 0,
    this.vagasHomem = 0,
    this.vagasMulher = 0,
    this.vagasCasal = 0,
    this.taxaParticipante = 0,
    this.taxaServo = 0,
    this.prazoPagamentoParticipante,
    this.prazoPagamentoServo,
    this.inicioSorteioServo,
    this.prazoFormularioCampista,
    this.prazoFormularioServo,
    this.temFormulario = false,
    this.inscricaoSemFim = false,
    this.edital,
    this.editalTamanho,
    this.termo,
    this.termoTamanho,
  });

  final int id;

  /// true = acampamento; false = evento.
  final bool acampamento;
  final String nome;
  final String? local;

  /// Caminho da capa na API (/uploads/...), ou null.
  final String? imagem;

  /// Nome da categoria do acampamento (Juvenil, Casais…), ou null.
  final String? categoria;

  /// A categoria só tem vagas de casal (regra da categoria).
  final bool soCasais;

  /// Público do evento sem categoria ("Todos", "Jovens"…).
  final String? publicoAlvo;
  final DateTime? criadaEm;
  final int? idadeMinima;
  final int? idadeMaxima;

  /// "Sobre o evento/acampamento": texto livre da organização.
  final String? sobre;

  /// Datas usadas pelas regras de fase e de inscrição.
  final DatasDaAtividade datas;

  final int vagasTotais;
  final int vagasHomem;
  final int vagasMulher;
  final int vagasCasal;
  final num taxaParticipante;
  final num taxaServo;
  final DateTime? prazoPagamentoParticipante;
  final DateTime? prazoPagamentoServo;
  final DateTime? inicioSorteioServo;
  final DateTime? prazoFormularioCampista;
  final DateTime? prazoFormularioServo;

  /// Evento com formulário: a vaga só fica garantida quando a pessoa envia.
  final bool temFormulario;

  /// A organização não cadastrou o fim das inscrições (no evento, valem até
  /// ele começar; no acampamento, ainda não abriram).
  final bool inscricaoSemFim;

  /// Edital e termo de autorização (acampamento), caminhos na API.
  final String? edital;
  final num? editalTamanho;
  final String? termo;
  final num? termoTamanho;

  bool get evento => !acampamento;
  DateTime? get inicio => datas.inicio;
  DateTime? get fim => datas.fim;

  /// "Público" do cartão: a categoria, ou o público do evento.
  String? get publico {
    if (categoria != null && categoria!.isNotEmpty) return categoria;
    final p = publicoAlvo;
    if (p == null || p.isEmpty) return null;
    return p == 'Geral' ? 'Todos' : p;
  }

  factory Atividade.fromJson(Map<String, dynamic> json) {
    final categoria = json['categoria'];
    int? inteiro(dynamic v) => v == null ? null : numeroDaApi(v).toInt();
    String? texto(dynamic v) => v is String && v.trim().isNotEmpty ? v : null;
    return Atividade(
      id: inteiro(json['id'])!,
      acampamento: json['tipo'] == 'Acampamento',
      nome: (json['nome'] ?? '') as String,
      datas: datasDaAtividade(json),
      local: texto(json['local']),
      imagem: texto(json['imagem']),
      categoria: categoria is Map ? texto(categoria['nome']) : null,
      soCasais: categoria is Map && verdadeiro(categoria['soCasais']),
      publicoAlvo: texto(json['targetAudience']) ?? texto(json['publicoAlvo']),
      criadaEm: dataDaApi(json['criadoEm']),
      idadeMinima: inteiro(json['idadeMinima']),
      idadeMaxima: inteiro(json['idadeMaxima']),
      sobre: texto(json['sobre']),
      vagasTotais: inteiro(json['vagasTotais']) ?? 0,
      vagasHomem: inteiro(json['vagasSorteioHomem']) ?? 0,
      vagasMulher: inteiro(json['vagasSorteioMulher']) ?? 0,
      vagasCasal: inteiro(json['vagasSorteioCasal']) ?? 0,
      taxaParticipante: numeroDaApi(json['taxaParticipante']),
      taxaServo: numeroDaApi(json['taxaServo']),
      prazoPagamentoParticipante: dataDaApi(json['prazoPagamentoParticipante']),
      prazoPagamentoServo: dataDaApi(json['prazoPagamentoServo']),
      inicioSorteioServo: dataDaApi(json['inicioSorteioServo']),
      prazoFormularioCampista: dataDaApi(json['prazoFormularioCampista']),
      prazoFormularioServo: dataDaApi(json['prazoFormularioServo']),
      temFormulario: json['formularioId'] != null,
      inscricaoSemFim: dataDaApi(json['fimInscricoes']) == null,
      edital: texto(json['editalEvento']),
      editalTamanho: json['editalTamanho'] == null
          ? null
          : numeroDaApi(json['editalTamanho']),
      termo: texto(json['termoAutorizacao']),
      termoTamanho: json['termoTamanho'] == null
          ? null
          : numeroDaApi(json['termoTamanho']),
    );
  }
}
