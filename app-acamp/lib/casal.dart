import 'package:flutter/foundation.dart';

import 'api/cliente_api.dart';
import 'regras/datas.dart';
import 'servicos/inscricao_servico.dart';

/// Inscrição do casal (acampamento de Casais) que espera esta pessoa confirmar.
class CasalPendente {
  const CasalPendente({
    required this.id,
    required this.conjuge,
    required this.atividade,
    this.inicio,
    this.fim,
    this.estadoCivilAtual,
    this.estadoCivilNovo,
    this.precisaEndereco = false,
  });

  final int id;

  /// Quem fez a inscrição dos dois.
  final String conjuge;
  final String atividade;
  final DateTime? inicio;
  final DateTime? fim;

  /// Ao confirmar, o estado civil muda de [estadoCivilAtual] para
  /// [estadoCivilNovo] (null = não muda).
  final String? estadoCivilAtual;
  final String? estadoCivilNovo;

  /// Sem cidade e CEP no cadastro: a janela pede.
  final bool precisaEndereco;
}

/// O cônjuge disse que não estava ciente: a inscrição feita por esta pessoa
/// foi cancelada.
class CasalRecusa {
  const CasalRecusa({required this.id, this.conjuge, required this.atividade});

  final int id;
  final String? conjuge;
  final String atividade;
}

/// Resposta do cônjuge (`POST /inscricoes/{id}/casal`).
class RespostaDoCasal {
  const RespostaDoCasal({
    this.erro,
    this.errosDeCampo = const {},
    this.estadoCivil,
  });

  final String? erro;

  /// 'city' / 'cep' → mensagem.
  final Map<String, String> errosDeCampo;

  /// O estado civil novo no cadastro (quando mudou).
  final String? estadoCivil;

  bool get ok => erro == null && errosDeCampo.isEmpty;
}

/// As pendências do casal da pessoa logada (`GET /me/casal`). A janela do
/// casal (componentes/janela_casal.dart) fica aberta por cima de qualquer
/// tela enquanto houver uma, e não dá para deixar para depois (decisão do
/// usuário em 2026-11-26).
class CasalControle extends ChangeNotifier {
  List<CasalPendente> pendentes = [];
  List<CasalRecusa> recusas = [];

  /// Sobe a cada resposta: as telas que mostram a inscrição recarregam.
  int respostas = 0;

  /// Busca as pendências. Sem login (ou sem conexão), não há nada para mostrar.
  Future<void> carregar() async {
    try {
      final resposta = await api.get('/me/casal');
      final dados = resposta.mapa['data'];
      if (!resposta.ok || dados is! Map) return;
      pendentes = [
        for (final p in (dados['pendentes'] as List? ?? []))
          if (p is Map)
            CasalPendente(
              id: numeroDaApi(p['id']).toInt(),
              conjuge: (p['conjuge'] ?? '') as String,
              atividade: (p['atividade']?['nome'] ?? '') as String,
              inicio: dataDaApi(p['atividade']?['inicio']),
              fim: dataDaApi(p['atividade']?['fim']),
              estadoCivilAtual: p['estadoCivil'] is Map
                  ? p['estadoCivil']['atual'] as String?
                  : null,
              estadoCivilNovo: p['estadoCivil'] is Map
                  ? p['estadoCivil']['novo'] as String?
                  : null,
              precisaEndereco: verdadeiro(p['precisaEndereco']),
            ),
      ];
      recusas = [
        for (final r in (dados['recusas'] as List? ?? []))
          if (r is Map)
            CasalRecusa(
              id: numeroDaApi(r['id']).toInt(),
              conjuge: r['conjuge'] as String?,
              atividade: (r['atividade']?['nome'] ?? '') as String,
            ),
      ];
      notifyListeners();
    } on SemConexao {
      // Tenta de novo na próxima vez.
    }
  }

  /// Sem login: esquece as pendências da pessoa anterior.
  void limpar() {
    if (pendentes.isEmpty && recusas.isEmpty) return;
    pendentes = [];
    recusas = [];
    notifyListeners();
  }

  /// "Sim, estou ciente" ou "Não estou ciente".
  Future<RespostaDoCasal> responder(
    int id, {
    required bool confirmar,
    String? cidade,
    String? cep,
  }) async {
    final RespostaApi resposta;
    try {
      resposta = await api.post('/inscricoes/$id/casal', {
        'resposta': confirmar ? 'confirmar' : 'recusar',
        if (cidade != null) 'city': cidade,
        if (cep != null) 'cep': cep,
      });
    } on SemConexao {
      return const RespostaDoCasal(erro: SemConexao.mensagem);
    }
    if (!resposta.ok) {
      final erros = resposta.mapa['errors'];
      return RespostaDoCasal(
        erro: resposta.erro('Não foi possível responder agora. Tente de novo.'),
        errosDeCampo: erros is Map
            ? {for (final e in erros.entries) '${e.key}': '${e.value}'}
            : const {},
      );
    }
    respostas++;
    InscricaoServico.mudou.value++;
    await carregar();
    final dados = resposta.mapa['data'];
    return RespostaDoCasal(
      estadoCivil: dados is Map ? dados['estadoCivil'] as String? : null,
    );
  }

  /// "Entendi" no aviso de recusa.
  Future<void> recusaVista(int id) async {
    recusas = recusas.where((r) => r.id != id).toList();
    notifyListeners();
    try {
      await api.post('/inscricoes/$id/casal/visto');
    } on SemConexao {
      // O aviso volta na próxima vez; sem problema.
    }
  }
}
