import 'package:app_acamp/regras/datas.dart';
import 'package:app_acamp/regras/faixa_etaria.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dataDaApi lê os formatos da API no horário local', () {
    expect(dataDaApi('2026-12-05T08:00'), DateTime(2026, 12, 5, 8));
    expect(dataDaApi('2026-12-05'), DateTime(2026, 12, 5));
    expect(dataDaApi(null), isNull);
    expect(dataDaApi(''), isNull);
    expect(dataDaApi('/#'), isNull);
  });

  test('periodoPorExtenso', () {
    expect(
      periodoPorExtenso(DateTime(2027, 1, 15), DateTime(2027, 1, 17)),
      '15 a 17 de janeiro de 2027',
    );
    expect(
      periodoPorExtenso(DateTime(2027, 1, 30), DateTime(2027, 2, 2)),
      '30 de janeiro a 2 de fevereiro de 2027',
    );
    expect(
      periodoPorExtenso(DateTime(2026, 12, 30), DateTime(2027, 1, 2)),
      '30 de dezembro de 2026 a 2 de janeiro de 2027',
    );
    expect(
      periodoPorExtenso(DateTime(2026, 12, 5, 8), DateTime(2026, 12, 5)),
      '5 de dezembro de 2026',
    );
  });

  test('quando e daqui contam dias de calendário', () {
    final hoje = DateTime(2026, 11, 28, 23, 0);
    expect(quando(DateTime(2026, 11, 28, 1), hoje), 'hoje');
    expect(quando(DateTime(2026, 11, 29, 0, 30), hoje), 'amanhã');
    expect(quando(DateTime(2026, 12, 3), hoje), 'em 5 dias');
    expect(quando(DateTime(2026, 11, 27), hoje), '');
    expect(daqui(DateTime(2026, 12, 3), hoje), 'Daqui a 5 dias');
    expect(daqui(DateTime(2026, 11, 29), hoje), 'É amanhã');
  });

  test('reais', () {
    expect(reais(166), 'R\$ 166,00');
    expect(reais(1250.5), 'R\$ 1.250,50');
    expect(reais(1), 'R\$ 1,00');
    expect(reais(0), 'Gratuito');
    expect(reais(null), 'Gratuito');
  });

  test('tamanhoDeArquivo', () {
    expect(tamanhoDeArquivo(350 * 1024), '350 KB');
    expect(tamanhoDeArquivo(100), '1 KB');
    expect(tamanhoDeArquivo(1.25 * 1024 * 1024), '1,3 MB');
    expect(tamanhoDeArquivo(null), '');
  });

  test('números e booleanos que a API manda como texto', () {
    expect(numeroDaApi('166.00'), 166);
    expect(numeroDaApi(null), 0);
    expect(verdadeiro(1), isTrue);
    expect(verdadeiro(false), isFalse);
  });

  test('faixa etária', () {
    expect(textoDaFaixa(18, 35), 'De 18 a 35 anos');
    expect(textoDaFaixa(15, null), 'A partir de 15 anos');
    expect(textoDaFaixa(null, 12), 'Até 12 anos');
    expect(textoDaFaixa(null, null), '');
    expect(faixaNaFrase(18, 35), 'de 18 a 35 anos');
  });
}
