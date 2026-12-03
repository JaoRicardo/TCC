// Regras da tela de responder o formulário. Mesmas regras de
// front-acamp/src/routes/dashboard/formulario/[preRegId]/+page.svelte.
// O servidor valida tudo de novo no envio.

import 'dart:convert';

import '../modelos/formulario.dart';
import 'datas.dart';

/// As respostas: id da pergunta → texto (escolha: id da opção; múltipla:
/// JSON de ids; arquivo: id do arquivo; data: aaaa-mm-dd).
typedef Respostas = Map<int, String>;

/// Os ids das opções marcadas numa resposta de escolha.
List<int> marcadas(String? valor) {
  final v = (valor ?? '').trim();
  if (v.isEmpty) return [];
  if (RegExp(r'^\d+$').hasMatch(v)) return [int.parse(v)];
  try {
    final lista = jsonDecode(v);
    return lista is List ? [for (final x in lista) int.parse('$x')] : [];
  } catch (_) {
    return [];
  }
}

/// Múltipla escolha: marca ou desmarca [opcao].
String alternarOpcao(String? valor, int opcao) {
  final atual = marcadas(valor);
  final nova = atual.contains(opcao)
      ? atual.where((x) => x != opcao).toList()
      : [...atual, opcao];
  return nova.isEmpty ? '' : jsonEncode(nova);
}

/// De qual pergunta é cada opção (para as condicionais).
Map<int, Pergunta> donoDasOpcoes(Formulario f) => {
  for (final q in f.todasAsPerguntas)
    for (final o in q.opcoes) o.id: q,
};

/// A condicional aparece quando a opção da pergunta "pai" está marcada; some
/// (e não é enviada) se desmarcar.
bool perguntaVisivel(
  Pergunta q,
  Respostas respostas,
  Map<int, Pergunta> donos, [
  Set<int>? vistas,
]) {
  final opcao = q.dependeDaOpcao;
  if (opcao == null) return true;
  final jaVistas = vistas ?? <int>{};
  if (!jaVistas.add(q.id)) return true; // ciclo: mostra
  final pai = donos[opcao];
  if (pai == null) return true; // opção que não existe mais: mostra
  return perguntaVisivel(pai, respostas, donos, jaVistas) &&
      marcadas(respostas[pai.id]).contains(opcao);
}

/// É uma pergunta condicional (aparece recuada).
bool ehFilha(Pergunta q, Map<int, Pergunta> donos) =>
    q.dependeDaOpcao != null && donos.containsKey(q.dependeDaOpcao);

List<Pergunta> visiveisDa(Secao s, Respostas r, Map<int, Pergunta> donos) =>
    s.perguntas.where((q) => perguntaVisivel(q, r, donos)).toList();

bool semResposta(Pergunta q, Respostas r) {
  final v = (r[q.id] ?? '').trim();
  return v.isEmpty || v == '[]';
}

/// As obrigatórias visíveis da seção ainda sem resposta.
List<Pergunta> faltandoNa(Secao s, Respostas r, Map<int, Pergunta> donos) => [
  for (final q in visiveisDa(s, r, donos))
    if (q.obrigatoria && semResposta(q, r)) q,
];

String mensagemDeErro(Pergunta q) => q.tipo == 'arquivo'
    ? 'Envie o arquivo.'
    : q.ehEscolha
    ? 'Escolha uma opção.'
    : 'Responda esta pergunta.';

/// A resposta como texto (revisão).
String textoDaResposta(Pergunta q, Respostas r, {ArquivoEnviado? arquivo}) {
  final v = (r[q.id] ?? '').trim();
  if (v.isEmpty) return '';
  if (q.tipo == 'arquivo') {
    return arquivo != null ? 'Arquivo enviado: ${arquivo.nome}' : '';
  }
  if (q.ehEscolha) {
    final ids = marcadas(v);
    return q.opcoes
        .where((o) => ids.contains(o.id))
        .map((o) => o.texto)
        .join(', ');
  }
  if (q.tipo == 'data') {
    final d = DateTime.tryParse(v);
    if (d != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) {
      return dataCompleta(d);
    }
  }
  return v;
}

/// O que vai para `POST /inscricoes/{id}/formulario`: só as perguntas visíveis.
List<Map<String, dynamic>> respostasParaEnviar(Formulario f, Respostas r) {
  final donos = donoDasOpcoes(f);
  return [
    for (final q in f.todasAsPerguntas)
      if (perguntaVisivel(q, r, donos))
        {'question_id': q.id, 'answer': (r[q.id] ?? '').trim()},
  ];
}

/// Perguntas marcadas como dado sensível (saúde, religião…) que vão no envio:
/// visíveis e respondidas. Com alguma, o envio pede a autorização (LGPD,
/// art. 11). Igual a `sensiveisRespondidas` do site (lib/privacidade.ts).
List<Pergunta> sensiveisRespondidas(Formulario f, Respostas r) {
  final donos = donoDasOpcoes(f);
  return [
    for (final q in f.todasAsPerguntas)
      if (q.sensivel && perguntaVisivel(q, r, donos) && !semResposta(q, r)) q,
  ];
}

/// Texto da autorização no fim do formulário (o responsável fala pela criança).
String textoDaAutorizacao(bool peloResponsavel) => peloResponsavel
    ? 'Como responsável, autorizo a organização a usar estas respostas da '
          'criança para cuidar dela durante a atividade.'
    : 'Autorizo a organização a usar estas respostas para cuidar de mim '
          'durante a atividade.';

/// As respostas como estão no servidor (arquivo: o id do arquivo guardado).
Respostas respostasDoServidor(Formulario f) => {
  for (final q in f.todasAsPerguntas)
    q.id: q.tipo == 'arquivo'
        ? (q.arquivo == null ? '' : '${q.arquivo!.id}')
        : (q.resposta ?? ''),
};

/// "20/11, às 23h59"
String diaEHora(DateTime x) =>
    '${diaMes(x)}, às ${x.hour.toString().padLeft(2, '0')}h${x.minute.toString().padLeft(2, '0')}';

/// A faixa do prazo no alto do formulário.
String textoDoPrazo(Formulario f) {
  final prazo = f.prazo;
  if (prazo == null) return '';
  if (f.correcao != null) {
    return f.prazoVencido
        ? 'O prazo da correção terminou em ${diaMes(prazo)}.'
        : 'Corrija até ${diaEHora(prazo)}. Até lá, sua vaga continua garantida.';
  }
  if (f.ehEvento) {
    if (f.prazoVencido) return 'As inscrições terminaram em ${diaMes(prazo)}.';
    if (f.respondido) {
      return 'Inscrição concluída. Dá para alterar as respostas até ${diaEHora(prazo)}.';
    }
    return 'Responda para concluir sua inscrição. As inscrições vão até ${diaEHora(prazo)}.';
  }
  if (f.prazoVencido) {
    return 'O prazo terminou em ${diaMes(prazo)}. As respostas não podem mais ser alteradas.';
  }
  if (f.respondido) {
    return 'Dá para alterar as respostas até ${diaEHora(prazo)}.';
  }
  return 'Envie até ${diaEHora(prazo)}. Quem não enviar até lá perde a vaga.';
}

/// O texto do botão principal em cada etapa.
String rotuloDoBotao(
  Formulario f, {
  required bool primeiraEtapa,
  required bool revisao,
  required bool deuErro,
}) {
  if (revisao && deuErro) return 'Tentar de novo';
  if (revisao && f.correcao != null) return 'Reenviar formulário';
  if (revisao) {
    return f.ehEvento && !f.respondido
        ? 'Enviar e concluir inscrição'
        : 'Enviar formulário';
  }
  return primeiraEtapa ? 'Está tudo certo, continuar' : 'Próxima etapa →';
}

/// Idade hoje ("· 25 anos").
int idadeEm(DateTime nascimento, DateTime hoje) {
  var idade = hoje.year - nascimento.year;
  if (hoje.month < nascimento.month ||
      (hoje.month == nascimento.month && hoje.day < nascimento.day)) {
    idade--;
  }
  return idade;
}

// ─── Arquivo ─────────────────────────────────────────────────────────────

/// Foto ou PDF, até 5 MB (o servidor confere de novo pelo conteúdo).
const tamanhoMaximoDoArquivo = 5 * 1024 * 1024;

/// Confere o arquivo antes de enviar. Devolve o erro, ou null se pode enviar.
String? conferirArquivo(String nome, int tamanho) {
  final ext = nome.contains('.') ? nome.split('.').last.toLowerCase() : '';
  if (!const {'jpg', 'jpeg', 'png', 'webp', 'pdf'}.contains(ext)) {
    return 'Este tipo de arquivo não é aceito ($nome). '
        'Envie uma foto (JPG, PNG ou WebP) ou um PDF.';
  }
  if (tamanho > tamanhoMaximoDoArquivo) {
    final mb = (tamanho / 1024 / 1024).toStringAsFixed(1).replaceAll('.', ',');
    return 'O arquivo tem $mb MB e o limite é 5 MB. '
        'Tire outra foto ou envie um PDF menor.';
  }
  return null;
}
