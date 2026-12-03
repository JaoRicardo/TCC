// Regras da tela Perfil (Meu cadastro). Mesmas de
// front-acamp/src/routes/dashboard/perfil/+page.svelte; o servidor repete as
// conferências (UsersController::atualizarMe).

import '../modelos/usuario.dart';
import 'mascaras.dart';

/// O que a pessoa pode mudar no próprio cadastro. CPF (é o login) e data de
/// nascimento (decide a categoria) só a organização corrige.
class DadosDoCadastro {
  const DadosDoCadastro({
    this.nome = '',
    this.sexo,
    this.estadoCivilId,
    this.telefone = '',
    this.email = '',
    this.cep = '',
    this.cidade = '',
  });

  final String nome;

  /// 'M' ou 'F'
  final String? sexo;
  final int? estadoCivilId;

  /// Com máscara, como aparece no campo.
  final String telefone;
  final String email;

  /// Com máscara (00000-000).
  final String cep;
  final String cidade;

  /// Os dados como vieram do servidor, já com as máscaras dos campos.
  factory DadosDoCadastro.doUsuario(Usuario u) => DadosDoCadastro(
    nome: u.nome,
    sexo: u.sexo,
    estadoCivilId: u.estadoCivilId,
    telefone: mascaraTelefone(u.telefone ?? ''),
    email: u.email ?? '',
    cep: mascaraCep(u.cep ?? ''),
    cidade: u.cidade ?? '',
  );

  /// O corpo do `PATCH /users/me`.
  Map<String, dynamic> paraEnviar() => {
    'name': nome.trim(),
    'sex': sexo ?? '',
    'marital_status_id': estadoCivilId,
    'phone': telefone,
    'email': email.trim(),
    'address': {'cep': cep, 'city': cidade.trim()},
  };

  @override
  bool operator ==(Object other) =>
      other is DadosDoCadastro &&
      other.nome == nome &&
      other.sexo == sexo &&
      other.estadoCivilId == estadoCivilId &&
      other.telefone == telefone &&
      other.email == email &&
      other.cep == cep &&
      other.cidade == cidade;

  @override
  int get hashCode =>
      Object.hash(nome, sexo, estadoCivilId, telefone, email, cep, cidade);
}

/// Confere antes de enviar. Devolve os erros por campo, com as chaves que a
/// API usa ('name', 'phone', 'address.cep'...); vazio = pode enviar.
Map<String, String> conferirCadastro(DadosDoCadastro d) {
  final erros = <String, String>{};
  if (d.nome.trim().isEmpty) erros['name'] = 'Informe o nome completo.';
  if (soDigitos(d.telefone).length < 10) {
    erros['phone'] = 'Informe o telefone com DDD.';
  }
  final cep = soDigitos(d.cep);
  if (cep.isEmpty) {
    erros['address.cep'] = 'Informe o CEP.';
  } else if (cep.length != 8) {
    erros['address.cep'] = 'O CEP tem 8 números.';
  }
  if (d.cidade.trim().isEmpty) erros['address.city'] = 'Informe a cidade.';
  return erros;
}

/// Uma inscrição que deixa de concorrer ao sorteio com os dados novos
/// (resposta 409 do `PATCH /users/me`).
class InscricaoAfetada {
  const InscricaoAfetada({
    required this.id,
    required this.atividade,
    this.ano,
    required this.como,
    required this.motivo,
  });

  final int id;
  final String atividade;
  final String? ano;

  /// 'Campista' ou 'Servo'
  final String como;

  /// 'cidade', 'sexo' ou 'idade'
  final String motivo;

  factory InscricaoAfetada.fromJson(Map<String, dynamic> json) =>
      InscricaoAfetada(
        id: json['id'] as int,
        atividade: (json['atividade'] ?? '') as String,
        ano: json['ano']?.toString(),
        como: (json['como'] ?? '') as String,
        motivo: (json['motivo'] ?? '') as String,
      );

  /// "Acampamento FAC 2026" — o ano só entra se o nome ainda não tem.
  String get nomeComAno =>
      ano != null && ano!.isNotEmpty && !atividade.contains(ano!)
      ? '$atividade $ano'
      : atividade;
}

/// Por que a inscrição sai do sorteio, dito para a própria pessoa.
/// [sexo] é o sexo novo, o que está no formulário.
String motivoDaSaida(String motivo, String? sexo) => switch (motivo) {
  'cidade' => 'só quem mora em Primavera do Leste ou Poxoréu participa',
  'sexo' =>
    'este acampamento não tem vagas de sorteio para '
        '${sexo == 'M' ? 'homens' : 'mulheres'}',
  _ => 'você não tem a idade da categoria',
};

/// "Com os dados novos, você deixa de concorrer ao sorteio desta inscrição:"
String textoDaSaida(int quantas) =>
    'Com os dados novos, você deixa de concorrer ao sorteio '
    '${quantas == 1 ? 'desta inscrição' : 'destas $quantas inscrições'}:';

/// O aviso depois de salvar.
String textoDeSalvo(int retiradas) => switch (retiradas) {
  0 => 'Cadastro atualizado.',
  1 => 'Cadastro atualizado. 1 inscrição saiu do sorteio.',
  _ => 'Cadastro atualizado. $retiradas inscrições saíram do sorteio.',
};

/// Rótulos dos campos que a pessoa mudou e ainda não salvou, na ordem da
/// tela: ["Telefone", "Cidade"]. Mesma regra de front-acamp/src/lib/meuCadastro.ts.
List<String> camposAlterados(DadosDoCadastro antes, DadosDoCadastro agora) => [
  if (antes.nome != agora.nome) 'Nome completo',
  if (antes.sexo != agora.sexo) 'Sexo',
  if (antes.estadoCivilId != agora.estadoCivilId) 'Estado civil',
  if (antes.telefone != agora.telefone) 'Telefone',
  if (antes.email != agora.email) 'E-mail',
  if (antes.cep != agora.cep) 'CEP',
  if (antes.cidade != agora.cidade) 'Cidade',
];

/// "Telefone e Cidade", "Sexo, Telefone e Cidade"
String listaPt(List<String> itens) => itens.length <= 1
    ? (itens.isEmpty ? '' : itens.first)
    : '${itens.sublist(0, itens.length - 1).join(', ')} e ${itens.last}';

/// "Você alterou 2 dados: Telefone e Cidade. Se sair, as alterações se perdem."
String textoSairSemSalvar(List<String> campos) {
  final quantos = campos.length == 1 ? '1 dado' : '${campos.length} dados';
  return 'Você alterou $quantos: ${listaPt(campos)}. '
      'Se sair, as alterações se perdem.';
}
