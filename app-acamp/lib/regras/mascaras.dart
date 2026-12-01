// Máscaras dos campos (formatam enquanto a pessoa digita).
// Mesmas regras de front-acamp/src/lib/mascaras.ts.

String _digitos(String valor, int maximo) {
  final d = valor.replaceAll(RegExp(r'\D'), '');
  return d.length > maximo ? d.substring(0, maximo) : d;
}

/// Só os números (ex.: o CPF que vai para a API).
String soDigitos(String valor) => valor.replaceAll(RegExp(r'\D'), '');

/// Nome de pessoa: tira os números e junta os espaços repetidos. O espaço do
/// fim fica, para a pessoa continuar digitando.
String mascaraNome(String valor) =>
    valor.replaceAll(RegExp(r'\d'), '').replaceAll(RegExp(r'\s{2,}'), ' ');

/// 000.000.000-00
String mascaraCpf(String valor) {
  final d = _digitos(valor, 11);
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i == 3 || i == 6) b.write('.');
    if (i == 9) b.write('-');
    b.write(d[i]);
  }
  return b.toString();
}

/// (00) 00000-0000 — celular, como no cadastro do site.
String mascaraTelefone(String valor) {
  final d = _digitos(valor, 11);
  if (d.length <= 2) return d;
  final ddd = '(${d.substring(0, 2)}) ';
  final resto = d.substring(2);
  if (resto.length <= 5) return '$ddd$resto';
  return '$ddd${resto.substring(0, 5)}-${resto.substring(5)}';
}

/// (00) 0000-0000 enquanto tem até 10 números; (00) 00000-0000 com 11.
String mascaraTelefoneOuFixo(String valor) {
  final d = _digitos(valor, 11);
  if (d.length <= 2) return d.isEmpty ? '' : '($d';
  if (d.length <= 6) return '(${d.substring(0, 2)}) ${d.substring(2)}';
  if (d.length <= 10) {
    return '(${d.substring(0, 2)}) ${d.substring(2, 6)}-${d.substring(6)}';
  }
  return '(${d.substring(0, 2)}) ${d.substring(2, 7)}-${d.substring(7)}';
}

/// dd/mm/aaaa
String mascaraData(String valor) {
  final d = _digitos(valor, 8);
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i == 2 || i == 4) b.write('/');
    b.write(d[i]);
  }
  return b.toString();
}

/// 00000-000
String mascaraCep(String valor) {
  final d = _digitos(valor, 8);
  return d.length > 5 ? '${d.substring(0, 5)}-${d.substring(5)}' : d;
}

/// "dd/mm/aaaa" → "aaaa-mm-dd", o formato que a API espera.
/// null se a data não existe (ex.: 31/02/1990) ou está incompleta.
String? dataParaIso(String valor) {
  final partes = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(valor);
  if (partes == null) return null;
  final dia = int.parse(partes.group(1)!);
  final mes = int.parse(partes.group(2)!);
  final ano = int.parse(partes.group(3)!);
  final data = DateTime(ano, mes, dia);
  if (data.year != ano || data.month != mes || data.day != dia) return null;
  return '${partes.group(3)}-${partes.group(2)}-${partes.group(1)}';
}

/// "aaaa-mm-dd" → "dd/mm/aaaa" (para mostrar).
String dataDeIso(String? iso) {
  final partes = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(iso ?? '');
  if (partes == null) return '';
  return '${partes.group(3)}/${partes.group(2)}/${partes.group(1)}';
}

/// CPF com os dígitos verificadores certos (e não todos iguais).
bool cpfValido(String valor) {
  final d = soDigitos(valor);
  if (d.length != 11 || RegExp(r'^(\d)\1{10}$').hasMatch(d)) return false;
  int dv(int n) {
    var soma = 0;
    for (var i = 0; i < n; i++) {
      soma += int.parse(d[i]) * (n + 1 - i);
    }
    return ((soma * 10) % 11) % 10;
  }

  return dv(9) == int.parse(d[9]) && dv(10) == int.parse(d[10]);
}
