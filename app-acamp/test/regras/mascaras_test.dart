import 'package:app_acamp/regras/mascaras.dart';
import 'package:flutter_test/flutter_test.dart';

// Mesmos casos de front-acamp/src/lib/mascaras.test.ts.
void main() {
  group('mascaraCpf', () {
    const casos = {
      '': '',
      '045': '045',
      '0451': '045.1',
      '045123': '045.123',
      '0451234': '045.123.4',
      '045123445': '045.123.445',
      '0451234459': '045.123.445-9',
      '04512344590': '045.123.445-90',
      '045123445901234': '045.123.445-90', // corta no 11º
      '045.123.445-90': '045.123.445-90', // colar já formatado
      'abc045def': '045',
    };
    casos.forEach((entrada, saida) {
      test('"$entrada" → "$saida"', () => expect(mascaraCpf(entrada), saida));
    });
  });

  group('mascaraNome', () {
    const casos = {
      'Maria José': 'Maria José',
      'João 2': 'João ', // o espaço fica: a pessoa pode continuar digitando
      'Ana123 Souza': 'Ana Souza',
      'Maria 123 Souza': 'Maria Souza', // não sobra espaço duplo
      'Maria   Souza': 'Maria Souza',
      "D'Ávila-Neto": "D'Ávila-Neto",
      '123': '',
    };
    casos.forEach((entrada, saida) {
      test('"$entrada" → "$saida"', () => expect(mascaraNome(entrada), saida));
    });
  });

  group('telefone', () {
    test(
      'celular',
      () => expect(mascaraTelefone('66999998888'), '(66) 99999-8888'),
    );
    test('celular enquanto digita', () {
      expect(mascaraTelefone('66'), '66');
      expect(mascaraTelefone('669'), '(66) 9');
      expect(mascaraTelefone('6699999'), '(66) 99999');
      expect(mascaraTelefone('66999998'), '(66) 99999-8');
    });
    test(
      'fixo com 10 números',
      () => expect(mascaraTelefoneOuFixo('6634981234'), '(66) 3498-1234'),
    );
    test(
      'celular com 11 números',
      () => expect(mascaraTelefoneOuFixo('66999998888'), '(66) 99999-8888'),
    );
    const digitando = {
      '': '',
      '6': '(6',
      '66': '(66',
      '669': '(66) 9',
      '6699999': '(66) 9999-9',
    };
    digitando.forEach((entrada, saida) {
      test(
        'fixo ou celular enquanto digita: "$entrada" → "$saida"',
        () => expect(mascaraTelefoneOuFixo(entrada), saida),
      );
    });
  });

  group('mascaraData e dataParaIso', () {
    test(
      'formata dd/mm/aaaa',
      () => expect(mascaraData('25112026'), '25/11/2026'),
    );
    test(
      'converte para o formato da API',
      () => expect(dataParaIso('05/03/1990'), '1990-03-05'),
    );
    for (final d in [
      '31/02/1990',
      '29/02/2023',
      '00/01/2000',
      '32/01/2000',
      '15/13/2000',
      '1/1/2000',
      '',
      '05/03/90',
    ]) {
      test('"$d" é inválida', () => expect(dataParaIso(d), isNull));
    }
    test(
      '29/02 em ano bissexto vale',
      () => expect(dataParaIso('29/02/2024'), '2024-02-29'),
    );
    test('dataDeIso mostra dd/mm/aaaa', () {
      expect(dataDeIso('1990-03-05'), '05/03/1990');
      expect(dataDeIso(null), '');
    });
  });

  group('mascaraCep', () {
    test('formata', () => expect(mascaraCep('78850000'), '78850-000'));
    test('incompleto', () => expect(mascaraCep('7885'), '7885'));
  });

  group('cpfValido', () {
    for (final c in ['529.982.247-25', '52998224725', '111.444.777-35']) {
      test('"$c" é válido', () => expect(cpfValido(c), isTrue));
    }
    for (final c in [
      '529.982.247-24',
      '00000000000',
      '11111111111',
      '123',
      '',
      '5299822472',
    ]) {
      test('"$c" é inválido', () => expect(cpfValido(c), isFalse));
    }
  });
}
