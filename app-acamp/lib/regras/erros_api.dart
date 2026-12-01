/// Erro devolvido pela API, com o campo do formulário quando ela diz qual.
class ErroDeCampo {
  const ErroDeCampo(this.mensagem, [this.campo]);

  final String mensagem;

  /// Nome do campo na API (ex.: 'cpf', 'email'), ou null se o erro é geral.
  final String? campo;
}

/// Lê o erro de validação da API: `{"errors": {"cpf": {"unique": "CPF já
/// cadastrado"}}}` vira o primeiro campo e a primeira mensagem dele. Sem
/// `errors`, usa `error`/`message`, ou [padrao].
/// Todos os erros de validação, um por campo (a primeira mensagem de cada):
/// `{"errors": {"address.cep": {"tamanho": "O CEP tem 8 números."}}}` vira
/// `{'address.cep': 'O CEP tem 8 números.'}`.
Map<String, String> errosPorCampo(Map<String, dynamic> corpo) {
  final erros = corpo['errors'];
  if (erros is! Map) return {};
  final resultado = <String, String>{};
  for (final MapEntry(key: campo, value: regras) in erros.entries) {
    final mensagem = switch (regras) {
      Map() when regras.isNotEmpty => regras.values.first?.toString(),
      List() when regras.isNotEmpty => regras.first?.toString(),
      String() => regras,
      _ => null,
    };
    if (mensagem != null && mensagem.isNotEmpty) {
      resultado[campo.toString()] = mensagem;
    }
  }
  return resultado;
}

ErroDeCampo erroDaResposta(Map<String, dynamic> corpo, String padrao) {
  final erros = corpo['errors'];
  if (erros is Map && erros.isNotEmpty) {
    final campo = erros.keys.first.toString();
    final regras = erros[campo];
    String? mensagem;
    if (regras is Map && regras.isNotEmpty) {
      mensagem = regras.values.first?.toString();
    } else if (regras is List && regras.isNotEmpty) {
      mensagem = regras.first?.toString();
    } else if (regras is String) {
      mensagem = regras;
    }
    if (mensagem != null && mensagem.isNotEmpty) {
      return ErroDeCampo(
        mensagem.endsWith('.') ? mensagem : '$mensagem.',
        campo,
      );
    }
  }
  final geral = corpo['error'] ?? corpo['message'];
  if (geral is String && geral.isNotEmpty) return ErroDeCampo(geral);
  return ErroDeCampo(padrao);
}
