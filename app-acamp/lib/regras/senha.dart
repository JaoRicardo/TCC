// Regras da senha conferidas antes de enviar (criar conta e trocar senha).
// O servidor repete as duas (UsersTable / trocarSenha).

const senhaMinimo = 6;

const senhaComEspaco = 'A senha não pode ter espaços.';

/// Qualquer espaço: no meio, no começo/fim, tab ou espaço "invisível" colado.
bool senhaTemEspaco(String senha) =>
    RegExp(r'[\s\p{Z}]', unicode: true).hasMatch(senha);

/// Confere a nova senha e a confirmação. Devolve o erro, ou null se está ok.
String? conferirNovaSenha(String senha, String confirmacao) {
  if (senha.length < senhaMinimo) {
    return 'A senha precisa ter pelo menos $senhaMinimo caracteres.';
  }
  if (senhaTemEspaco(senha)) return senhaComEspaco;
  if (senha != confirmacao) return 'As senhas não coincidem.';
  return null;
}
