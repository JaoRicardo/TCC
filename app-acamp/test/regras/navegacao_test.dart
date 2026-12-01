import 'package:app_acamp/regras/navegacao.dart';
import 'package:flutter_test/flutter_test.dart';

String? ir(String local, {bool logado = false, bool criarSenha = false}) =>
    redirecionar(local: local, logado: logado, precisaCriarSenha: criarSenha);

void main() {
  group('destinoSeguro', () {
    test(
      'aceita caminho do app',
      () => expect(destinoSeguro('/atividade/3'), '/atividade/3'),
    );
    test('recusa endereço de fora', () {
      expect(destinoSeguro('https://outro.site'), isNull);
      expect(destinoSeguro('//outro.site'), isNull);
      expect(destinoSeguro(''), isNull);
      expect(destinoSeguro(null), isNull);
    });
  });

  group('comVoltar', () {
    test(
      'guarda o destino',
      () => expect(
        comVoltar('/entrar', '/atividade/3'),
        '/entrar?voltar=%2Fatividade%2F3',
      ),
    );
    test('sem destino (ou o Início) não põe nada', () {
      expect(comVoltar('/entrar', null), '/entrar');
      expect(comVoltar('/entrar', '/'), '/entrar');
    });
  });

  group('redirecionar', () {
    test('visitante navega à vontade nas abas', () {
      expect(ir('/'), isNull);
      expect(ir('/inscricoes'), isNull);
      expect(ir('/perfil'), isNull);
      expect(ir('/entrar'), isNull);
    });

    test(
      'visitante em tela que precisa de conta vai para o login e volta depois',
      () {
        expect(ir('/formulario/12'), '/entrar?voltar=%2Fformulario%2F12');
        expect(ir('/perfil/senha'), '/entrar?voltar=%2Fperfil%2Fsenha');
      },
    );

    test('depois de entrar, volta para onde ia', () {
      expect(
        ir('/entrar?voltar=%2Fatividade%2F3', logado: true),
        '/atividade/3',
      );
      expect(
        ir('/cadastro?voltar=%2Fatividade%2F3', logado: true),
        '/atividade/3',
      );
      expect(ir('/entrar', logado: true), '/');
    });

    test('não segue destino de fora do app', () {
      expect(ir('/entrar?voltar=https%3A%2F%2Foutro.site', logado: true), '/');
    });

    test(
      'senha provisória: só a tela de criar a senha, guardando o destino',
      () {
        expect(
          ir('/entrar?voltar=%2Fatividade%2F3', logado: true, criarSenha: true),
          '/criar-senha?voltar=%2Fatividade%2F3',
        );
        expect(
          ir('/perfil', logado: true, criarSenha: true),
          '/criar-senha?voltar=%2Fperfil',
        );
        expect(ir('/', logado: true, criarSenha: true), '/criar-senha');
        expect(ir('/criar-senha', logado: true, criarSenha: true), isNull);
      },
    );

    test('criar senha sem estar logado vai para o login', () {
      expect(ir('/criar-senha'), '/entrar');
    });

    test('depois de criar a senha, fica na tela (mostra "Senha criada")', () {
      expect(ir('/criar-senha?voltar=%2Fatividade%2F3', logado: true), isNull);
    });
  });

  test('telaDaAtividade', () {
    expect(telaDaAtividade(3), '/atividade/3');
    expect(
      comVoltar(telaEntrar, telaDaAtividade(3, inscrever: true)),
      '/entrar?voltar=%2Fatividade%2F3%3Finscrever%3D1',
    );
    expect(
      ir('/entrar?voltar=%2Fatividade%2F3%3Finscrever%3D1', logado: true),
      '/atividade/3?inscrever=1',
    );
  });
}
