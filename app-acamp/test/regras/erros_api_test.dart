import 'package:app_acamp/regras/erros_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('erro de validação marca o campo e termina com ponto', () {
    final erro = erroDaResposta({
      'errors': {
        'cpf': {'unique': 'CPF já cadastrado'},
      },
    }, 'padrão');
    expect(erro.campo, 'cpf');
    expect(erro.mensagem, 'CPF já cadastrado.');
  });

  test('pega o primeiro campo quando vêm vários', () {
    final erro = erroDaResposta({
      'errors': {
        'email': {'email': 'E-mail inválido.'},
        'phone': {'_empty': 'Informe o telefone'},
      },
    }, 'padrão');
    expect(erro.campo, 'email');
    expect(erro.mensagem, 'E-mail inválido.');
  });

  test('erro geral sem campo', () {
    final erro = erroDaResposta({'error': 'Algo deu errado'}, 'padrão');
    expect(erro.campo, isNull);
    expect(erro.mensagem, 'Algo deu errado');
  });

  test('sem nada, usa o padrão', () {
    expect(
      erroDaResposta({}, 'Não foi possível.').mensagem,
      'Não foi possível.',
    );
  });

  group('errosPorCampo', () {
    test('um erro por campo, a primeira mensagem de cada', () {
      final erros = errosPorCampo({
        'errors': {
          'email': {'email': 'E-mail inválido.', 'unique': 'Já usado.'},
          'address.cep': {'tamanho': 'O CEP tem 8 números.'},
        },
      });
      expect(erros, {
        'email': 'E-mail inválido.',
        'address.cep': 'O CEP tem 8 números.',
      });
    });

    test('sem errors, vazio', () {
      expect(errosPorCampo({'error': 'Algo deu errado'}), isEmpty);
    });
  });
}
