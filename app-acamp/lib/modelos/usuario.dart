/// A pessoa logada, como vem de `GET /users/me` (perfil completo).
class Usuario {
  Usuario({
    required this.id,
    required this.nome,
    required this.cpf,
    this.email,
    this.telefone,
    this.nascimento,
    this.sexo,
    this.estadoCivilId,
    this.estadoCivil,
    this.cidade,
    this.cep,
    this.trocarSenha = false,
  });

  final int id;
  final String nome;

  /// Já vem formatado pela API (000.000.000-00).
  final String cpf;
  final String? email;

  /// Já vem formatado pela API ((00) 00000-0000).
  final String? telefone;

  /// aaaa-mm-dd
  final String? nascimento;

  /// 'M' ou 'F'
  final String? sexo;
  final int? estadoCivilId;
  final String? estadoCivil;
  final String? cidade;
  final String? cep;

  /// Entrou com a senha provisória gerada pela organização: precisa criar a
  /// própria senha antes de usar o resto do app.
  final bool trocarSenha;

  String get primeiroNome => nome.trim().split(RegExp(r'\s+')).first;

  factory Usuario.fromJson(Map<String, dynamic> json) {
    final estadoCivil = json['marital_status'];
    final endereco = json['address'];
    return Usuario(
      id: json['id'] as int,
      nome: (json['name'] ?? '') as String,
      cpf: (json['cpf'] ?? '') as String,
      email: json['email'] as String?,
      telefone: json['phone'] as String?,
      nascimento: json['birthday'] as String?,
      sexo: json['sex'] as String?,
      estadoCivilId: estadoCivil is Map ? estadoCivil['id'] as int? : null,
      estadoCivil: estadoCivil is Map ? estadoCivil['title'] as String? : null,
      cidade: endereco is Map ? endereco['city'] as String? : null,
      cep: endereco is Map ? endereco['cep'] as String? : null,
      trocarSenha: json['trocar_senha'] == true,
    );
  }
}
