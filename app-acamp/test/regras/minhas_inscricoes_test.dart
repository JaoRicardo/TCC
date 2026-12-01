import 'package:app_acamp/modelos/inscricao.dart';
import 'package:app_acamp/regras/bloco_inscricao.dart';
import 'package:app_acamp/regras/minhas_inscricoes.dart';
import 'package:flutter_test/flutter_test.dart';

MinhaInscricao insc(String status, [Map<String, dynamic> mudar = const {}]) =>
    MinhaInscricao.fromJson({
      'id': status.hashCode,
      'tipo': 'Campista',
      'status': status,
      'temFormulario': true,
      'activity': {'id': 1, 'nome': 'Acampamento', 'tipo': 'Acampamento'},
      ...mudar,
    });

void main() {
  group('aviso do cartão', () {
    test('falta pagar vence o resto', () {
      final a = avisoDoCartao(
        insc('Formulário Enviado', {
          'pagamento': {
            'valor': 150,
            'situacao': 'nao_pago',
            'precisaPagar': true,
            'prazo': '2027-01-03',
          },
        }),
      );
      expect(a.tom, Tom.espera);
      expect(a.texto, 'Falta o pagamento · pague até 03/01');
    });
    test('vaga garantida com a data do pagamento', () {
      expect(
        avisoDoCartao(
          insc('Formulário Enviado', {'pagoEm': '2026-12-21'}),
        ).texto,
        'Vaga garantida · pago em 21/12',
      );
    });
    test('suplente que pagou adiantado mostra a data', () {
      expect(
        avisoDoCartao(insc('Suplente', {'pagoEm': '2026-12-21'})).texto,
        'Você está inscrito(a) · Suplente · pago em 21/12',
      );
    });
    test('encerradas e acampamento aguardando o sorteio', () {
      expect(avisoDoCartao(insc('Recusada')).tom, Tom.cancel);
      expect(
        avisoDoCartao(insc('Inscrito')).texto,
        'Você está inscrito(a) · aguardando o sorteio',
      );
      expect(
        avisoDoCartao(insc('Inscrito', {'naoSorteado': true})).tom,
        Tom.cinza,
      );
    });
    test('evento inscrito é vaga garantida', () {
      expect(
        avisoDoCartao(
          insc('Inscrito', {
            'activity': {'id': 2, 'tipo': 'Evento'},
          }),
        ).forte,
        'Vaga garantida',
      );
    });
    test('casal', () {
      expect(
        avisoDoCartao(
          insc('Aguardando cônjuge', {
            'casal': {'euConfirmo': true},
          }),
        ).forte,
        'Falta você confirmar a inscrição do casal',
      );
    });
  });

  group('Minhas inscrições', () {
    test('agrupa: para responder, enviados e outras (sem desistências)', () {
      final g = agruparInscricoes([
        insc('Sorteado'),
        insc('Correção pedida', {'formularioEnviado': true}),
        insc('Formulário Enviado', {'formularioEnviado': true}),
        insc('Suplente'),
        insc('Sorteado', {'temFormulario': false, 'id': 99}),
        insc('Desistência'),
      ]);
      expect(g.paraResponder.map((i) => i.status), [
        'Sorteado',
        'Correção pedida',
      ]);
      expect(g.enviados.map((i) => i.status), ['Formulário Enviado']);
      expect(g.outras.map((i) => i.status), ['Suplente', 'Sorteado']);
    });
    test('prazo para responder', () {
      final hoje = DateTime(2026, 12, 28, 15);
      expect(
        textoDoPrazo(
          insc('Sorteado', {'prazoFormulario': '2027-01-02T23:59'}),
          hoje,
        ),
        'Faltam 5 dias: responda até 02/01/2027.',
      );
      expect(
        textoDoPrazo(
          insc('Sorteado', {'prazoFormulario': '2026-12-29T23:59'}),
          hoje,
        ),
        'Falta 1 dia: responda até 29/12/2026.',
      );
      expect(
        textoDoPrazo(
          insc('Sorteado', {'prazoFormulario': '2026-12-28T23:59'}),
          hoje,
        ),
        'Último dia: responda até 28/12/2026.',
      );
      expect(
        prazoUrgente(
          insc('Sorteado', {'prazoFormulario': '2026-12-29T23:59'}),
          hoje,
        ),
        isTrue,
      );
      expect(
        textoDoPrazo(
          insc('Correção pedida', {'prazoCorrecao': '2026-12-27T23:59'}),
          hoje,
        ),
        'O prazo terminou em 27/12/2026.',
      );
      expect(textoDoPrazo(insc('Sorteado'), hoje), 'Sem prazo definido.');
    });
    test('texto do pagamento', () {
      expect(
        textoDoPagamento(insc('Formulário Enviado', {'pagoEm': '2026-12-21'})),
        'Pago em 21/12/2026.',
      );
      expect(
        textoDoPagamento(insc('Suplente')),
        'Suplente só paga se for chamado para uma vaga.',
      );
      expect(
        textoDoPagamento(
          insc('Formulário Enviado', {
            'pagamento': {
              'valor': 150,
              'precisaPagar': true,
              'prazo': '2027-01-03',
            },
          }),
        ),
        'Pague R\$ 150,00 diretamente com a organização até 03/01/2027.',
      );
    });
  });
}
