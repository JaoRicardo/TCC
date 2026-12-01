import 'package:flutter/foundation.dart';

import '../api/cliente_api.dart';
import '../modelos/inscricao.dart';
import '../regras/detalhes_atividade.dart';
import 'atividade_servico.dart';

/// Resultado de "Confirmar inscrição": o status novo, ou o erro.
class ResultadoInscricao {
  const ResultadoInscricao({this.status, this.erro});

  final String? status;
  final String? erro;

  bool get ok => erro == null;
}

/// Pedidos sobre as inscrições da pessoa logada.
class InscricaoServico {
  /// Sobe toda vez que uma inscrição muda (nova inscrição, resposta do
  /// casal…). O Início e Minhas inscrições ficam vivos nas abas: eles
  /// "escutam" este número e recarregam.
  static final mudou = ValueNotifier<int>(0);

  /// `GET /me/inscricoes` — todas as inscrições da pessoa.
  static Future<List<MinhaInscricao>> minhas() async {
    final RespostaApi resposta;
    try {
      resposta = await api.get('/me/inscricoes');
    } on SemConexao {
      throw const ErroAoCarregar(SemConexao.mensagem);
    }
    final lista = resposta.mapa['data'];
    if (!resposta.ok || lista is! List) {
      throw ErroAoCarregar(
        resposta.erro('Não foi possível carregar suas inscrições.'),
      );
    }
    return [
      for (final item in lista)
        if (item is Map<String, dynamic>) MinhaInscricao.fromJson(item),
    ];
  }

  /// `GET /activities/{id}/elegibilidade` — se pode se inscrever em cada
  /// trilha. null se não deu para saber (o servidor confere de novo ao inscrever).
  static Future<Map<Trilha, Elegibilidade>?> elegibilidade(int id) async {
    try {
      final resposta = await api.get('/activities/$id/elegibilidade');
      final dados = resposta.mapa['data'];
      if (!resposta.ok || dados is! Map) return null;
      return {
        for (final t in Trilha.values)
          if (dados[t.name] is Map) t: Elegibilidade.fromJson(dados[t.name]),
      };
    } on SemConexao {
      return null;
    }
  }

  /// `POST /activities/{id}/inscricoes`. [cpfConjuge] só para casados e no
  /// acampamento de Casais; [cidade]/[cep] só quando o cadastro ainda não tem.
  static Future<ResultadoInscricao> inscrever(
    int id,
    Trilha trilha, {
    String? cpfConjuge,
    String? cidade,
    String? cep,
  }) async {
    final RespostaApi resposta;
    try {
      resposta = await api.post('/activities/$id/inscricoes', {
        'tipo': switch (trilha) {
          Trilha.campista => 'Campista',
          Trilha.servo => 'Servo',
          Trilha.participante => 'Participante',
        },
        if (cpfConjuge != null) 'spouse_cpf': cpfConjuge,
        if (cidade != null) 'city': cidade,
        if (cep != null) 'cep': cep,
      });
    } on SemConexao {
      return const ResultadoInscricao(
        erro:
            'Falha de comunicação com o servidor. '
            'Verifique a internet e tente de novo.',
      );
    }
    if (!resposta.ok) {
      return ResultadoInscricao(
        erro: resposta.erro('Tente de novo em instantes.'),
      );
    }
    mudou.value++;
    final dados = resposta.mapa['data'];
    return ResultadoInscricao(
      status: dados is Map ? dados['status'] as String? : null,
    );
  }
}
