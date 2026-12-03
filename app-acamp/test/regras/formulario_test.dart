import 'package:app_acamp/modelos/formulario.dart';
import 'package:app_acamp/regras/formulario.dart';
import 'package:flutter_test/flutter_test.dart';

/// Formulário com: documento (arquivo), "Toma remédio?" (sim/não, opções 11/12)
/// com a condicional "Qual remédio?" (só com "Sim"), alergias (múltipla,
/// opções 21/22) e uma observação opcional.
Formulario formulario([Map<String, dynamic> mudar = const {}]) =>
    Formulario.fromJson({
      'status': 'Sorteado',
      'eh_evento': false,
      'formulario_disponivel': true,
      'formulario_montado': true,
      'editavel': true,
      'respondido': false,
      'perfil': {'nome': 'Ana', 'cpf': '000.000.000-00'},
      'prazo': {'limite': '2026-12-30T23:59', 'vencido': false},
      'sections': [
        {
          'id': 1,
          'title': 'Documentos',
          'questions': [
            {
              'id': 1,
              'text': 'Documento de identidade',
              'type': 'arquivo',
              'isRequired': true,
              'options': [],
            },
          ],
        },
        {
          'id': 2,
          'title': 'Saúde',
          'questions': [
            {
              'id': 2,
              'text': 'Toma remédio?',
              'type': 'sim_nao',
              'isRequired': true,
              'options': [
                {'id': 11, 'text': 'Sim'},
                {'id': 12, 'text': 'Não'},
              ],
            },
            {
              'id': 3,
              'text': 'Qual remédio?',
              'type': 'texto',
              'isRequired': true,
              'dependsOnOptionId': 11,
              'options': [],
            },
            {
              'id': 4,
              'text': 'Alergias',
              'type': 'multipla_escolha',
              'isRequired': true,
              'options': [
                {'id': 21, 'text': 'Lactose'},
                {'id': 22, 'text': 'Glúten'},
              ],
            },
            {
              'id': 5,
              'text': 'Observação',
              'type': 'texto',
              'isRequired': false,
              'options': [],
            },
            {
              'id': 6,
              'text': 'Data da vacina',
              'type': 'data',
              'isRequired': false,
              'options': [],
            },
          ],
        },
      ],
      ...mudar,
    });

void main() {
  final f = formulario();
  final donos = donoDasOpcoes(f);
  final saude = f.secoes[1];

  group('escolhas', () {
    test('marcadas lê id único e lista JSON', () {
      expect(marcadas('11'), [11]);
      expect(marcadas('[21,22]'), [21, 22]);
      expect(marcadas(''), isEmpty);
      expect(marcadas('lixo'), isEmpty);
    });
    test('alternar opção na múltipla escolha', () {
      expect(alternarOpcao('', 21), '[21]');
      expect(alternarOpcao('[21]', 22), '[21,22]');
      expect(alternarOpcao('[21]', 21), '');
    });
  });

  group('condicionais', () {
    test('a condicional só aparece com a opção marcada', () {
      expect(perguntaVisivel(saude.perguntas[1], {2: '12'}, donos), isFalse);
      expect(perguntaVisivel(saude.perguntas[1], {2: '11'}, donos), isTrue);
      expect(ehFilha(saude.perguntas[1], donos), isTrue);
    });
    test('falta só a obrigatória visível', () {
      expect(faltandoNa(saude, {2: '12', 4: '[21]'}, donos), isEmpty);
      expect(faltandoNa(saude, {2: '11', 4: '[21]'}, donos).map((q) => q.id), [
        3,
      ]);
      expect(faltandoNa(saude, {2: '12', 4: '[]'}, donos).map((q) => q.id), [
        4,
      ]);
    });
    test('a condicional escondida não é enviada', () {
      final enviadas = respostasParaEnviar(f, {
        1: '7',
        2: '12',
        3: 'esquecido',
        4: '[21]',
      });
      expect(enviadas.map((e) => e['question_id']), isNot(contains(3)));
      expect(enviadas.firstWhere((e) => e['question_id'] == 2)['answer'], '12');
    });
  });

  group('textos', () {
    test('resposta na revisão', () {
      expect(textoDaResposta(saude.perguntas[0], {2: '11'}), 'Sim');
      expect(
        textoDaResposta(saude.perguntas[2], {4: '[21,22]'}),
        'Lactose, Glúten',
      );
      expect(
        textoDaResposta(saude.perguntas[4], {6: '2025-03-05'}),
        '05/03/2025',
      );
      expect(
        textoDaResposta(
          f.secoes[0].perguntas[0],
          {1: '7'},
          arquivo: const ArquivoEnviado(
            id: 7,
            nome: 'rg.jpg',
            pdf: false,
            tamanho: 1000,
          ),
        ),
        'Arquivo enviado: rg.jpg',
      );
    });
    test('mensagens de erro por tipo', () {
      expect(mensagemDeErro(f.secoes[0].perguntas[0]), 'Envie o arquivo.');
      expect(mensagemDeErro(saude.perguntas[0]), 'Escolha uma opção.');
      expect(mensagemDeErro(saude.perguntas[1]), 'Responda esta pergunta.');
    });
    test('faixa do prazo', () {
      expect(
        textoDoPrazo(f),
        'Envie até 30/12, às 23h59. Quem não enviar até lá perde a vaga.',
      );
      expect(
        textoDoPrazo(formulario({'respondido': true})),
        'Dá para alterar as respostas até 30/12, às 23h59.',
      );
      expect(
        textoDoPrazo(formulario({'eh_evento': true})),
        'Responda para concluir sua inscrição. As inscrições vão até 30/12, às 23h59.',
      );
      expect(
        textoDoPrazo(
          formulario({
            'prazo': {'limite': '2026-12-30T23:59', 'vencido': true},
          }),
        ),
        'O prazo terminou em 30/12. As respostas não podem mais ser alteradas.',
      );
      expect(
        textoDoPrazo(
          formulario({
            'correcao': {
              'motivo': 'x',
              'perguntas': [1],
            },
          }),
        ),
        'Corrija até 30/12, às 23h59. Até lá, sua vaga continua garantida.',
      );
    });
    test('botão principal', () {
      expect(
        rotuloDoBotao(f, primeiraEtapa: true, revisao: false, deuErro: false),
        'Está tudo certo, continuar',
      );
      expect(
        rotuloDoBotao(f, primeiraEtapa: false, revisao: false, deuErro: false),
        'Próxima etapa →',
      );
      expect(
        rotuloDoBotao(f, primeiraEtapa: false, revisao: true, deuErro: false),
        'Enviar formulário',
      );
      expect(
        rotuloDoBotao(
          formulario({'eh_evento': true}),
          primeiraEtapa: false,
          revisao: true,
          deuErro: false,
        ),
        'Enviar e concluir inscrição',
      );
      expect(
        rotuloDoBotao(f, primeiraEtapa: false, revisao: true, deuErro: true),
        'Tentar de novo',
      );
    });
  });

  group('arquivo', () {
    test('aceita foto e PDF até 5 MB', () {
      expect(conferirArquivo('rg.JPG', 1000), isNull);
      expect(conferirArquivo('rg.pdf', 5 * 1024 * 1024), isNull);
      expect(conferirArquivo('rg.heic', 1000), contains('não é aceito'));
      expect(
        conferirArquivo('rg.png', 6 * 1024 * 1024),
        'O arquivo tem 6,0 MB e o limite é 5 MB. Tire outra foto ou envie um PDF menor.',
      );
    });
  });

  test('respostas do servidor usam o id do arquivo guardado', () {
    final comArquivo = formulario({
      'sections': [
        {
          'id': 1,
          'title': 'Docs',
          'questions': [
            {
              'id': 1,
              'text': 'Doc',
              'type': 'arquivo',
              'isRequired': true,
              'options': [],
              'answer': '99',
              'arquivo': {
                'id': 7,
                'nome': 'rg.pdf',
                'tipo': 'pdf',
                'tamanho': 1,
              },
            },
          ],
        },
      ],
    });
    expect(respostasDoServidor(comArquivo), {1: '7'});
  });

  test('idade', () {
    expect(idadeEm(DateTime(2000, 12, 1), DateTime(2026, 11, 29)), 25);
    expect(idadeEm(DateTime(2000, 11, 29), DateTime(2026, 11, 29)), 26);
  });

  group('dados sensíveis (LGPD)', () {
    // "Toma remédio?" (sensível) com a condicional "Qual remédio?" (sensível)
    // e "Camiseta" (não sensível).
    final f = Formulario.fromJson({
      'formulario_disponivel': true,
      'editavel': true,
      'consentimento_em': '2026-12-02T10:00',
      'perfil': {'nome': 'Ana', 'cpf': '000.000.000-00'},
      'sections': [
        {
          'id': 1,
          'title': 'Saúde',
          'questions': [
            {
              'id': 1,
              'text': 'Camiseta',
              'type': 'texto',
              'isRequired': true,
              'isSensitive': false,
              'options': [],
            },
            {
              'id': 2,
              'text': 'Toma remédio?',
              'type': 'sim_nao',
              'isRequired': true,
              'isSensitive': true,
              'options': [
                {'id': 11, 'text': 'Sim'},
                {'id': 12, 'text': 'Não'},
              ],
            },
            {
              'id': 3,
              'text': 'Qual remédio?',
              'type': 'texto',
              'isRequired': true,
              'isSensitive': true,
              'dependsOnOptionId': 11,
              'options': [],
            },
          ],
        },
      ],
    });

    test('lê a marca e a data da autorização', () {
      expect(f.todasAsPerguntas.map((q) => q.sensivel), [false, true, true]);
      expect(f.consentimentoEm, DateTime(2026, 12, 2, 10));
    });

    test('só as sensíveis visíveis e respondidas pedem autorização', () {
      expect(sensiveisRespondidas(f, {1: 'M'}), isEmpty);
      expect(sensiveisRespondidas(f, {1: 'M', 2: '12'}).map((q) => q.id), [2]);
      expect(
        sensiveisRespondidas(f, {
          1: 'M',
          2: '11',
          3: 'Ritalina',
        }).map((q) => q.id),
        [2, 3],
      );
      // "Qual remédio?" escondida (respondeu Não) não conta, mesmo com texto.
      expect(sensiveisRespondidas(f, {2: '12', 3: 'velho'}).map((q) => q.id), [
        2,
      ]);
    });

    test('o responsável autoriza pela criança', () {
      expect(textoDaAutorizacao(true), contains('responsável'));
      expect(textoDaAutorizacao(false), isNot(contains('responsável')));
    });
  });
}
