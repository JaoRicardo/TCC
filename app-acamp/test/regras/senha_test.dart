import 'package:app_acamp/regras/senha.dart';
import 'package:flutter_test/flutter_test.dart';

// Mesmos casos de front-acamp/src/lib/senha.test.ts.
void main() {
  group('senhaTemEspaco', () {
    test('aceita senha sem espaço', () {
      expect(senhaTemEspaco('senha123'), isFalse);
      expect(senhaTemEspaco('S3nh@!_forte'), isFalse);
    });

    test('recusa espaço em qualquer lugar', () {
      expect(senhaTemEspaco('nova senha'), isTrue);
      expect(senhaTemEspaco(' novasenha'), isTrue);
      expect(senhaTemEspaco('novasenha '), isTrue);
      expect(senhaTemEspaco('      '), isTrue);
    });

    test('recusa tab e espaço "invisível" colado', () {
      expect(senhaTemEspaco('nova\tsenha'), isTrue);
      expect(senhaTemEspaco('nova senha'), isTrue);
    });
  });

  group('conferirNovaSenha', () {
    test(
      'curta demais',
      () => expect(conferirNovaSenha('abc', 'abc'), contains('6 caracteres')),
    );
    test(
      'com espaço',
      () => expect(conferirNovaSenha('abc def', 'abc def'), senhaComEspaco),
    );
    test(
      'confirmação diferente',
      () => expect(
        conferirNovaSenha('senha123', 'senha124'),
        'As senhas não coincidem.',
      ),
    );
    test('ok', () => expect(conferirNovaSenha('senha123', 'senha123'), isNull));
  });
}
