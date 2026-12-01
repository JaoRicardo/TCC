import '../api/cliente_api.dart';
import '../modelos/atividade.dart';

/// Não deu para carregar (a tela mostra a mensagem e o "Tentar de novo").
class ErroAoCarregar implements Exception {
  const ErroAoCarregar(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// Pedidos sobre acampamentos e eventos (públicos: o visitante também vê).
class AtividadeServico {
  /// `GET /activities` — todas as atividades publicadas.
  static Future<List<Atividade>> listar() async {
    final resposta = await _pedir('/activities');
    final lista = resposta.mapa['data'];
    if (!resposta.ok || lista is! List) {
      throw ErroAoCarregar(
        resposta.erro('Não foi possível carregar as atividades.'),
      );
    }
    return [
      for (final item in lista)
        if (item is Map<String, dynamic>) Atividade.fromJson(item),
    ];
  }

  /// `GET /activities/{id}` — os detalhes de uma atividade.
  static Future<Atividade> buscar(int id) async {
    final resposta = await _pedir('/activities/$id');
    final dados = resposta.mapa['data'];
    if (!resposta.ok || dados is! Map<String, dynamic>) {
      throw ErroAoCarregar(
        resposta.status == 404
            ? 'Esta atividade não existe ou não está mais disponível.'
            : resposta.erro(
                'Não foi possível carregar os detalhes desta atividade.',
              ),
      );
    }
    return Atividade.fromJson(dados);
  }

  static Future<RespostaApi> _pedir(String rota) async {
    try {
      return await api.get(rota);
    } on SemConexao {
      throw const ErroAoCarregar(SemConexao.mensagem);
    }
  }
}
