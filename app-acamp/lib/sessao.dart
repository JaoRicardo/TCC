import 'package:flutter/foundation.dart';

import 'api/cliente_api.dart';
import 'modelos/usuario.dart';
import 'regras/erros_api.dart';

/// Quem está usando o app: um visitante (sem login) ou uma pessoa logada.
///
/// É um ChangeNotifier: quando a pessoa entra, sai ou o cadastro muda, as
/// telas que dependem dela se redesenham (e o roteador refaz os redirecionamentos).
class Sessao extends ChangeNotifier {
  Usuario? _usuario;
  bool _carregando = true;

  Usuario? get usuario => _usuario;
  bool get logado => _usuario != null;

  /// Ainda conferindo o login guardado no aparelho (abertura do app).
  bool get carregando => _carregando;

  /// Entrou com a senha provisória: só pode criar a própria senha.
  bool get precisaCriarSenha => _usuario?.trocarSenha ?? false;

  /// Abre o app: se havia login guardado, carrega o cadastro da pessoa.
  Future<void> iniciar() async {
    api.aoPerderSessao = _perdeuSessao;
    api.aoExigirNovaSenha = () => recarregarUsuario();
    await api.carregarTokens();
    if (api.temToken) await recarregarUsuario();
    _carregando = false;
    notifyListeners();
  }

  /// Busca o cadastro completo (`GET /users/me`). Sem conexão, a pessoa fica
  /// como visitante nesta abertura, mas o login guardado continua valendo.
  Future<void> recarregarUsuario() async {
    try {
      final resposta = await api.get('/users/me');
      final dados = resposta.mapa['user'];
      if (resposta.ok && dados is Map<String, dynamic>) {
        _usuario = Usuario.fromJson(dados);
        notifyListeners();
      }
    } on SemConexao {
      // Mantém o que já tinha.
    }
  }

  /// O cadastro que o `PATCH /users/me` devolveu (Perfil): o nome e os dados
  /// das próximas inscrições já saem atualizados, sem outro pedido.
  void usarCadastro(Usuario usuario) {
    _usuario = usuario;
    notifyListeners();
  }

  /// `POST /auth/login`. Devolve a mensagem de erro, ou null se entrou.
  Future<String?> entrar(String cpf, String senha) async {
    final RespostaApi resposta;
    try {
      resposta = await api.post('/auth/login', {'cpf': cpf, 'password': senha});
    } on SemConexao {
      return SemConexao.mensagem;
    }
    final token = resposta.mapa['access_token'];
    if (!resposta.ok || token is! String) {
      return resposta.erro('Não foi possível entrar. Confira o CPF e a senha.');
    }
    await _comecarSessao(resposta);
    return null;
  }

  /// `POST /users` (criar conta). A API já devolve os tokens, então a pessoa
  /// entra direto. Devolve o erro (com o campo, quando a API diz qual), ou null.
  Future<ErroDeCampo?> cadastrar(Map<String, dynamic> dados) async {
    final RespostaApi resposta;
    try {
      resposta = await api.post('/users', dados);
    } on SemConexao {
      return const ErroDeCampo(SemConexao.mensagem);
    }
    if (!resposta.ok || resposta.mapa['access_token'] is! String) {
      return erroDaResposta(resposta.mapa, 'Não foi possível criar a conta.');
    }
    await _comecarSessao(resposta);
    return null;
  }

  Future<void> _comecarSessao(RespostaApi resposta) async {
    await api.guardarTokens(
      resposta.mapa['access_token'] as String,
      resposta.mapa['refresh_token'] as String?,
    );
    final dados = resposta.mapa['user'];
    if (dados is Map<String, dynamic>) _usuario = Usuario.fromJson(dados);
    // O login devolve o usuário resumido; o perfil completo (estado civil,
    // cidade) vem de /users/me.
    await recarregarUsuario();
    notifyListeners();
  }

  /// Sai da conta (`POST /auth/logout` invalida o refresh token no servidor).
  Future<void> sair() async {
    try {
      await api.post('/auth/logout');
    } on SemConexao {
      // Sai do aparelho mesmo assim.
    }
    await api.apagarTokens();
    _usuario = null;
    notifyListeners();
  }

  void _perdeuSessao() {
    if (_usuario == null) return;
    _usuario = null;
    notifyListeners();
  }
}
