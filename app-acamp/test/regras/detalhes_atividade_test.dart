import 'package:app_acamp/modelos/atividade.dart';
import 'package:app_acamp/regras/detalhes_atividade.dart';
import 'package:app_acamp/regras/inicio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Acampamento como a API manda: 15 a 17/01/2027, inscrições de campista
/// 01/12–10/12 e de servo 01/12–20/12, sorteio previsto 15/12.
Atividade acampamento([Map<String, dynamic> mudar = const {}]) =>
    Atividade.fromJson({
      'id': 1,
      'tipo': 'Acampamento',
      'nome': 'Acampamento Juvenil',
      'local': 'Chácara',
      'categoria': {'nome': 'Juvenil', 'soCasais': false},
      'inicioEvento': '2027-01-15T00:00',
      'fimEvento': '2027-01-17T00:00',
      'inicioInscricoes': '2026-12-01T00:00',
      'fimInscricoes': '2026-12-10T23:59',
      'inicioInscricoesServos': '2026-12-01T00:00',
      'fimInscricoesServos': '2026-12-20T23:59',
      'inicioSorteio': '2026-12-15T00:00',
      'inicioSorteioServo': '2026-12-22T00:00',
      'prazoFormularioCampista': '2026-12-30T23:59',
      'prazoFormularioServo': '2027-01-05T23:59',
      'taxaParticipante': 150,
      'taxaServo': 0,
      'prazoPagamentoParticipante': '2026-12-30T23:59',
      'vagasSorteioHomem': 10,
      'vagasSorteioMulher': 8,
      'vagasSorteioCasal': 0,
      'editalEvento': '/#',
      'termoAutorizacao': '/#',
      ...mudar,
    });

/// Evento de um dia (20/12/2026), sem fim de inscrição cadastrado.
Atividade evento([Map<String, dynamic> mudar = const {}]) =>
    Atividade.fromJson({
      'id': 2,
      'tipo': 'Evento',
      'nome': 'Noite de louvor',
      'local': 'Igreja',
      'inicioEvento': '2026-12-20T00:00',
      'fimEvento': '2026-12-20T00:00',
      'inicioInscricoes': '2026-12-01T00:00',
      'fimInscricoes': null,
      'taxaParticipante': 20,
      'prazoPagamentoParticipante': '2026-12-19T23:59',
      'vagasTotais': 50,
      ...mudar,
    });

DateTime dia(int d, int m, [int a = 2026, int h = 12]) => DateTime(a, m, d, h);

void main() {
  group('marcos', () {
    test(
      'campista: inscrição, sorteio, prazo do formulário e pagamento, acampamento',
      () {
        final m = marcosDe(acampamento(), Trilha.campista);
        expect(m.map((x) => x.chave), ['insc', 'sorteio', 'form', 'ativ']);
        expect(m[2].titulo, 'Prazo do formulário e do pagamento');
        expect(m[2].descricao, contains('R\$ 150,00'));
      },
    );
    test('servo gratuito: só "Prazo do formulário"', () {
      final m = marcosDe(acampamento(), Trilha.servo);
      expect(
        m.firstWhere((x) => x.chave == 'form').titulo,
        'Prazo do formulário',
      );
      expect(m.first.titulo, 'Inscrições para servir');
    });
    test('etapa sem data não entra', () {
      final m = marcosDe(acampamento({'inicioSorteio': null}), Trilha.campista);
      expect(m.map((x) => x.chave), isNot(contains('sorteio')));
    });
    test('evento: inscrição sem fim vale até o evento começar', () {
      final m = marcosDe(evento(), Trilha.participante);
      expect(m.map((x) => x.chave), ['insc', 'pag', 'ativ']);
      expect(m.first.semFim, isTrue);
      expect(m.first.ate, DateTime(2026, 12, 20));
    });
  });

  group('cronograma', () {
    test('durante a inscrição: ela é "Agora" e nada é "Próximo"', () {
      final c = montarCronograma(
        marcosDe(acampamento(), Trilha.campista),
        dia(5, 12),
      );
      expect(c[0].estado, EstadoMarco.agora);
      expect(c[0].etiqueta, 'Agora');
      expect(c[0].relativo, 'Termina em 5 dias');
      expect(c[0].dia, '1 dez – 10 dez');
      expect(c[0].descricao, startsWith('De 01/12/2026 até 10/12/2026.'));
      expect(c.where((x) => x.proximo), isEmpty);
    });
    test('entre etapas: a próxima é destacada', () {
      final c = montarCronograma(
        marcosDe(acampamento(), Trilha.campista),
        dia(12, 12),
      );
      expect(c[0].estado, EstadoMarco.passou);
      expect(c[1].proximo, isTrue);
      expect(c[1].etiqueta, 'Próximo');
      expect(c[1].relativo, 'Daqui a 3 dias');
      expect(c[1].dia, '15 dez');
      expect(c.last.ultimo, isTrue);
    });
    test('acampamento: período por extenso', () {
      final c = montarCronograma(
        marcosDe(acampamento(), Trilha.campista),
        dia(12, 12),
      );
      expect(c.last.descricao, '15 a 17 de janeiro de 2027. Chácara.');
    });
    test('evento sem fim de inscrição', () {
      final c = montarCronograma(
        marcosDe(evento(), Trilha.participante),
        dia(5, 12),
      );
      expect(c[0].dia, 'desde 1 dez');
      expect(c[0].descricao, startsWith('De 01/12/2026 até o evento começar.'));
    });
    test('fechado: ninguém é "Próximo"', () {
      final c = montarCronograma(
        marcosDe(acampamento(), Trilha.campista),
        dia(12, 12),
        fechado: true,
      );
      expect(c.where((x) => x.proximo), isEmpty);
    });
  });

  test('resumo da outra trilha', () {
    final r = resumoDaTrilha(acampamento(), Trilha.servo, dia(12, 12));
    expect(r.first.quando, '01/12 a 20/12');
    expect(r.first.passou, isFalse);
    expect(
      frasePeriodoDaTrilha(acampamento(), Trilha.servo),
      'Inscrições para servir: de 01/12 a 20/12.',
    );
  });

  group('vagas, valores e documentos', () {
    test('vagas do sorteio de campistas', () {
      expect(
        textoDasVagas(acampamento()),
        '18 no sorteio de campistas (10 homens e 8 mulheres)',
      );
      expect(
        textoDasVagas(
          acampamento({
            'vagasSorteioHomem': 0,
            'vagasSorteioMulher': 0,
            'vagasSorteioCasal': 1,
          }),
        ),
        '2 no sorteio de campistas (1 casal)',
      );
      expect(textoDasVagas(evento()), '50');
      expect(textoDasVagas(evento({'vagasTotais': 0})), '');
    });
    test('valores por trilha e prazo de pagamento', () {
      expect(valoresDa(acampamento()).map((l) => '${l.quem}: ${l.valor}'), [
        'Campista: R\$ 150,00',
        'Servo(a): Gratuito',
      ]);
      expect(prazoDosValores(acampamento()), '30/12/2026 (campistas)');
      expect(prazoDosValores(evento()), '19/12/2026');
    });
    test('nota dos valores', () {
      expect(
        notaDosValoresSemInscricao(acampamento(), dia(5, 12)),
        contains('diretamente com a organização'),
      );
      expect(notaDosValoresSemInscricao(acampamento(), dia(25, 12)), '');
      expect(
        notaDosValoresSemInscricao(
          acampamento({'taxaParticipante': 0}),
          dia(5, 12),
        ),
        'Não há pagamento.',
      );
    });
    test('documentos: "#" é sem arquivo', () {
      expect(documentosDa(acampamento()), isEmpty);
      final d = documentosDa(
        acampamento({
          'editalEvento': '/uploads/edital.pdf',
          'editalTamanho': 350 * 1024,
        }),
      );
      expect(d.single.nome, 'Edital do acampamento');
      expect(d.single.info, 'PDF · 350 KB');
      expect(documentosDa(evento({'editalEvento': '/uploads/x.pdf'})), isEmpty);
    });
  });

  group('bloco sem inscrição', () {
    test('visitante com inscrições abertas', () {
      final b = blocoSemInscricao(acampamento(), dia(5, 12), logado: false);
      expect(b.titulo, 'As inscrições estão abertas até 10/12/2026.');
      expect(b.texto, contains('entre na sua conta'));
    });
    test('só a de servo aberta: mostra o fim dela', () {
      final b = blocoSemInscricao(acampamento(), dia(15, 12), logado: false);
      expect(b.titulo, 'As inscrições estão abertas até 20/12/2026.');
    });
    test('antes de abrir', () {
      final b = blocoSemInscricao(acampamento(), dia(20, 11), logado: false);
      expect(b.titulo, 'As inscrições ainda não abriram.');
      expect(
        b.texto,
        'Para campistas, abrem em 01/12/2026. Para servos, em 01/12/2026. Volte nessas datas para se inscrever.',
      );
    });
    test('depois de fechar, aguardando o sorteio', () {
      final b = blocoSemInscricao(acampamento(), dia(25, 12), logado: false);
      expect(b.titulo, 'As inscrições terminaram.');
      expect(
        b.texto,
        'Para campistas, terminaram em 10/12/2026. Para servos, em 20/12/2026. '
        'O sorteio de campistas está previsto para 15/12/2026.',
      );
    });
    test('evento que já começou', () {
      final b = blocoSemInscricao(
        evento(),
        dia(20, 12, 2026, 10),
        logado: false,
      );
      expect(b.texto, 'O evento já começou.');
    });
  });

  group('Início', () {
    test(
      'esconde o que já acabou e ordena pela criação, mais nova primeiro',
      () {
        final lista = [
          acampamento({'id': 1, 'criadoEm': '2026-09-10T10:00:00'}),
          evento({'id': 2, 'criadoEm': '2026-11-20T10:00:00'}),
          evento({
            'id': 3,
            'criadoEm': '2026-11-25T10:00:00',
            'inicioEvento': '2026-11-01T00:00',
            'fimEvento': '2026-11-01T00:00',
          }),
        ];
        final inicio = atividadesDoInicio(lista, dia(28, 11));
        expect(inicio.map((a) => a.id), [2, 1]);
        expect(doFiltro(FiltroInicio.acampamentos, inicio).map((a) => a.id), [
          1,
        ]);
        expect(doFiltro(FiltroInicio.eventos, inicio).map((a) => a.id), [2]);
      },
    );
  });

  test('público do cartão', () {
    expect(acampamento().publico, 'Juvenil');
    expect(evento({'targetAudience': 'Geral'}).publico, 'Todos');
    expect(evento({'targetAudience': ''}).publico, isNull);
  });
}
