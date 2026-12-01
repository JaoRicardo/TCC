// O que a página de detalhes mostra: cronograma, valores, vagas, documentos e
// o bloco "Sua inscrição" de quem ainda não se inscreveu. Mesmas regras de
// front-acamp/src/routes/dashboard/atividades/[id]/+page.svelte.
// As regras de verdade (elegibilidade, prazos, vagas) são do servidor: aqui
// só se escolhe o que mostrar.

import '../modelos/atividade.dart';
import 'datas.dart';
import 'fase_atividade.dart';

/// Como a pessoa participa: campista ou servo (acampamento), participante (evento).
enum Trilha { campista, servo, participante }

String nomeDaTrilha(Trilha t) => switch (t) {
  Trilha.campista => 'Campista',
  Trilha.servo => 'Servo(a)',
  Trilha.participante => 'Participante',
};

List<Trilha> trilhasDa(Atividade a) =>
    a.evento ? [Trilha.participante] : [Trilha.campista, Trilha.servo];

num taxaDe(Atividade a, Trilha t) =>
    t == Trilha.servo ? a.taxaServo : a.taxaParticipante;

DateTime? prazoDePagamento(Atividade a, Trilha t) =>
    t == Trilha.servo ? a.prazoPagamentoServo : a.prazoPagamentoParticipante;

// ─── Cronograma ──────────────────────────────────────────────────────────

/// Uma etapa da atividade. Tem uma data só ([em]) ou um período ([de]–[ate]).
class Marco {
  const Marco({
    required this.chave,
    required this.titulo,
    required this.descricao,
    this.em,
    this.de,
    this.ate,
    this.semFim = false,
    this.pessoal = false,
  });

  /// 'insc', 'sorteio', 'form', 'pag', 'ativ', 'corr'
  final String chave;
  final String titulo;
  final String descricao;
  final DateTime? em;
  final DateTime? de;
  final DateTime? ate;

  /// Evento sem fim das inscrições: valem até o evento começar.
  final bool semFim;

  /// O prazo da correção desta pessoa (não é uma etapa da atividade).
  final bool pessoal;
}

/// As etapas de cada trilha. Etapa sem data cadastrada não entra.
List<Marco> marcosDe(Atividade a, Trilha t) {
  final lista = <Marco>[];
  final taxa = taxaDe(a, t);
  final fimAtividade = a.fim == null ? null : fimDoDia(a.fim!);
  final local = (a.local ?? '').trim();

  if (t == Trilha.participante) {
    final ate = a.datas.inscricao.ate;
    if (ate != null) {
      lista.add(
        Marco(
          chave: 'insc',
          titulo: 'Inscrições',
          de: a.datas.inscricao.de,
          ate: ate,
          semFim: a.inscricaoSemFim,
          descricao:
              'Valem enquanto houver vagas. '
              'A vaga é de quem conclui a inscrição primeiro.',
        ),
      );
    }
    final pagamento = a.prazoPagamentoParticipante;
    if (pagamento != null && taxa > 0) {
      lista.add(
        Marco(
          chave: 'pag',
          titulo: 'Prazo do pagamento',
          em: pagamento,
          descricao: '${reais(taxa)}.',
        ),
      );
    }
    if (a.inicio != null) {
      lista.add(
        Marco(
          chave: 'ativ',
          titulo: 'Evento',
          de: a.inicio,
          ate: fimAtividade,
          descricao: local,
        ),
      );
    }
    return lista;
  }

  final servo = t == Trilha.servo;
  final periodo = servo ? a.datas.inscricaoServo : a.datas.inscricao;
  final sorteio = servo ? a.inicioSorteioServo : a.datas.sorteio;
  final prazoForm = servo ? a.prazoFormularioServo : a.prazoFormularioCampista;

  if (periodo?.ate != null) {
    lista.add(
      Marco(
        chave: 'insc',
        titulo: servo ? 'Inscrições para servir' : 'Inscrições para o sorteio',
        de: periodo!.de,
        ate: periodo.ate,
        descricao: servo
            ? 'Para quem já foi campista nesta categoria ou numa acima dela.'
            : 'Quem se inscreve concorre às vagas de campista.',
      ),
    );
  }
  // O sorteio é feito à mão pela organização: a data é a prevista.
  if (sorteio != null) {
    lista.add(
      Marco(
        chave: 'sorteio',
        titulo: servo
            ? 'Sorteio de servos (data prevista)'
            : 'Sorteio (data prevista)',
        em: sorteio,
        descricao:
            'Feito pela organização. O resultado aparece aqui e no Início.',
      ),
    );
  }
  // Um prazo só por trilha: o do formulário é também o do pagamento.
  if (prazoForm != null) {
    lista.add(
      Marco(
        chave: 'form',
        titulo: taxa > 0
            ? 'Prazo do formulário e do pagamento'
            : 'Prazo do formulário',
        em: prazoForm,
        descricao: taxa > 0
            ? 'Para quem tem vaga: envie o formulário e pague ${reais(taxa)} '
                  'direto com a organização. Quem perde o prazo perde a vaga.'
            : 'Para quem tem vaga: envie o formulário. '
                  'Quem perde o prazo perde a vaga.',
      ),
    );
  }
  if (a.inicio != null) {
    lista.add(
      Marco(
        chave: 'ativ',
        titulo: 'Acampamento',
        de: a.inicio,
        ate: fimAtividade,
        descricao: local.isEmpty ? '' : '$local.',
      ),
    );
  }
  return lista;
}

Marco? inscricoesDe(Atividade a, Trilha t) {
  for (final m in marcosDe(a, t)) {
    if (m.chave == 'insc') return m;
  }
  return null;
}

bool abertaHoje(Marco? m, DateTime hoje) =>
    m?.ate != null &&
    (m!.de == null || !m.de!.isAfter(hoje)) &&
    !hoje.isAfter(m.ate!);

enum EstadoMarco { passou, agora, futuro }

/// Uma linha da linha do tempo, já com os textos e o destaque.
class ItemCronograma {
  const ItemCronograma({
    required this.marco,
    required this.estado,
    required this.proximo,
    required this.dia,
    required this.ano,
    required this.descricao,
    required this.etiqueta,
    required this.relativo,
    required this.destaque,
    required this.ultimo,
  });

  final Marco marco;
  final EstadoMarco estado;

  /// A próxima etapa (quando nenhuma está acontecendo agora).
  final bool proximo;

  /// "5 dez", "5 dez – 10 dez", "até 20 dez", "desde 1 dez"
  final String dia;
  final String ano;
  final String descricao;

  /// "Agora", "Próximo" ou ''.
  final String etiqueta;

  /// "Termina amanhã", "Daqui a 5 dias" ou ''.
  final String relativo;
  final bool destaque;
  final bool ultimo;
}

/// Monta a linha do tempo de [marcos] vista em [hoje]. [fechado] = a
/// inscrição da pessoa acabou (não marca "Próximo").
List<ItemCronograma> montarCronograma(
  List<Marco> marcos,
  DateTime hoje, {
  bool fechado = false,
}) {
  DateTime fimDe(Marco x) => (x.em ?? x.ate)!;
  DateTime? inicioDe(Marco x) => x.em ?? x.de;
  EstadoMarco estado(Marco x) {
    if (fimDe(x).isBefore(hoje)) return EstadoMarco.passou;
    final ini = inicioDe(x);
    return ini == null || !ini.isAfter(hoje)
        ? EstadoMarco.agora
        : EstadoMarco.futuro;
  }

  final temAgora = marcos.any(
    (y) => estado(y) == EstadoMarco.agora && y.chave != 'ativ',
  );
  final indiceProximo = fechado || temAgora
      ? -1
      : marcos.indexWhere((x) => estado(x) == EstadoMarco.futuro);

  return [
    for (var i = 0; i < marcos.length; i++)
      _item(
        marcos[i],
        estado(marcos[i]),
        i == indiceProximo,
        hoje,
        ultimo: i == marcos.length - 1,
      ),
  ];
}

ItemCronograma _item(
  Marco x,
  EstadoMarco e,
  bool proximo,
  DateTime hoje, {
  required bool ultimo,
}) {
  final referencia = (x.em ?? x.de ?? x.ate)!;
  final String dia;
  if (x.em != null) {
    dia = diaMesCurto(x.em!);
  } else if (x.semFim) {
    dia = x.de != null
        ? 'desde ${diaMesCurto(x.de!)}'
        : 'até ${diaMesCurto(x.ate!)}';
  } else if (x.de != null && x.ate != null && !mesmoDia(x.de!, x.ate!)) {
    dia = '${diaMesCurto(x.de!)} – ${diaMesCurto(x.ate!)}';
  } else {
    dia = diaMesCurto((x.de ?? x.ate)!);
  }

  var descricao = x.descricao;
  if (x.em == null) {
    if (x.chave == 'ativ' && x.de != null && x.ate != null) {
      descricao = '${periodoPorExtenso(x.de!, x.ate!)}. ${x.descricao}'.trim();
    } else if (x.semFim) {
      final desde = x.de != null ? 'De ${dataCompleta(x.de!)} até' : 'Até';
      descricao = '$desde o evento começar. ${x.descricao}';
    } else if (x.de != null && x.ate != null) {
      descricao =
          'De ${dataCompleta(x.de!)} até ${dataCompleta(x.ate!)}. ${x.descricao}';
    } else if (x.ate != null) {
      descricao = 'Até ${dataCompleta(x.ate!)}. ${x.descricao}';
    }
  }

  final etiqueta = x.pessoal
      ? 'Sua correção'
      : e == EstadoMarco.agora
      ? 'Agora'
      : proximo
      ? 'Próximo'
      : '';
  String relativo = '';
  if (e == EstadoMarco.agora && x.ate != null) {
    relativo = difDias(hoje, x.ate!) <= 0
        ? 'Termina hoje'
        : 'Termina ${quando(x.ate!, hoje)}';
  } else if (proximo || (x.pessoal && e == EstadoMarco.futuro)) {
    relativo = daqui(referencia, hoje);
  }

  return ItemCronograma(
    marco: x,
    estado: e,
    proximo: proximo,
    dia: dia,
    ano: '${(x.em ?? x.ate ?? x.de)!.year}',
    descricao: descricao,
    etiqueta: etiqueta,
    relativo: relativo,
    destaque:
        e == EstadoMarco.agora ||
        proximo ||
        (x.pessoal && e != EstadoMarco.passou),
    ultimo: ultimo,
  );
}

/// A outra trilha do acampamento, resumida ("Ver também o cronograma dos servos").
class LinhaResumo {
  const LinhaResumo(this.quando, this.titulo, this.passou);

  final String quando;
  final String titulo;
  final bool passou;
}

List<LinhaResumo> resumoDaTrilha(Atividade a, Trilha t, DateTime hoje) => [
  for (final x in marcosDe(a, t))
    if (x.chave != 'ativ')
      LinhaResumo(
        x.em != null
            ? dataCompleta(x.em!)
            : x.de != null && x.ate != null
            ? '${diaMes(x.de!)} a ${diaMes(x.ate!)}'
            : x.ate != null
            ? 'até ${diaMes(x.ate!)}'
            : '',
        x.titulo,
        (x.em ?? x.ate)!.isBefore(hoje),
      ),
];

/// "Inscrições para servir: de 01/12 a 20/12."
String frasePeriodoDaTrilha(Atividade a, Trilha t) {
  final insc = inscricoesDe(a, t);
  final quem = t == Trilha.servo
      ? 'Inscrições para servir'
      : 'Inscrições para campistas';
  if (insc?.de != null && insc?.ate != null) {
    return '$quem: de ${diaMes(insc!.de!)} a ${diaMes(insc.ate!)}.';
  }
  if (insc?.ate != null) return '$quem: até ${diaMes(insc!.ate!)}.';
  return '$quem: ainda sem data.';
}

// ─── Vagas, valores e documentos ─────────────────────────────────────────

/// Vagas do sorteio de campistas (as indicações ficam fora e não têm limite).
/// Evento: o total de vagas. '' quando não há número para mostrar.
String textoDasVagas(Atividade a) {
  if (a.evento) return a.vagasTotais > 0 ? '${a.vagasTotais}' : '';
  final h = a.vagasHomem, m = a.vagasMulher, c = a.vagasCasal;
  final total = h + m + 2 * c;
  if (total == 0) return '';
  String n(int x, String um, String varios) => '$x ${x == 1 ? um : varios}';
  final grupos = c > 0
      ? [n(c, 'casal', 'casais')]
      : [
          if (h > 0) n(h, 'homem', 'homens'),
          if (m > 0) n(m, 'mulher', 'mulheres'),
        ];
  return '$total no sorteio de campistas (${grupos.join(' e ')})';
}

class LinhaValor {
  const LinhaValor(this.quem, this.valor);

  final String quem;
  final String valor;
}

List<LinhaValor> valoresDa(Atividade a) => [
  for (final t in trilhasDa(a))
    LinhaValor(nomeDaTrilha(t), reais(taxaDe(a, t))),
];

/// "Pagamento até …" de quem ainda não se inscreveu. Acampamento: o prazo de
/// cada trilha paga — "20/11/2026 (campistas) e 15/11/2026 (servos)".
String prazoDosValores(Atividade a) {
  if (a.evento) {
    final prazo = a.prazoPagamentoParticipante;
    return a.taxaParticipante > 0 && prazo != null ? dataCompleta(prazo) : '';
  }
  return [
    for (final t in [Trilha.campista, Trilha.servo])
      if (taxaDe(a, t) > 0 && prazoDePagamento(a, t) != null)
        '${dataCompleta(prazoDePagamento(a, t)!)} '
            '(${t == Trilha.servo ? 'servos' : 'campistas'})',
  ].join(' e ');
}

/// Arquivo para baixar (edital, termo de autorização).
class Documento {
  const Documento(this.nome, this.caminho, this.tipo, this.info);

  final String nome;
  final String caminho;

  /// "PDF", "JPG"…
  final String tipo;

  /// "PDF · 350 KB"
  final String info;
}

/// O servidor guarda "#" quando o arquivo não foi enviado.
bool linkDeVerdade(String? url) =>
    url != null && url.isNotEmpty && url != '#' && !url.endsWith('/#');

List<Documento> documentosDa(Atividade a) {
  if (a.evento) return [];
  final lista = <Documento>[];
  void add(String nome, String? url, num? bytes) {
    if (!linkDeVerdade(url)) return;
    final ext = url!.split('?').first.split('.').last.toUpperCase();
    final tipo = ext == 'PDF' ? 'PDF' : (ext.length <= 4 ? ext : 'ARQ');
    final info = [
      tipo == 'PDF' ? 'PDF' : 'Imagem',
      tamanhoDeArquivo(bytes),
    ].where((s) => s.isNotEmpty).join(' · ');
    lista.add(Documento(nome, url, tipo, info));
  }

  add('Edital do acampamento', a.edital, a.editalTamanho);
  add('Termo de autorização', a.termo, a.termoTamanho);
  return lista;
}

// ─── "Sua inscrição" de quem ainda não se inscreveu ──────────────────────

enum SituacaoSemInscricao { abertas, emBreve, encerradas }

SituacaoSemInscricao situacaoSemInscricao(Atividade a, DateTime hoje) {
  final inscricoes = [
    for (final t in trilhasDa(a))
      if (inscricoesDe(a, t) != null) inscricoesDe(a, t)!,
  ];
  if (inscricoes.any((m) => abertaHoje(m, hoje))) {
    return SituacaoSemInscricao.abertas;
  }
  final nenhumaAbriu = inscricoes.isEmpty
      ? !(a.fim != null && hoje.isAfter(fimDoDia(a.fim!)))
      : inscricoes.every((m) => m.de != null && hoje.isBefore(m.de!));
  return nenhumaAbriu
      ? SituacaoSemInscricao.emBreve
      : SituacaoSemInscricao.encerradas;
}

class TextoDoBloco {
  const TextoDoBloco(this.titulo, this.texto);

  final String titulo;
  final String texto;
}

/// O título e o texto do bloco "Sua inscrição" para quem não está inscrito.
TextoDoBloco blocoSemInscricao(
  Atividade a,
  DateTime hoje, {
  required bool logado,
}) {
  final campista = inscricoesDe(
    a,
    a.evento ? Trilha.participante : Trilha.campista,
  );
  final servo = a.evento ? null : inscricoesDe(a, Trilha.servo);

  switch (situacaoSemInscricao(a, hoje)) {
    case SituacaoSemInscricao.abertas:
      final aberta = [campista, servo].where((m) => abertaHoje(m, hoje));
      final ate = aberta.isEmpty ? null : aberta.first!.ate;
      return TextoDoBloco(
        ate == null
            ? 'As inscrições estão abertas.'
            : 'As inscrições estão abertas até ${dataCompleta(ate)}.',
        logado
            ? ''
            : 'Para se inscrever, entre na sua conta ou crie uma. '
                  'Depois de entrar, você volta direto para esta página.',
      );
    case SituacaoSemInscricao.emBreve:
      if (a.evento) {
        return TextoDoBloco(
          campista?.de != null
              ? 'As inscrições abrem em ${dataCompleta(campista!.de!)}.'
              : 'As inscrições ainda não abriram.',
          'Volte nessa data para se inscrever.',
        );
      }
      final partes = [
        if (campista?.de != null)
          'Para campistas, abrem em ${dataCompleta(campista!.de!)}.',
        if (servo?.de != null) 'Para servos, em ${dataCompleta(servo!.de!)}.',
      ];
      return TextoDoBloco(
        'As inscrições ainda não abriram.',
        partes.isEmpty
            ? 'As datas das inscrições ainda não foram divulgadas.'
            : '${partes.join(' ')} Volte nessas datas para se inscrever.',
      );
    case SituacaoSemInscricao.encerradas:
      if (a.evento) {
        final comecou = a.inicio != null && !hoje.isBefore(a.inicio!);
        return TextoDoBloco(
          'As inscrições terminaram.',
          comecou
              ? 'O evento já começou.'
              : campista?.ate != null
              ? 'Terminaram em ${dataCompleta(campista!.ate!)}.'
              : '',
        );
      }
      final fase = faseDaAtividade(a.datas, hoje);
      final sorteio = a.datas.sorteio;
      return TextoDoBloco(
        'As inscrições terminaram.',
        [
          if (campista?.ate != null)
            'Para campistas, terminaram em ${dataCompleta(campista!.ate!)}.',
          if (servo?.ate != null)
            'Para servos, em ${dataCompleta(servo!.ate!)}.',
          if (fase == Fase.aguardandoSorteio && sorteio != null)
            'O sorteio de campistas está previsto para ${dataCompleta(sorteio)}.',
        ].join(' '),
      );
  }
}

/// A nota embaixo dos valores para quem ainda não se inscreveu. A taxa olhada
/// é a da trilha principal (campista/participante), como no site.
String notaDosValoresSemInscricao(Atividade a, DateTime hoje) {
  final principal = a.evento ? Trilha.participante : Trilha.campista;
  if (taxaDe(a, principal) <= 0) return 'Não há pagamento.';
  if (situacaoSemInscricao(a, hoje) == SituacaoSemInscricao.encerradas) {
    return '';
  }
  return 'O pagamento é feito diretamente com a organização, em dinheiro ou Pix.';
}
