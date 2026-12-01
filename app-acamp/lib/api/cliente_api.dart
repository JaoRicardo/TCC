import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Resposta da API já com o JSON lido.
class RespostaApi {
  RespostaApi(this.status, this.corpo, {this.ilegivel = false});

  final int status;

  /// JSON da resposta (Map ou List), ou null se não veio JSON.
  final dynamic corpo;

  /// Veio um texto que não é JSON (ex.: a resposta chegou cortada).
  final bool ilegivel;

  bool get ok => status >= 200 && status < 300;

  /// O corpo como Map (a maioria das respostas da API é um objeto).
  Map<String, dynamic> get mapa =>
      corpo is Map<String, dynamic> ? corpo as Map<String, dynamic> : {};

  /// Mensagem de erro que a API mandou (`error` ou `message`), ou [padrao].
  String erro(String padrao) {
    final mensagem = mapa['error'] ?? mapa['message'];
    return mensagem is String && mensagem.isNotEmpty ? mensagem : padrao;
  }
}

/// Não deu para falar com o servidor (sem rede, backend desligado, demorou demais).
class SemConexao implements Exception {
  const SemConexao();

  static const mensagem =
      'Não foi possível falar com o servidor. Verifique a conexão e tente de novo.';

  @override
  String toString() => mensagem;
}

/// Fala com a API do sistema (a mesma do site).
///
/// - Põe o token de acesso (`Authorization: Bearer ...`) em todo pedido.
/// - O token de acesso vale 1 hora. Quando a API responde 401, o cliente
///   renova o token com o refresh token (`POST /auth/refresh`) e repete o
///   pedido, sem a pessoa perceber. Se nem isso der certo, a sessão acabou.
/// - Guarda os tokens no aparelho (shared_preferences) para a pessoa
///   continuar logada quando abrir o app de novo.
class ClienteApi {
  static const _chaveToken = 'token';
  static const _chaveRefresh = 'refresh_token';
  static const _tempoLimite = Duration(seconds: 20);

  String? _token;
  String? _refreshToken;

  /// Pedido de renovação em andamento (vários pedidos podem receber 401 ao
  /// mesmo tempo; só um renova).
  Future<bool>? _renovando;

  /// Chamado quando a sessão acaba (401 mesmo depois de tentar renovar).
  void Function()? aoPerderSessao;

  /// Chamado quando o servidor exige que a pessoa crie a própria senha
  /// (entrou com a senha provisória gerada pela organização).
  void Function()? aoExigirNovaSenha;

  bool get temToken => _token != null;

  Future<void> carregarTokens() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_chaveToken);
    _refreshToken = prefs.getString(_chaveRefresh);
  }

  Future<void> guardarTokens(String token, String? refreshToken) async {
    _token = token;
    _refreshToken = refreshToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveToken, token);
    if (refreshToken != null) {
      await prefs.setString(_chaveRefresh, refreshToken);
    } else {
      await prefs.remove(_chaveRefresh);
    }
  }

  Future<void> apagarTokens() async {
    _token = null;
    _refreshToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chaveToken);
    await prefs.remove(_chaveRefresh);
  }

  // ─── Pedidos ─────────────────────────────────────────────────────────

  Future<RespostaApi> get(String rota) =>
      _enviar(() => _pedidoJson('GET', rota));

  Future<RespostaApi> post(String rota, [Object? corpo]) =>
      _enviar(() => _pedidoJson('POST', rota, corpo));

  Future<RespostaApi> patch(String rota, [Object? corpo]) =>
      _enviar(() => _pedidoJson('PATCH', rota, corpo));

  Future<RespostaApi> delete(String rota, [Object? corpo]) =>
      _enviar(() => _pedidoJson('DELETE', rota, corpo));

  /// Envia um arquivo (multipart), ex.: o documento de uma pergunta de arquivo.
  Future<RespostaApi> enviarArquivo(
    String rota, {
    required String campo,
    required String caminho,
    Map<String, String> outrosCampos = const {},
  }) {
    return _enviar(() async {
      final pedido = http.MultipartRequest('POST', Uri.parse('$apiBase$rota'));
      pedido.fields.addAll(outrosCampos);
      pedido.files.add(await http.MultipartFile.fromPath(campo, caminho));
      return pedido;
    });
  }

  http.Request _pedidoJson(String metodo, String rota, [Object? corpo]) {
    final pedido = http.Request(metodo, Uri.parse('$apiBase$rota'));
    if (corpo != null) {
      pedido.headers['Content-Type'] = 'application/json';
      pedido.body = jsonEncode(corpo);
    }
    return pedido;
  }

  /// [montar] cria o pedido de novo a cada tentativa (um pedido http só pode
  /// ser enviado uma vez, e depois de renovar o token ele é repetido).
  Future<RespostaApi> _enviar(
    FutureOr<http.BaseRequest> Function() montar, {
    bool podeRenovar = true,
    bool podeRepetir = true,
  }) async {
    final pedido = await montar();
    final tokenUsado = _token;
    pedido.headers['Accept'] = 'application/json';
    if (tokenUsado != null) {
      pedido.headers['Authorization'] = 'Bearer $tokenUsado';
    }

    final resposta = await _transmitir(pedido);

    // O servidor de desenvolvimento (php -S) fecha a conexão logo depois de
    // responder e, pela rede do emulador, o fim da resposta às vezes se
    // perde. Um GET só lê dados: repetir uma vez é seguro.
    if (resposta.ilegivel && pedido.method == 'GET' && podeRepetir) {
      return _enviar(montar, podeRenovar: podeRenovar, podeRepetir: false);
    }

    if (resposta.status == 401 && tokenUsado != null) {
      if (podeRenovar && await _renovarToken()) {
        return _enviar(montar, podeRenovar: false, podeRepetir: podeRepetir);
      }
      await apagarTokens();
      aoPerderSessao?.call();
    }

    if (resposta.status == 403 && resposta.mapa['trocar_senha'] == true) {
      aoExigirNovaSenha?.call();
    }

    return resposta;
  }

  Future<RespostaApi> _transmitir(http.BaseRequest pedido) async {
    try {
      final enviado = await pedido.send().timeout(_tempoLimite);
      final texto = utf8.decode(await enviado.stream.toBytes());
      try {
        return RespostaApi(
          enviado.statusCode,
          texto.isEmpty ? null : jsonDecode(texto),
        );
      } on FormatException {
        return RespostaApi(enviado.statusCode, null, ilegivel: true);
      }
    } on SocketException {
      throw const SemConexao();
    } on TimeoutException {
      throw const SemConexao();
    } on http.ClientException {
      throw const SemConexao();
    }
  }

  Future<bool> _renovarToken() {
    return _renovando ??= _pedirNovoToken().whenComplete(
      () => _renovando = null,
    );
  }

  Future<bool> _pedirNovoToken() async {
    final refresh = _refreshToken;
    if (refresh == null) return false;
    try {
      final resposta = await _transmitir(
        _pedidoJson('POST', '/auth/refresh', {'refresh_token': refresh})
          ..headers['Accept'] = 'application/json',
      );
      final novo = resposta.mapa['access_token'];
      if (!resposta.ok || novo is! String) return false;
      await guardarTokens(novo, resposta.mapa['refresh_token'] as String?);
      return true;
    } on SemConexao {
      return false;
    }
  }
}

/// O único cliente do app (todas as telas e serviços usam este).
final api = ClienteApi();
