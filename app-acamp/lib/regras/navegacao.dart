// Para onde o app manda a pessoa antes de abrir uma tela (usado pelo
// redirect do go_router em rotas.dart). Mesmas ideias de
// front-acamp/src/lib/redirect.ts.

const telaEntrar = '/entrar';
const telaCadastro = '/cadastro';
const telaCriarSenha = '/criar-senha';
const telaPrivacidade = '/privacidade';

/// Telas que só fazem sentido com login (as outras são abertas a visitantes).
const _prefixosComLogin = ['/perfil/', '/formulario/'];

/// Só aceita caminhos do próprio app ("/atividade/3"); qualquer outra coisa
/// vira null.
String? destinoSeguro(String? destino) {
  if (destino == null || !destino.startsWith('/') || destino.startsWith('//')) {
    return null;
  }
  return destino;
}

/// Caminho com `?voltar=` para voltar a [destino] depois.
String comVoltar(String tela, String? destino) {
  final seguro = destinoSeguro(destino);
  if (seguro == null || seguro == '/') return tela;
  return '$tela?voltar=${Uri.encodeComponent(seguro)}';
}

/// Decide o redirecionamento. [local] é o caminho com a query
/// (ex.: "/entrar?voltar=%2Fatividade%2F3"). Devolve o novo caminho, ou null
/// para abrir a tela pedida.
String? redirecionar({
  required String local,
  required bool logado,
  required bool precisaCriarSenha,
}) {
  final uri = Uri.parse(local);
  final caminho = uri.path;
  final voltar = destinoSeguro(uri.queryParameters['voltar']);
  final ehAcesso = caminho == telaEntrar || caminho == telaCadastro;

  // Entrou com a senha provisória: só a tela de criar a senha.
  if (precisaCriarSenha) {
    if (caminho == telaCriarSenha) return null;
    return comVoltar(telaCriarSenha, ehAcesso ? voltar : local);
  }

  if (logado && ehAcesso) return voltar ?? '/';

  if (!logado) {
    if (caminho == telaCriarSenha) return telaEntrar;
    if (_prefixosComLogin.any(caminho.startsWith)) {
      return comVoltar(telaEntrar, local);
    }
  }

  return null;
}

/// Página de uma atividade. [inscrever] = veio do "Inscrever-se" (abre a
/// escolha de como participar assim que a página carrega).
String telaDaAtividade(int id, {bool inscrever = false}) =>
    inscrever ? '/atividade/$id?inscrever=1' : '/atividade/$id';
