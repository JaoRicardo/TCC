/// Endereço do backend (CakePHP) que o app usa.
///
/// No emulador Android, `10.0.2.2` é o próprio PC onde o emulador roda — é lá
/// que o `composer servidor` deixa a API na porta 8765. Para usar outro endereço
/// sem mexer no código:
///   flutter run --dart-define=SERVIDOR=http://192.168.0.10:8765
const String servidor = String.fromEnvironment(
  'SERVIDOR',
  defaultValue: 'http://10.0.2.2:8765',
);

/// Todas as rotas da API ficam debaixo deste prefixo (config/routes.php).
const String apiBase = '$servidor/api/v1';

/// A API devolve imagens com caminho relativo (`/uploads/...`); o app precisa
/// do endereço completo.
String? urlDoArquivo(String? caminho) {
  if (caminho == null || caminho.isEmpty) return null;
  if (caminho.startsWith('http://') || caminho.startsWith('https://')) {
    return caminho;
  }
  return caminho.startsWith('/') ? '$servidor$caminho' : '$servidor/$caminho';
}
