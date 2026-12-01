import 'package:app_acamp/modelos/atividade.dart';
import 'package:app_acamp/modelos/inscricao.dart';
import 'package:app_acamp/regras/bloco_inscricao.dart';
import 'package:app_acamp/regras/detalhes_atividade.dart';
import 'package:app_acamp/regras/estado_civil.dart';
import 'package:flutter_test/flutter_test.dart';

/// Acampamento Juvenil 15–17/01/2027: campista 01/12–10/12 (R$ 150), servo
/// 01/12–20/12 (gratuito), sorteio previsto 15/12, prazo do formulário 30/12.
Atividade acampamento([Map<String, dynamic> mudar = const {}]) =>
    Atividade.fromJson({
      'id': 1,
      'tipo': 'Acampamento',
      'nome': 'Acampamento Juvenil',
      'categoria': {'nome': 'Juvenil', 'soCasais': false},
      'inicioEvento': '2027-01-15T00:00',
      'fimEvento': '2027-01-17T00:00',
      'inicioInscricoes': '2026-12-01T00:00',
      'fimInscricoes': '2026-12-10T23:59',
      'inicioInscricoesServos': '2026-12-01T00:00',
      'fimInscricoesServos': '2026-12-20T23:59',
      'inicioSorteio': '2026-12-15T00:00',
      'prazoFormularioCampista': '2026-12-30T23:59',
      'taxaParticipante': 150,
      'taxaServo': 0,
      'prazoPagamentoParticipante': '2026-12-30T23:59',
      ...mudar,
    });

Atividade evento([Map<String, dynamic> mudar = const {}]) =>
    Atividade.fromJson({
      'id': 2,
      'tipo': 'Evento',
      'nome': 'Noite de louvor',
      'inicioEvento': '2026-12-20T00:00',
      'fimEvento': '2026-12-20T00:00',
      'inicioInscricoes': '2026-12-01T00:00',
      'fimInscricoes': '2026-12-18T23:59',
      'taxaParticipante': 20,
      'prazoPagamentoParticipante': '2026-12-19T23:59',
      'idadeMinima': 18,
      'idadeMaxima': 35,
      ...mudar,
    });

MinhaInscricao insc(String status, [Map<String, dynamic> mudar = const {}]) =>
    MinhaInscricao.fromJson({
      'id': 9,
      'tipo': 'Campista',
      'status': status,
      'temFormulario': true,
      'activity': {
        'id': 1,
        'nome': 'Acampamento Juvenil',
        'tipo': 'Acampamento',
      },
      ...mudar,
    });

DateTime dia(int d, int m, [int a = 2026]) => DateTime(a, m, d, 12);

SuaInscricao sua({
  Atividade? atividade,
  MinhaInscricao? inscricao,
  Map<Trilha, Elegibilidade>? elegibilidade,
  bool logado = true,
  DateTime? hoje,
}) => SuaInscricao(
  atividade: atividade ?? acampamento(),
  inscricao: inscricao,
  elegibilidade: elegibilidade,
  logado: logado,
  hoje: hoje ?? dia(5, 12),
);

void main() {
  group('sem inscrição', () {
    test('visitante: botão de entrar que volta para a inscrição', () {
      final b = sua(logado: false).bloco;
      expect(b.acoes.single.rotulo, 'Entrar para se inscrever');
      expect(
        b.acoes.single.destino,
        '/entrar?voltar=%2Fatividade%2F1%3Finscrever%3D1',
      );
      expect(b.criarConta, isTrue);
    });

    test('logado: as duas opções, com o motivo de quem não pode', () {
      final s = sua(
        elegibilidade: {
          Trilha.campista: const Elegibilidade(
            pode: false,
            codigo: 'ja_campista',
          ),
          Trilha.servo: const Elegibilidade(pode: true),
        },
      );
      final b = s.bloco;
      expect(b.titulo, 'Escolha como quer participar.');
      final campista = b.opcoes!.first;
      expect(campista.pode, isFalse);
      expect(
        campista.porque,
        'Você já foi campista em Juvenil: aqui só pode se inscrever como servo(a).',
      );
      final servo = b.opcoes!.last;
      expect(servo.pode, isTrue);
      expect(servo.botao, 'Inscrever-se como Servo');
      expect(servo.prazo, 'Inscrições até 20/12/2026.');
      // A linha do tempo passa a ser a de servo.
      expect(s.trilhaPrincipal, Trilha.servo);
    });

    test('opção fora do período diz quando abre', () {
      final b = sua(hoje: dia(15, 12)).bloco;
      expect(b.opcoes!.first.pode, isFalse);
      expect(
        b.opcoes!.first.porque,
        'Inscrições para campistas: de 01/12 a 10/12.',
      );
      expect(b.opcoes!.last.pode, isTrue);
    });

    test('evento fora da faixa etária: aviso sem botão', () {
      final b = sua(
        atividade: evento(),
        elegibilidade: {
          Trilha.participante: const Elegibilidade(
            pode: false,
            codigo: 'fora_faixa_etaria',
          ),
        },
      ).bloco;
      expect(b.titulo, 'Este evento é para pessoas de 18 a 35 anos.');
      expect(b.opcoes, isNull);
    });
  });

  group('situações', () {
    test('inscrito aguardando o sorteio', () {
      final b = sua(inscricao: insc('Inscrito')).bloco;
      expect(b.tom, Tom.pend);
      expect(b.passo!.rotulo, 'Sorteio (previsto)');
      expect(b.passo!.data, '15/12/2026');
      expect(b.passo!.relativo, 'em 10 dias');
    });

    test('não sorteado fica cinza e fecha o cronograma', () {
      final s = sua(
        inscricao: insc('Inscrito', {'naoSorteado': true}),
        hoje: dia(16, 12),
      );
      expect(s.situacao, Situacao.naoSorteado);
      expect(s.bloco.fechado, isTrue);
      expect(s.cronograma.where((x) => x.proximo), isEmpty);
    });

    test('sorteado com formulário pronto: botão para responder', () {
      final b = sua(
        inscricao: insc('Sorteado', {'prazoFormulario': '2027-01-02T23:59'}),
      ).bloco;
      expect(b.titulo, 'Você foi sorteado(a)! Falta responder o formulário.');
      expect(b.acoes.single.destino, '/formulario/9');
      expect(b.passo!.rotulo, 'Prazo do formulário e do pagamento');
      expect(
        b.passo!.data,
        '02/01/2027',
      ); // o prazo da pessoa vence o da trilha
    });

    test('sorteado sem formulário montado: sem botão', () {
      final b = sua(
        inscricao: insc('Sorteado', {'temFormulario': false}),
      ).bloco;
      expect(b.acoes, isEmpty);
      expect(b.texto, contains('ainda está preparando'));
    });

    test('formulário enviado e falta pagar', () {
      final s = sua(
        inscricao: insc('Formulário Enviado', {
          'pagamento': {
            'valor': 150,
            'situacao': 'nao_pago',
            'precisaPagar': true,
            'prazo': '2027-01-03',
          },
        }),
        hoje: dia(20, 12),
      );
      final b = s.bloco;
      expect(b.titulo, 'Formulário enviado. Falta o pagamento.');
      expect(b.pagamento, isTrue);
      expect(s.caixaPagamento.selo, 'Não pago');
      expect(s.caixaPagamento.linha, contains('até 03/01/2027'));
      expect(b.acoes.single.rotulo, 'Ver ou editar formulário');
    });

    test('pago: caixa e selo dos valores', () {
      final s = sua(
        inscricao: insc('Formulário Enviado', {
          'isPago': true,
          'pagoEm': '2026-12-21',
        }),
      );
      expect(s.bloco.titulo, 'Tudo certo! Sua vaga está garantida.');
      expect(s.caixaPagamento.linha, 'Pago em 21/12/2026.');
      expect(s.seloPagoDosValores, 'Pago em 21/12/2026');
      expect(s.notaDosValores, '');
    });

    test('correção pedida: motivo, prazo e o marco pessoal no cronograma', () {
      final s = sua(
        inscricao: insc('Correção pedida', {
          'motivoOrganizacao': 'Envie o documento legível',
          'motivoEm': '2026-12-20T10:00',
          'prazoCorrecao': '2026-12-27T23:59',
        }),
        hoje: dia(21, 12),
      );
      final b = s.bloco;
      expect(b.motivo!.texto, 'Envie o documento legível');
      expect(b.motivo!.rodape, 'Pedido em 20/12/2026');
      expect(b.acoes.single.rotulo, 'Corrigir formulário');
      final corr = s.cronograma.firstWhere((x) => x.marco.chave == 'corr');
      expect(corr.etiqueta, 'Sua correção');
      expect(corr.destaque, isTrue);
      expect(corr.relativo, 'Daqui a 6 dias');
    });

    test('prazo perdido por não pagar', () {
      final s = sua(
        inscricao: insc('Prazo Perdido', {'perdeuPor': 'pagamento'}),
      );
      expect(s.situacao, Situacao.prazoPag);
      expect(s.bloco.texto, 'O pagamento não foi feito até 30/12/2026.');
      expect(s.notaDosValores, 'O prazo de pagamento terminou em 30/12/2026.');
    });

    test('casal: quem confirma e quem espera', () {
      expect(
        sua(
          inscricao: insc('Aguardando cônjuge', {
            'casal': {'conjuge': 'Ana', 'euConfirmo': true},
          }),
        ).bloco.titulo,
        'Ana inscreveu vocês dois como casal.',
      );
      expect(
        sua(
          inscricao: insc('Aguardando cônjuge', {
            'casal': {'conjuge': 'Ana', 'euConfirmo': false},
          }),
        ).bloco.titulo,
        'Falta Ana confirmar a inscrição do casal.',
      );
    });

    test('evento em andamento e concluído', () {
      final andamento = sua(
        atividade: evento(),
        inscricao: insc('Inscrição em andamento', {
          'tipo': 'Participante',
          'activity': {'id': 2, 'tipo': 'Evento'},
        }),
      ).bloco;
      expect(andamento.acoes.single.rotulo, 'Responder e concluir a inscrição');
      final concluido = sua(
        atividade: evento(),
        inscricao: insc('Inscrito', {
          'tipo': 'Participante',
          'temFormulario': false,
          'activity': {'id': 2, 'tipo': 'Evento'},
        }),
      );
      expect(concluido.situacao, Situacao.evInscrito);
      expect(concluido.bloco.titulo, 'Inscrição concluída. Falta o pagamento.');
      expect(concluido.comoTexto, ' · Participante');
    });

    test('servo inscrito: trilha e valores de servo', () {
      final s = sua(inscricao: insc('Inscrito', {'tipo': 'Servo'}));
      expect(s.trilhaInscrita, Trilha.servo);
      expect(s.gratis, isTrue);
      expect(s.notaDosValores, 'Não há pagamento.');
    });
  });

  group('janela "Confirmar inscrição"', () {
    test('Casais pede o CPF do cônjuge ao campista, não ao servo', () {
      final casais = acampamento({
        'categoria': {'nome': 'Casais', 'soCasais': true},
      });
      expect(
        pedidosDaJanela(
          atividade: casais,
          trilha: Trilha.campista,
          estadoCivil: 'Casado',
          temCidade: true,
        ).conjuge,
        isTrue,
      );
      expect(
        pedidosDaJanela(
          atividade: casais,
          trilha: Trilha.servo,
          estadoCivil: 'Solteiro',
          temCidade: true,
        ).conjuge,
        isFalse,
      );
    });
    test('casado sempre informa o cônjuge (o servidor exige)', () {
      expect(
        pedidosDaJanela(
          atividade: acampamento(),
          trilha: Trilha.servo,
          estadoCivil: 'União estável',
          temCidade: true,
        ).conjuge,
        isTrue,
      );
    });
    test('sem cidade no cadastro, pede o endereço', () {
      expect(
        pedidosDaJanela(
          atividade: evento(),
          trilha: Trilha.participante,
          estadoCivil: null,
          temCidade: false,
        ).endereco,
        isTrue,
      );
    });
    test('frases e aviso', () {
      expect(
        fraseDaJanela(acampamento(), Trilha.campista),
        'Você vai concorrer ao sorteio previsto para 15/12/2026.',
      );
      expect(
        fraseDaJanela(evento(), Trilha.participante),
        'A vaga é sua assim que você confirmar, enquanto houver vagas.',
      );
      expect(
        avisoDepoisDeInscrever('Aguardando cônjuge', evento: false),
        'Inscrição feita! Agora falta seu cônjuge confirmar.',
      );
      expect(
        avisoDepoisDeInscrever('Inscrito', evento: true),
        'Inscrição feita!',
      );
    });
  });

  test('estado civil no gênero de quem lê', () {
    expect(estadoCivilNoGenero('Casado', 'F'), 'Casada');
    expect(estadoCivilNoGenero('Casado', 'M'), 'Casado');
    expect(estadoCivilNoGenero('União estável', 'F'), 'União estável');
  });
}
