import 'package:app_acamp/modelos/usuario.dart';
import 'package:app_acamp/regras/perfil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const valido = DadosDoCadastro(
    nome: 'Maria da Silva',
    sexo: 'F',
    estadoCivilId: 2,
    telefone: '(66) 99999-1234',
    email: 'maria@email.com',
    cep: '78850-000',
    cidade: 'Primavera do Leste',
  );

  group('DadosDoCadastro', () {
    test('vem do cadastro com as máscaras dos campos', () {
      final dados = DadosDoCadastro.doUsuario(
        Usuario(
          id: 1,
          nome: 'Maria da Silva',
          cpf: '529.982.247-25',
          telefone: '66999991234',
          cep: '78850000',
          cidade: 'Primavera do Leste',
          sexo: 'F',
          estadoCivilId: 2,
          email: 'maria@email.com',
        ),
      );
      expect(dados, valido);
    });

    test('sem endereço nem e-mail, campos vazios', () {
      final dados = DadosDoCadastro.doUsuario(
        Usuario(id: 1, nome: 'João', cpf: '529.982.247-25'),
      );
      expect(dados.cep, '');
      expect(dados.cidade, '');
      expect(dados.email, '');
    });

    test('mudar um campo deixa diferente do original', () {
      const mudado = DadosDoCadastro(
        nome: 'Maria da Silva',
        sexo: 'F',
        estadoCivilId: 2,
        telefone: '(66) 99999-1234',
        email: 'maria@email.com',
        cep: '78850-000',
        cidade: 'Poxoréu',
      );
      expect(mudado == valido, isFalse);
    });

    test('envia nome e cidade sem espaços nas pontas, endereço junto', () {
      const dados = DadosDoCadastro(
        nome: ' Maria ',
        sexo: 'F',
        telefone: '(66) 99999-1234',
        cep: '78850-000',
        cidade: ' Poxoréu ',
      );
      expect(dados.paraEnviar(), {
        'name': 'Maria',
        'sex': 'F',
        'marital_status_id': null,
        'phone': '(66) 99999-1234',
        'email': '',
        'address': {'cep': '78850-000', 'city': 'Poxoréu'},
      });
    });
  });

  group('conferirCadastro', () {
    test('tudo certo, sem erros', () {
      expect(conferirCadastro(valido), isEmpty);
    });

    test('nome, telefone, CEP e cidade obrigatórios', () {
      final erros = conferirCadastro(const DadosDoCadastro(nome: '  '));
      expect(
        erros.keys,
        containsAll(['name', 'phone', 'address.cep', 'address.city']),
      );
      expect(erros['address.cep'], 'Informe o CEP.');
    });

    test('telefone sem DDD e CEP incompleto', () {
      final erros = conferirCadastro(
        const DadosDoCadastro(
          nome: 'Maria',
          telefone: '99999-12',
          cep: '78850',
          cidade: 'Poxoréu',
        ),
      );
      expect(erros, {
        'phone': 'Informe o telefone com DDD.',
        'address.cep': 'O CEP tem 8 números.',
      });
    });
  });

  group('saída do sorteio', () {
    test('lê a inscrição afetada e põe o ano no nome', () {
      final a = InscricaoAfetada.fromJson({
        'id': 7,
        'atividade': 'Acampamento FAC',
        'ano': 2027,
        'como': 'Campista',
        'motivo': 'cidade',
      });
      expect(a.nomeComAno, 'Acampamento FAC 2027');
    });

    test('não repete o ano que já está no nome', () {
      const a = InscricaoAfetada(
        id: 1,
        atividade: 'FAC 2027',
        ano: '2027',
        como: 'Servo',
        motivo: 'sexo',
      );
      expect(a.nomeComAno, 'FAC 2027');
    });

    test('motivo dito para a pessoa', () {
      expect(
        motivoDaSaida('cidade', 'M'),
        'só quem mora em Primavera do Leste ou Poxoréu participa',
      );
      expect(
        motivoDaSaida('sexo', 'M'),
        'este acampamento não tem vagas de sorteio para homens',
      );
      expect(
        motivoDaSaida('sexo', 'F'),
        'este acampamento não tem vagas de sorteio para mulheres',
      );
      expect(motivoDaSaida('idade', 'F'), 'você não tem a idade da categoria');
    });

    test('textos no singular e no plural', () {
      expect(textoDaSaida(1), contains('desta inscrição:'));
      expect(textoDaSaida(3), contains('destas 3 inscrições:'));
      expect(textoDeSalvo(0), 'Cadastro atualizado.');
      expect(
        textoDeSalvo(1),
        'Cadastro atualizado. 1 inscrição saiu do sorteio.',
      );
      expect(
        textoDeSalvo(2),
        'Cadastro atualizado. 2 inscrições saíram do sorteio.',
      );
    });
  });

  group('Sair sem salvar', () {
    test('nada mudou', () {
      expect(camposAlterados(valido, valido), isEmpty);
    });

    test('campos mudados na ordem da tela', () {
      const agora = DadosDoCadastro(
        nome: 'Maria da Silva',
        sexo: 'F',
        estadoCivilId: 3,
        telefone: '(66) 99999-0000',
        email: 'maria@email.com',
        cep: '78850-000',
        cidade: 'Poxoréu',
      );
      expect(camposAlterados(valido, agora), [
        'Estado civil',
        'Telefone',
        'Cidade',
      ]);
    });

    test('texto do aviso', () {
      expect(
        textoSairSemSalvar(['Telefone']),
        'Você alterou 1 dado: Telefone. Se sair, as alterações se perdem.',
      );
      expect(
        textoSairSemSalvar(['Sexo', 'Telefone', 'Cidade']),
        'Você alterou 3 dados: Sexo, Telefone e Cidade. '
        'Se sair, as alterações se perdem.',
      );
      expect(listaPt([]), '');
      expect(listaPt(['CEP', 'Cidade']), 'CEP e Cidade');
    });
  });
}
