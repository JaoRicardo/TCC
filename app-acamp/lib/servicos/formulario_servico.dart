import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/cliente_api.dart';
import '../modelos/formulario.dart';
import '../regras/formulario.dart';
import 'atividade_servico.dart';
import 'inscricao_servico.dart';

/// Resultado de um envio (respostas ou arquivo): deu certo, ou o erro.
class ResultadoDoEnvio<T> {
  const ResultadoDoEnvio({this.dado, this.erro, this.semConexao = false});

  final T? dado;
  final String? erro;

  /// Falhou por conexão: dá para tentar de novo com o mesmo conteúdo.
  final bool semConexao;

  bool get ok => erro == null && !semConexao;
}

/// O rascunho guardado no aparelho (as respostas e a etapa em que parou).
class Rascunho {
  const Rascunho(this.respostas, this.etapa, this.salvoEm);

  final Respostas respostas;
  final int etapa;
  final DateTime salvoEm;
}

/// Pedidos do formulário de uma inscrição.
class FormularioServico {
  /// `GET /inscricoes/{id}/formulario`.
  static Future<Formulario> buscar(int inscricaoId) async {
    final RespostaApi resposta;
    try {
      resposta = await api.get('/inscricoes/$inscricaoId/formulario');
    } on SemConexao {
      throw const ErroAoCarregar(
        'Não foi possível carregar o formulário. Verifique sua conexão.',
      );
    }
    final dados = resposta.mapa['data'];
    if (!resposta.ok || dados is! Map<String, dynamic>) {
      throw ErroAoCarregar(
        resposta.erro('Não foi possível carregar o formulário.'),
      );
    }
    return Formulario.fromJson(dados);
  }

  /// `POST /inscricoes/{id}/formulario`. O dado é true quando era o reenvio
  /// de uma correção pedida pela organização.
  static Future<ResultadoDoEnvio<bool>> enviar(
    int inscricaoId,
    List<Map<String, dynamic>> respostas, {
    bool consentimentoDadosSensiveis = false,
  }) async {
    final RespostaApi resposta;
    try {
      resposta = await api.post('/inscricoes/$inscricaoId/formulario', {
        'answers': respostas,
        // Autorização das respostas sensíveis (LGPD, art. 11).
        'consentimento_dados_sensiveis': consentimentoDadosSensiveis,
      });
    } on SemConexao {
      return const ResultadoDoEnvio(semConexao: true);
    }
    if (!resposta.ok) {
      return ResultadoDoEnvio(
        erro: resposta.erro('Erro ao salvar o formulário.'),
      );
    }
    InscricaoServico.mudou.value++;
    return ResultadoDoEnvio(dado: resposta.mapa['correcao_enviada'] == true);
  }

  /// `POST /inscricoes/{id}/arquivo`: o arquivo sobe na hora em que é
  /// escolhido; a resposta da pergunta guarda o id que o servidor devolveu.
  static Future<ResultadoDoEnvio<ArquivoEnviado>> enviarArquivo(
    int inscricaoId,
    int perguntaId,
    String caminho,
  ) async {
    final RespostaApi resposta;
    try {
      resposta = await api.enviarArquivo(
        '/inscricoes/$inscricaoId/arquivo',
        campo: 'arquivo',
        caminho: caminho,
        outrosCampos: {'question_id': '$perguntaId'},
      );
    } on SemConexao {
      return const ResultadoDoEnvio(semConexao: true);
    }
    final arquivo = ArquivoEnviado.fromJson(resposta.mapa['data']);
    if (resposta.ok && arquivo != null) return ResultadoDoEnvio(dado: arquivo);
    if (resposta.status == 413) {
      return const ResultadoDoEnvio(
        erro: 'O arquivo é grande demais. Envie uma foto ou PDF de até 5 MB.',
      );
    }
    return ResultadoDoEnvio(
      erro: resposta.erro('Não foi possível enviar o arquivo. Tente de novo.'),
    );
  }

  // ─── Rascunho no aparelho ──────────────────────────────────────────────

  static String _chave(int usuarioId, int inscricaoId) =>
      'rascunho-formulario:$usuarioId:$inscricaoId';

  static Future<Rascunho?> lerRascunho(int usuarioId, int inscricaoId) async {
    final prefs = await SharedPreferences.getInstance();
    final bruto = prefs.getString(_chave(usuarioId, inscricaoId));
    if (bruto == null) return null;
    try {
      final json = jsonDecode(bruto) as Map<String, dynamic>;
      return Rascunho(
        {
          for (final e in (json['respostas'] as Map).entries)
            int.parse('${e.key}'): '${e.value}',
        },
        json['etapa'] as int,
        DateTime.parse(json['salvoEm'] as String),
      );
    } catch (_) {
      return null; // rascunho estragado: começa do servidor
    }
  }

  static Future<void> guardarRascunho(
    int usuarioId,
    int inscricaoId,
    Respostas respostas,
    int etapa,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _chave(usuarioId, inscricaoId),
      jsonEncode({
        'respostas': {for (final e in respostas.entries) '${e.key}': e.value},
        'etapa': etapa,
        'salvoEm': DateTime.now().toIso8601String(),
      }),
    );
  }

  static Future<void> apagarRascunho(int usuarioId, int inscricaoId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chave(usuarioId, inscricaoId));
  }
}
