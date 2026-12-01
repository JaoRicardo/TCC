import 'package:app_acamp/regras/fase_atividade.dart';
import 'package:flutter_test/flutter_test.dart';

// Mesmos casos de front-acamp/src/lib/faseAtividade.test.ts.
DateTime dia(int d, int m, [int a = 2026, int h = 12, int min = 0]) =>
    DateTime(a, m, d, h, min);

/// Acampamento de 15 a 17/01/2027: inscrição 01/12–10/12, sorteio previsto 15/12.
DatasDaAtividade acampamento({bool sorteioRealizado = false}) =>
    DatasDaAtividade(
      acampamento: true,
      inicio: dia(15, 1, 2027, 0),
      fim: dia(17, 1, 2027, 0),
      inscricao: Periodo(
        de: dia(1, 12, 2026, 0),
        ate: dia(10, 12, 2026, 23, 59),
      ),
      inscricaoServo: Periodo(
        de: dia(1, 12, 2026, 0),
        ate: dia(20, 12, 2026, 23, 59),
      ),
      sorteio: dia(15, 12, 2026, 0),
      sorteioRealizado: sorteioRealizado,
    );

void main() {
  group('faseDaAtividade — acampamento', () {
    final casos = <(String, DateTime, bool, Fase)>[
      ('antes da inscrição abrir', dia(25, 11), false, Fase.emBreve),
      (
        'no primeiro minuto da inscrição',
        dia(1, 12, 2026, 0),
        false,
        Fase.abertas,
      ),
      (
        'no último minuto da inscrição',
        dia(10, 12, 2026, 23, 59),
        false,
        Fase.abertas,
      ),
      (
        'inscrição fechou, sorteio não feito',
        dia(11, 12),
        false,
        Fase.aguardandoSorteio,
      ),
      (
        'passou a data prevista e o sorteio ainda não foi feito',
        dia(20, 12),
        false,
        Fase.aguardandoSorteio,
      ),
      ('sorteio feito', dia(11, 12), true, Fase.inscricoesEncerradas),
      ('no primeiro dia (00h00)', dia(15, 1, 2027, 0), false, Fase.acontecendo),
      (
        'no último dia à noite',
        dia(17, 1, 2027, 23, 0),
        true,
        Fase.acontecendo,
      ),
      (
        'no dia seguinte ao último',
        dia(18, 1, 2027, 0, 1),
        true,
        Fase.encerrado,
      ),
    ];
    for (final (nome, agora, feito, fase) in casos) {
      test('$nome → ${fase.name}', () {
        expect(
          faseDaAtividade(acampamento(sorteioRealizado: feito), agora),
          fase,
        );
      });
    }

    test(
      'sem data de fim da inscrição, ainda não abriu (igual ao servidor)',
      () {
        final d = DatasDaAtividade(
          acampamento: true,
          inicio: dia(15, 1, 2027, 0),
          inscricao: Periodo(de: dia(1, 12)),
        );
        expect(faseDaAtividade(d, dia(5, 12)), Fase.emBreve);
      },
    );
  });

  group('faseDaAtividade — evento', () {
    final evento = DatasDaAtividade(
      acampamento: false,
      inicio: dia(20, 12, 2026, 0),
      fim: dia(20, 12, 2026, 0),
      inscricao: Periodo(
        de: dia(1, 12, 2026, 0),
        ate: dia(18, 12, 2026, 23, 59),
      ),
    );
    test('evento nunca fica "Aguardando sorteio"', () {
      expect(faseDaAtividade(evento, dia(19, 12)), Fase.inscricoesEncerradas);
    });
    test('evento de um dia: acontecendo no dia, encerrado depois', () {
      expect(faseDaAtividade(evento, dia(20, 12, 2026, 22)), Fase.acontecendo);
      expect(faseDaAtividade(evento, dia(21, 12, 2026, 0, 1)), Fase.encerrado);
    });
  });

  group('datasDaAtividade (formato da API)', () {
    test('evento sem fim de inscrição: vale até começar', () {
      final d = datasDaAtividade({
        'tipo': 'Evento',
        'inicioEvento': '2026-12-20T00:00',
        'inicioInscricoes': '2026-12-01T00:00',
      });
      expect(d.inscricao.ate, DateTime(2026, 12, 20));
      expect(d.fim, d.inicio);
    });
    test('acampamento sem fim de inscrição: fica sem fim', () {
      final d = datasDaAtividade({
        'tipo': 'Acampamento',
        'inicioEvento': '2027-01-15T00:00',
        'sorteioCampistasRealizado': 1,
      });
      expect(d.inscricao.ate, isNull);
      expect(d.sorteioRealizado, isTrue);
    });
    test('servo usa as datas da inscrição de servo do acampamento', () {
      final d = datasDaAtividade({
        'tipo': 'Acampamento',
        'inicioInscricoesServos': '2026-12-01T00:00',
        'fimInscricoesServos': '2026-12-20T23:59',
      });
      expect(d.inscricaoServo!.ate, DateTime(2026, 12, 20, 23, 59));
    });
  });

  group('inscrições de servo', () {
    test('servo ainda pode se inscrever depois da de campista fechar', () {
      final agora = dia(15, 12);
      expect(algumaInscricaoAberta(acampamento(), agora), isTrue);
      final fase = faseDaAtividade(acampamento(), agora);
      expect(
        servosAbertosAte(acampamento(), fase, agora),
        dia(20, 12, 2026, 23, 59),
      );
    });
    test(
      'enquanto a de campista está aberta, a linha de servo não aparece',
      () {
        expect(
          servosAbertosAte(acampamento(), Fase.abertas, dia(5, 12)),
          isNull,
        );
      },
    );
    test('depois de tudo fechar, ninguém se inscreve', () {
      expect(algumaInscricaoAberta(acampamento(), dia(21, 12)), isFalse);
    });
  });

  group('fraseAcontece', () {
    final agora = dia(25, 11);
    DatasDaAtividade com(DateTime? inicio, DateTime? fim) => DatasDaAtividade(
      acampamento: true,
      inicio: inicio,
      fim: fim,
      inscricao: const Periodo(),
    );
    test('vários dias no mesmo mês', () {
      expect(
        fraseAcontece(
          com(dia(12, 12, 2026, 0), dia(14, 12, 2026, 0)),
          Fase.emBreve,
          agora,
        ),
        'Acontece de 12/12 a 14/12',
      );
    });
    test('em outro ano mostra o ano', () {
      expect(
        fraseAcontece(acampamento(), Fase.emBreve, agora),
        'Acontece de 15/01 a 17/01/2027',
      );
    });
    test('um dia só', () {
      final d = com(dia(12, 12, 2026, 0), dia(12, 12, 2026, 0));
      expect(fraseAcontece(d, Fase.emBreve, agora), 'Acontece em 12/12');
      expect(fraseAcontece(d, Fase.acontecendo, agora), 'Acontece hoje');
    });
    test('sem data', () {
      expect(
        fraseAcontece(com(null, null), Fase.emBreve, agora),
        'Data a definir',
      );
    });
  });
}
