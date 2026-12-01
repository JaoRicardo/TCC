import '../api/cliente_api.dart';
import '../modelos/usuario.dart';
import '../regras/erros_api.dart';
import '../regras/perfil.dart';

class EstadoCivil {
  const EstadoCivil(this.id, this.titulo);

  final int id;
  final String titulo;
}

/// O que voltou do `PATCH /users/me`: o cadastro salvo, ou as inscrições
/// que sairiam do sorteio (falta a pessoa confirmar), ou os erros.
class ResultadoDoSalvar {
  const ResultadoDoSalvar({
    this.usuario,
    this.retiradas = 0,
    this.saidaDoSorteio,
    this.erro,
    this.erros = const {},
  });

  /// Salvou: o cadastro como ficou.
  final Usuario? usuario;

  /// Quantas inscrições saíram do sorteio ao salvar.
  final int retiradas;

  /// Com os dados novos a pessoa sai do sorteio destas inscrições: nada foi
  /// gravado, a tela pergunta e reenvia confirmando.
  final List<InscricaoAfetada>? saidaDoSorteio;
  final String? erro;

  /// Erro por campo, com a chave da API ('email', 'address.cep'...).
  final Map<String, String> erros;
}

/// Pedidos sobre a conta da pessoa (cadastro, senha).
class UsuarioServico {
  /// `PATCH /users/me`. Com [confirmarSaidaDoSorteio], grava mesmo que a
  /// pessoa saia de algum sorteio (ela já viu quais e confirmou).
  static Future<ResultadoDoSalvar> salvarCadastro(
    DadosDoCadastro dados, {
    bool confirmarSaidaDoSorteio = false,
  }) async {
    final resposta = await api.patch('/users/me', {
      ...dados.paraEnviar(),
      if (confirmarSaidaDoSorteio) 'confirmar_saida_do_sorteio': true,
    });
    final usuario = resposta.mapa['user'];
    if (resposta.ok && usuario is Map<String, dynamic>) {
      return ResultadoDoSalvar(
        usuario: Usuario.fromJson(usuario),
        retiradas: (resposta.mapa['retiradas'] as num?)?.toInt() ?? 0,
      );
    }
    final sorteio = resposta.mapa['sorteio'];
    if (resposta.status == 409 &&
        resposta.mapa['confirmar_sorteio'] == true &&
        sorteio is Map &&
        sorteio['afetadas'] is List) {
      return ResultadoDoSalvar(
        saidaDoSorteio: [
          for (final a in sorteio['afetadas'] as List)
            if (a is Map<String, dynamic>) InscricaoAfetada.fromJson(a),
        ],
      );
    }
    return ResultadoDoSalvar(
      erro: resposta.erro('Não foi possível salvar o cadastro.'),
      erros: errosPorCampo(resposta.mapa),
    );
  }

  /// `GET /marital-statuses` — as opções do campo "Estado civil".
  static Future<List<EstadoCivil>> estadosCivis() async {
    final resposta = await api.get('/marital-statuses');
    if (!resposta.ok) return [];
    final lista = resposta.corpo is List
        ? resposta.corpo
        : resposta.mapa['data'];
    if (lista is! List) return [];
    return [
      for (final item in lista)
        if (item is Map)
          EstadoCivil(item['id'] as int, item['title'] as String),
    ];
  }

  /// `POST /users/me/senha`. Com a senha provisória, [senhaAtual] vai vazia.
  /// Devolve o erro, ou null se trocou.
  static Future<String?> trocarSenha(
    String senhaAtual,
    String novaSenha,
  ) async {
    final resposta = await api.post('/users/me/senha', {
      'senha_atual': senhaAtual,
      'nova_senha': novaSenha,
    });
    if (resposta.ok) return null;
    return resposta.erro('Não foi possível trocar a senha.');
  }
}
