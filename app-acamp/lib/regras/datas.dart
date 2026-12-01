// Datas e valores como as telas mostram. As atividades não têm hora: aberturas
// valem desde 00h00 e fechamentos/prazos até 23h59 do dia, por isso só a data
// aparece.

const _meses = [
  'jan', 'fev', 'mar', 'abr', 'mai', 'jun', //
  'jul', 'ago', 'set', 'out', 'nov', 'dez',
];

const _mesesPorExtenso = [
  'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', //
  'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
];

/// Data da API ("2026-12-05T08:00", "2026-12-05") no horário local.
/// null se vier vazia ou num formato que não dá para ler.
DateTime? dataDaApi(dynamic valor) {
  if (valor is! String || valor.isEmpty) return null;
  return DateTime.tryParse(valor);
}

/// A API manda booleanos às vezes como 1/0.
bool verdadeiro(dynamic valor) =>
    valor == true || valor == 1 || valor == '1' || valor == 'true';

/// Número da API (pode vir como texto, "166.00").
num numeroDaApi(dynamic valor) {
  if (valor is num) return valor;
  if (valor is String) return num.tryParse(valor) ?? 0;
  return 0;
}

String _p2(int x) => x.toString().padLeft(2, '0');

DateTime inicioDoDia(DateTime x) => DateTime(x.year, x.month, x.day);

DateTime fimDoDia(DateTime x) =>
    DateTime(x.year, x.month, x.day, 23, 59, 59, 999);

bool mesmoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Dias de calendário de [a] até [b] (amanhã = 1, ontem = -1).
int difDias(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// "05/12"
String diaMes(DateTime x) => '${_p2(x.day)}/${_p2(x.month)}';

/// "05/12/2026"
String dataCompleta(DateTime x) => '${diaMes(x)}/${x.year}';

/// "5 dez" (cronograma)
String diaMesCurto(DateTime x) => '${x.day} ${_meses[x.month - 1]}';

/// "15 a 17 de janeiro de 2027" / "30 de janeiro a 2 de fevereiro de 2027".
String periodoPorExtenso(DateTime a, DateTime b) {
  String mes(DateTime x) => _mesesPorExtenso[x.month - 1];
  if (mesmoDia(a, b)) return '${a.day} de ${mes(a)} de ${a.year}';
  if (a.year == b.year && a.month == b.month) {
    return '${a.day} a ${b.day} de ${mes(b)} de ${b.year}';
  }
  final anoA = a.year == b.year ? '' : ' de ${a.year}';
  return '${a.day} de ${mes(a)}$anoA a ${b.day} de ${mes(b)} de ${b.year}';
}

/// "hoje", "amanhã", "em 5 dias"; '' para o passado.
String quando(DateTime x, DateTime hoje) {
  final n = difDias(hoje, x);
  if (n == 0) return 'hoje';
  if (n == 1) return 'amanhã';
  return n > 1 ? 'em $n dias' : '';
}

/// "É hoje", "É amanhã", "Daqui a 5 dias"; '' para o passado.
String daqui(DateTime x, DateTime hoje) {
  final q = quando(x, hoje);
  if (q == 'hoje') return 'É hoje';
  if (q == 'amanhã') return 'É amanhã';
  return q.isEmpty ? '' : q.replaceFirst('em ', 'Daqui a ');
}

/// "R$ 1.250,50"; "Gratuito" para zero ou sem valor.
String reais(num? valor) {
  if (valor == null || valor <= 0) return 'Gratuito';
  final centavos = (valor * 100).round();
  final inteiro = (centavos ~/ 100).toString();
  final milhar = inteiro.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'R\$ $milhar,${_p2(centavos % 100)}';
}

/// Tamanho de arquivo: "350 KB", "1,2 MB"; '' sem tamanho.
String tamanhoDeArquivo(num? bytes) {
  if (bytes == null || bytes <= 0) return '';
  if (bytes < 1024 * 1024) {
    final kb = (bytes / 1024).round();
    return '${kb < 1 ? 1 : kb} KB';
  }
  return '${(bytes / 1024 / 1024).toStringAsFixed(1).replaceAll('.', ',')} MB';
}
