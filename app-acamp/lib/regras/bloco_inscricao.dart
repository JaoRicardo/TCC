// O bloco "Sua inscrição" da página da atividade: um por situação, com o
// próximo passo e o botão certo. Mesmas regras e textos de
// front-acamp/src/routes/dashboard/atividades/[id]/+page.svelte.
// As regras de verdade (elegibilidade, prazos, vagas) são do servidor: aqui
// só se escolhe o que mostrar.

import '../modelos/atividade.dart';
import '../modelos/inscricao.dart';
import 'datas.dart';
import 'detalhes_atividade.dart';
import 'faixa_etaria.dart';
import 'fase_atividade.dart';
import 'navegacao.dart';

/// A cor do bloco: verde (ok), amarelo (espera), vermelho (cancelada),
/// azul (pendente), cinza (acabou sem culpa) e o vitral (neutro).
enum Tom { ok, espera, cancel, pend, cinza, neutro }

/// A situação que escolhe o bloco.
enum Situacao {
  abertas,
  emBreve,
  encerradas,
  inscrito,
  naoSorteado,
  sorteado,
  indicado,
  enviado,
  suplente,
  correcao,
  cancelada,
  recusada,
  prazoForm,
  prazoPag,
  retirado,
  desistencia,
  evAndamento,
  evInscrito,
  casalAguardando,
  casalConfirmar,
  casalNaoConfirmado,
}

/// Um botão do bloco. [destino] é o caminho no app (formulário, Início, login).
class Acao {
  const Acao(this.rotulo, this.destino, {this.ouro = true});

  final String rotulo;
  final String destino;
  final bool ouro;
}

/// Uma data em destaque ("Prazo do formulário · 05/01/2027 · em 8 dias").
class Passo {
  const Passo(this.rotulo, this.data, this.relativo, this.aviso, this.alerta);

  final String rotulo;
  final String data;
  final String relativo;
  final String aviso;
  final bool alerta;
}

/// Motivo escrito pela organização (correção, cancelamento).
class Motivo {
  const Motivo(this.texto, this.rodape);

  final String texto;
  final String rodape;
}

/// Um cartão de escolha: "Campista", "Servo(a)" ou "Participante".
class Opcao {
  const Opcao({
    required this.trilha,
    required this.nome,
    required this.descricao,
    required this.pode,
    required this.prazo,
    required this.botao,
    required this.porque,
  });

  final Trilha trilha;
  final String nome;
  final String descricao;
  final bool pode;
  final String prazo;
  final String botao;

  /// Por que não pode (fora do período ou não elegível).
  final String porque;
}

class Bloco {
  Tom tom = Tom.neutro;
  String selo = '';
  String titulo = '';
  String texto = '';
  Motivo? motivo;
  Passo? passo;

  /// Mostra a caixa de pagamento.
  bool pagamento = false;
  List<Acao> acoes = [];
  List<Opcao>? opcoes;

  /// "Ainda não tem conta? Criar conta" (visitante).
  bool criarConta = false;

  /// A inscrição acabou: o cronograma não marca "Próximo".
  bool get fechado => tom == Tom.cancel || tom == Tom.cinza;
}

/// Tudo o que a página precisa saber sobre a pessoa nesta atividade.
class SuaInscricao {
  SuaInscricao({
    required this.atividade,
    required this.inscricao,
    required this.elegibilidade,
    required this.logado,
    required this.hoje,
  });

  final Atividade atividade;
  final MinhaInscricao? inscricao;
  final Map<Trilha, Elegibilidade>? elegibilidade;
  final bool logado;
  final DateTime hoje;

  Atividade get a => atividade;
  MinhaInscricao? get m => inscricao;

  /// A trilha em que a pessoa está inscrita.
  Trilha? get trilhaInscrita {
    if (m == null) return null;
    if (m!.servo) return Trilha.servo;
    return a.evento ? Trilha.participante : Trilha.campista;
  }

  /// A trilha da linha do tempo: a da inscrição, ou a que a pessoa pode escolher.
  Trilha get trilhaPrincipal {
    if (a.evento) return Trilha.participante;
    if (trilhaInscrita != null) return trilhaInscrita!;
    final e = elegibilidade;
    if (e != null &&
        !(e[Trilha.campista]?.pode ?? false) &&
        (e[Trilha.servo]?.pode ?? false)) {
      return Trilha.servo;
    }
    return Trilha.campista;
  }

  Trilha get _minha => trilhaInscrita ?? trilhaPrincipal;

  num get minhaTaxa => taxaDe(a, _minha);

  /// O prazo de pagamento da pessoa: o do servidor (suplente chamado tem o
  /// dele), ou o da trilha.
  DateTime? get meuPrazoDePagamento =>
      m?.pagamento?.prazo ?? prazoDePagamento(a, _minha);

  bool get gratis => minhaTaxa <= 0;
  bool get pago => m?.isPago ?? false;
  bool get vagaJaPaga => m?.pagamento?.herdado ?? false;
  bool get faltaPagar => !gratis && !pago;

  Situacao get situacao {
    final m = this.m;
    if (m == null) {
      return switch (situacaoSemInscricao(a, hoje)) {
        SituacaoSemInscricao.abertas => Situacao.abertas,
        SituacaoSemInscricao.emBreve => Situacao.emBreve,
        SituacaoSemInscricao.encerradas => Situacao.encerradas,
      };
    }
    return switch (m.status) {
      'Inscrito' =>
        a.evento
            ? Situacao.evInscrito
            : m.naoSorteado
            ? Situacao.naoSorteado
            : Situacao.inscrito,
      'Sorteado' => Situacao.sorteado,
      'Indicado' => Situacao.indicado,
      'Formulário Enviado' => Situacao.enviado,
      'Suplente' => Situacao.suplente,
      'Correção pedida' => Situacao.correcao,
      'Cancelada pela organização' => Situacao.cancelada,
      'Recusada' => Situacao.recusada,
      'Prazo Perdido' =>
        m.perdeuPor == 'pagamento' ? Situacao.prazoPag : Situacao.prazoForm,
      'Retirado do sorteio' => Situacao.retirado,
      'Desistência' => Situacao.desistencia,
      'Inscrição em andamento' => Situacao.evAndamento,
      'Aguardando cônjuge' =>
        m.euConfirmoOCasal ? Situacao.casalConfirmar : Situacao.casalAguardando,
      'Casal não confirmado' => Situacao.casalNaoConfirmado,
      _ => Situacao.inscrito,
    };
  }

  /// " · Campista" depois de "Sua inscrição".
  String get comoTexto => switch (trilhaInscrita) {
    Trilha.servo => ' · Servo(a)',
    Trilha.participante => ' · Participante',
    Trilha.campista => ' · Campista',
    null => '',
  };

  String _porqueNaoPode(Elegibilidade? e, Trilha t) {
    if (e == null) return '';
    final categoria = a.categoria ?? '';
    if (e.codigo == 'ja_campista') {
      return 'Você já foi campista em $categoria: aqui só pode se inscrever como servo(a).';
    }
    if (e.codigo == 'nao_pode_servir' || e.codigo == 'nunca_campista') {
      return 'Você ainda não pode servir em $categoria: só é possível servir '
          'nas categorias em que já foi campista, ou abaixo delas.';
    }
    return e.mensagem ??
        (t == Trilha.servo
            ? 'Você não pode se inscrever como servo(a) aqui.'
            : 'Você não pode se inscrever como campista aqui.');
  }

  /// Cartões de escolha (logado, sem inscrição).
  List<Opcao>? get opcoes {
    if (m != null || !logado) return null;
    return [for (final t in trilhasDa(a)) _opcao(t)];
  }

  Opcao _opcao(Trilha t) {
    final insc = inscricoesDe(a, t);
    final aberta = abertaHoje(insc, hoje);
    final e = elegibilidade?[t];
    final elegivel = e?.pode ?? true;
    var porque = '';
    if (!elegivel) {
      porque = _porqueNaoPode(e, t);
    } else if (!aberta) {
      porque = frasePeriodoDaTrilha(a, t);
    }
    final String prazo;
    if (t == Trilha.participante) {
      prazo = a.inscricaoSemFim
          ? 'Inscrições até o evento começar, enquanto houver vagas.'
          : 'Inscrições até ${dataCompleta(a.datas.inscricao.ate!)}, enquanto houver vagas.';
    } else {
      prazo = insc?.ate != null
          ? 'Inscrições até ${dataCompleta(insc!.ate!)}.'
          : '';
    }
    return Opcao(
      trilha: t,
      nome: nomeDaTrilha(t),
      descricao: switch (t) {
        Trilha.servo =>
          'Faz parte da equipe que prepara e cuida do acampamento.',
        Trilha.campista =>
          'Participa do acampamento e concorre ao sorteio das vagas.',
        Trilha.participante => 'Participa do evento.',
      },
      pode: elegivel && aberta,
      prazo: prazo,
      botao:
          'Inscrever-se como ${switch (t) {
            Trilha.servo => 'Servo',
            Trilha.campista => 'Campista',
            Trilha.participante => 'Participante',
          }}',
      porque: porque,
    );
  }

  Passo? _passo(
    String rotulo,
    DateTime? data, [
    String aviso = '',
    bool alerta = false,
  ]) => data == null
      ? null
      : Passo(rotulo, dataCompleta(data), quando(data, hoje), aviso, alerta);

  Bloco get bloco {
    final b = Bloco();
    final m = this.m;
    final t = _minha;
    final marcos = marcosDe(a, t);
    DateTime? em(String chave) {
      for (final x in marcos) {
        if (x.chave == chave) return x.em;
      }
      return null;
    }

    final sorteio = em('sorteio');
    final prazoForm = m?.prazoFormulario ?? em('form');
    List<Acao> formulario(String rotulo, {bool ouro = true}) =>
        m == null ? [] : [Acao(rotulo, '/formulario/${m.id}', ouro: ouro)];
    const outros = Acao('Ver outros acampamentos e eventos', '/', ouro: false);
    final rotuloPrazo = !a.evento && taxaDe(a, t) > 0
        ? 'Prazo do formulário e do pagamento'
        : 'Prazo do formulário';

    switch (situacao) {
      case Situacao.abertas:
        if (!logado) {
          final semInscricao = blocoSemInscricao(a, hoje, logado: false);
          b.titulo = semInscricao.titulo;
          b.texto = semInscricao.texto;
          b.acoes = [
            Acao(
              'Entrar para se inscrever',
              comVoltar(telaEntrar, telaDaAtividade(a.id, inscrever: true)),
            ),
          ];
          b.criarConta = true;
          break;
        }
        // Evento com faixa etária e a pessoa fora dela: aviso, sem botão.
        final fora = elegibilidade?[Trilha.participante];
        if (a.evento &&
            (fora?.codigo == 'fora_faixa_etaria' ||
                fora?.codigo == 'sem_nascimento')) {
          if (fora!.codigo == 'sem_nascimento') {
            b.titulo = 'Complete a data de nascimento para se inscrever.';
            b.texto = fora.mensagem ?? '';
          } else {
            b.titulo =
                'Este evento é para pessoas ${faixaNaFrase(a.idadeMinima, a.idadeMaxima)}.';
            b.texto =
                'Pela data de nascimento do seu cadastro, você não pode '
                'se inscrever. A idade é contada no primeiro dia do evento.';
          }
          break;
        }
        b.titulo = a.evento
            ? 'As inscrições estão abertas.'
            : 'Escolha como quer participar.';
        b.texto = !a.evento
            ? ''
            : a.temFormulario
            ? 'A vaga é de quem conclui a inscrição primeiro: depois de se inscrever, responda o formulário.'
            : 'A vaga é de quem se inscreve primeiro, enquanto houver vagas.';
        b.opcoes = opcoes;
      case Situacao.emBreve:
      case Situacao.encerradas:
        final semInscricao = blocoSemInscricao(a, hoje, logado: logado);
        b.titulo = semInscricao.titulo;
        b.texto = semInscricao.texto;
      case Situacao.inscrito:
        b
          ..tom = Tom.pend
          ..selo = 'Inscrito(a)'
          ..titulo = 'Inscrição feita. Agora é aguardar o sorteio.'
          ..texto =
              'Você concorre a uma das vagas de ${t == Trilha.servo ? 'servo' : 'campista'}. '
              'O resultado aparece aqui e no Início.'
          ..passo = _passo(
            t == Trilha.servo
                ? 'Sorteio de servos (previsto)'
                : 'Sorteio (previsto)',
            sorteio,
          );
      case Situacao.casalAguardando:
        b
          ..tom = Tom.espera
          ..selo = 'Aguardando cônjuge'
          ..titulo =
              'Falta ${m?.conjuge ?? 'seu cônjuge'} confirmar a inscrição do casal.'
          ..texto =
              'Quando entrar no app ou no site, aparece um aviso para confirmar. '
              'Enquanto não confirmar, vocês ainda não concorrem ao sorteio.'
          ..passo = _passo(
            'Sorteio (previsto)',
            sorteio,
            'Sem a confirmação até o sorteio, o casal fica de fora.',
            true,
          );
      case Situacao.casalConfirmar:
        b
          ..tom = Tom.espera
          ..selo = 'Falta você confirmar'
          ..titulo =
              '${m?.conjuge ?? 'Seu cônjuge'} inscreveu vocês dois como casal.'
          ..texto =
              'Confirme que está ciente para a inscrição valer. '
              'Sem isso, o casal não concorre ao sorteio.'
          ..passo = _passo(
            'Sorteio (previsto)',
            sorteio,
            'Dá para confirmar até a organização fazer o sorteio.',
            true,
          );
      case Situacao.casalNaoConfirmado:
        b
          ..tom = Tom.cinza
          ..selo = 'Casal não confirmado'
          ..titulo = 'A inscrição do casal não foi confirmada antes do sorteio.'
          ..texto = 'Por isso, vocês não concorreram às vagas.'
          ..acoes = [outros];
      case Situacao.naoSorteado:
        b
          ..tom = Tom.cinza
          ..selo = 'Não sorteado(a)'
          ..titulo = 'Desta vez você não foi sorteado(a).'
          ..texto = 'O sorteio já foi feito pela organização.'
          ..acoes = [outros];
      case Situacao.sorteado:
      case Situacao.indicado:
        final sorteado = situacao == Situacao.sorteado;
        b
          ..tom = Tom.ok
          ..selo = sorteado ? 'Sorteado(a)' : 'Indicado(a)'
          ..titulo = sorteado
              ? 'Você foi sorteado(a)! Falta responder o formulário.'
              : 'Você foi indicado(a) pela organização! Falta responder o formulário.'
          ..texto = (m?.temFormulario ?? false)
              ? 'Responda as perguntas da organização para garantir a vaga.'
              : 'A organização ainda está preparando o formulário. '
                    'Ele aparece aqui assim que estiver pronto.'
          ..passo = _passo(
            rotuloPrazo,
            prazoForm,
            'Quem não responde até o prazo perde a vaga.',
            true,
          )
          ..acoes = (m?.temFormulario ?? false)
              ? formulario('Responder formulário')
              : [];
      case Situacao.enviado:
        final passou = prazoForm != null && hoje.isAfter(prazoForm);
        b
          ..tom = Tom.ok
          ..selo = 'Formulário enviado'
          ..titulo = faltaPagar
              ? 'Formulário enviado. Falta o pagamento.'
              : 'Tudo certo! Sua vaga está garantida.'
          ..texto = prazoForm == null
              ? ''
              : passou
              ? 'O prazo para alterar as respostas terminou em ${dataCompleta(prazoForm)}.'
              : 'Você pode alterar as respostas até ${dataCompleta(prazoForm)}.'
          ..pagamento = true
          ..acoes = formulario(
            passou ? 'Ver formulário' : 'Ver ou editar formulário',
            ouro: false,
          );
      case Situacao.suplente:
        b
          ..tom = Tom.espera
          ..selo = 'Suplente'
          ..titulo = 'Você está na lista de suplentes.'
          ..texto =
              'Se alguém desistir ou perder o prazo, você pode ser chamado(a) '
              'para a vaga. Aí o formulário abre para você, com pelo menos 3 dias '
              'para responder e pagar. Enquanto estiver na fila, não precisa fazer nada.';
      case Situacao.correcao:
        b
          ..tom = Tom.espera
          ..selo = 'Correção pedida'
          ..titulo = 'A organização pediu uma correção no seu formulário.'
          ..texto =
              'Você pode mudar qualquer resposta. Depois, envie o formulário de novo.'
          ..motivo = m?.motivoOrganizacao == null
              ? null
              : Motivo(
                  m!.motivoOrganizacao!,
                  m.motivoEm == null
                      ? ''
                      : 'Pedido em ${dataCompleta(m.motivoEm!)}',
                )
          ..passo = _passo(
            'Prazo da correção',
            m?.prazoCorrecao,
            'Se não corrigir até lá, a inscrição é recusada e a vaga vai para outra pessoa.',
            true,
          )
          ..acoes = formulario('Corrigir formulário');
      case Situacao.cancelada:
        b
          ..tom = Tom.cancel
          ..selo = 'Cancelada pela organização'
          ..titulo = 'Sua inscrição foi cancelada pela organização.'
          ..motivo = m?.motivoOrganizacao == null
              ? null
              : Motivo(
                  m!.motivoOrganizacao!,
                  m.motivoEm == null
                      ? ''
                      : 'Cancelada em ${dataCompleta(m.motivoEm!)}',
                );
      case Situacao.recusada:
        b
          ..tom = Tom.cancel
          ..selo = 'Recusada'
          ..titulo = 'Sua inscrição foi recusada.'
          ..texto =
              '${m?.motivoOrganizacao ?? 'Correção não feita no prazo.'} '
              'A vaga foi para outra pessoa.';
      case Situacao.prazoForm:
        b
          ..tom = Tom.cancel
          ..selo = 'Prazo perdido'
          ..titulo = 'O prazo terminou e a vaga foi para outra pessoa.'
          ..texto = prazoForm != null
              ? 'O formulário não foi respondido até ${dataCompleta(prazoForm)}.'
              : 'O formulário não foi respondido no prazo.';
      case Situacao.prazoPag:
        final prazo = meuPrazoDePagamento;
        b
          ..tom = Tom.cancel
          ..selo = 'Prazo perdido'
          ..titulo = 'O prazo terminou e a vaga foi para outra pessoa.'
          ..texto = prazo != null
              ? 'O pagamento não foi feito até ${dataCompleta(prazo)}.'
              : 'O pagamento não foi feito no prazo.';
      case Situacao.retirado:
        b
          ..tom = Tom.cancel
          ..selo = 'Retirado do sorteio'
          ..titulo = 'Você não concorre mais a este sorteio.'
          ..texto =
              'A organização corrigiu dados do seu cadastro (data de '
              'nascimento, sexo ou cidade). Com eles, você não entra nas '
              'regras deste acampamento.';
      case Situacao.desistencia:
        b
          ..tom = Tom.cancel
          ..selo = 'Desistência'
          ..titulo = 'Você desistiu desta inscrição.'
          ..texto = 'A vaga foi liberada para outra pessoa.';
      case Situacao.evAndamento:
        b
          ..tom = Tom.espera
          ..selo = 'Inscrição em andamento'
          ..titulo = 'Falta responder o formulário para concluir a inscrição.'
          ..texto =
              'A vaga só fica garantida quando você enviar. '
              'Até lá, outras pessoas podem ocupar as vagas.'
          ..acoes = formulario('Responder e concluir a inscrição');
      case Situacao.evInscrito:
        final podeAlterar =
            (m?.temFormulario ?? false) &&
            prazoForm != null &&
            !hoje.isAfter(prazoForm);
        b
          ..tom = Tom.ok
          ..selo = 'Inscrito(a)'
          ..titulo = faltaPagar
              ? 'Inscrição concluída. Falta o pagamento.'
              : 'Inscrição concluída. Sua vaga está garantida.'
          ..texto = podeAlterar
              ? 'Você pode alterar as respostas até ${dataCompleta(prazoForm)}.'
              : ''
          ..pagamento = true
          ..acoes = (m?.temFormulario ?? false)
              ? formulario('Ver formulário', ouro: false)
              : [];
    }
    // Pagou adiantado (sorteado, suplente, em andamento…): a caixa mostra "Pago em".
    if (pago && !gratis && !b.fechado) b.pagamento = true;
    return b;
  }

  /// A caixa de pagamento dentro do bloco.
  CaixaPagamento get caixaPagamento {
    if (pago) {
      final pagoEm = m?.pagoEm;
      return CaixaPagamento(
        valor: reais(minhaTaxa),
        linha: vagaJaPaga
            ? 'Você entrou numa vaga que já estava paga: não precisa pagar.'
            : pagoEm != null
            ? 'Pago em ${dataCompleta(pagoEm)}.'
            : 'Pagamento confirmado.',
        selo: 'Pago',
        tom: Tom.ok,
      );
    }
    if (gratis) {
      return const CaixaPagamento(
        valor: 'Gratuito',
        linha: 'Não há pagamento.',
        selo: 'Sem pagamento',
        tom: Tom.ok,
      );
    }
    final prazo = meuPrazoDePagamento;
    final valor = reais(minhaTaxa);
    return CaixaPagamento(
      valor: valor,
      linha: prazo != null
          ? 'Pague $valor diretamente com a organização (dinheiro ou Pix) até '
                '${dataCompleta(prazo)}. Quem não paga no prazo perde a vaga.'
          : 'Pague $valor diretamente com a organização (dinheiro ou Pix). '
                'Quem não paga perde a vaga.',
      selo: 'Não pago',
      tom: Tom.espera,
    );
  }

  /// A linha do tempo da trilha principal, com o prazo da correção da pessoa.
  List<ItemCronograma> get cronograma {
    final itens = marcosDe(a, trilhaPrincipal);
    final m = this.m;
    if (situacao == Situacao.correcao && m?.prazoCorrecao != null) {
      final i = itens.indexWhere((x) => x.chave == 'form');
      itens.insert(
        i + 1,
        Marco(
          chave: 'corr',
          titulo: 'Prazo da sua correção',
          em: m!.prazoCorrecao,
          descricao: m.motivoEm != null
              ? 'Pedido pela organização em ${dataCompleta(m.motivoEm!)}.'
              : 'Pedido pela organização.',
          pessoal: true,
        ),
      );
    }
    return montarCronograma(itens, hoje, fechado: bloco.fechado);
  }

  /// "Pagamento até …" na seção Valores.
  String get prazoDosValoresDaPessoa {
    if (m == null && !a.evento) return prazoDosValores(a);
    final prazo = meuPrazoDePagamento;
    return !gratis && prazo != null ? dataCompleta(prazo) : '';
  }

  /// A nota embaixo dos valores.
  String get notaDosValores {
    if (gratis) return 'Não há pagamento.';
    if (pago) return '';
    const direto =
        'O pagamento é feito diretamente com a organização, em dinheiro ou Pix.';
    if (m == null) return situacao == Situacao.encerradas ? '' : direto;
    final prazo = meuPrazoDePagamento;
    if (situacao == Situacao.prazoPag && prazo != null) {
      return 'O prazo de pagamento terminou em ${dataCompleta(prazo)}.';
    }
    if (bloco.fechado) return 'Esta inscrição não tem pagamento.';
    if (situacao == Situacao.enviado || situacao == Situacao.evInscrito) {
      return 'Pague diretamente com a organização, em dinheiro ou Pix.';
    }
    return '$direto O prazo vale depois que você '
        '${a.evento ? 'concluir a inscrição' : 'enviar o formulário'}.';
  }

  /// O selo "Pago" da seção Valores (vazio = não mostra).
  String get seloPagoDosValores {
    if (!pago || gratis) return '';
    if (vagaJaPaga) return 'Vaga já paga';
    final pagoEm = m?.pagoEm;
    return pagoEm != null ? 'Pago em ${dataCompleta(pagoEm)}' : 'Pago';
  }

  /// Fase da atividade (selo do topo).
  Fase get fase => faseDaAtividade(a.datas, hoje);
}

class CaixaPagamento {
  const CaixaPagamento({
    required this.valor,
    required this.linha,
    required this.selo,
    required this.tom,
  });

  final String valor;
  final String linha;
  final String selo;
  final Tom tom;
}

/// O que a janela "Confirmar inscrição" pede.
class PedidosDaJanela {
  const PedidosDaJanela({required this.conjuge, required this.endereco});

  /// CPF do cônjuge: campista no acampamento de Casais, ou quem é casado.
  final bool conjuge;

  /// Cidade e CEP: só quando o cadastro ainda não tem.
  final bool endereco;
}

PedidosDaJanela pedidosDaJanela({
  required Atividade atividade,
  required Trilha trilha,
  required String? estadoCivil,
  required bool temCidade,
}) {
  final casais = atividade.soCasais || atividade.publicoAlvo == 'Casais';
  final casado = estadoCivil == 'Casado' || estadoCivil == 'União estável';
  return PedidosDaJanela(
    conjuge: (casais && trilha != Trilha.servo) || casado,
    endereco: !temCidade,
  );
}

/// A frase da janela "Confirmar inscrição".
String fraseDaJanela(Atividade a, Trilha t) {
  if (a.evento) {
    return a.temFormulario
        ? 'Depois de confirmar, responda o formulário: a vaga só fica garantida quando você enviar.'
        : 'A vaga é sua assim que você confirmar, enquanto houver vagas.';
  }
  DateTime? sorteio;
  for (final x in marcosDe(a, t)) {
    if (x.chave == 'sorteio') sorteio = x.em;
  }
  if (t == Trilha.servo) {
    return sorteio != null
        ? 'O sorteio de servos está previsto para ${dataCompleta(sorteio)}.'
        : 'Se houver mais inscritos do que vagas, haverá sorteio de servos.';
  }
  return sorteio != null
      ? 'Você vai concorrer ao sorteio previsto para ${dataCompleta(sorteio)}.'
      : 'Você vai concorrer ao sorteio das vagas.';
}

/// O aviso depois de confirmar, conforme o status que o servidor devolveu.
String avisoDepoisDeInscrever(String? status, {required bool evento}) =>
    switch (status) {
      'Inscrição em andamento' =>
        'Inscrição iniciada. Falta responder o formulário.',
      'Aguardando cônjuge' =>
        'Inscrição feita! Agora falta seu cônjuge confirmar.',
      _ =>
        evento
            ? 'Inscrição feita!'
            : 'Inscrição feita! Agora é aguardar o sorteio.',
    };
