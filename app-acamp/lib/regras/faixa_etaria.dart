// Faixa etária do evento (idade mínima e/ou máxima). A idade é contada no
// primeiro dia do evento; quem está fora não consegue se inscrever (o servidor
// confere em InscricoesController::foraDaFaixaEtaria).
// Mesmas regras de front-acamp/src/lib/faixaEtaria.ts.

/// "De 18 a 35 anos", "A partir de 15 anos", "Até 12 anos"; '' sem faixa.
String textoDaFaixa(int? minima, int? maxima) {
  if (minima != null && maxima != null) return 'De $minima a $maxima anos';
  if (minima != null) return 'A partir de $minima anos';
  if (maxima != null) return 'Até $maxima anos';
  return '';
}

/// O mesmo texto para o meio de uma frase: "pessoas de 18 a 35 anos".
String faixaNaFrase(int? minima, int? maxima) {
  final t = textoDaFaixa(minima, maxima);
  return t.isEmpty ? '' : t[0].toLowerCase() + t.substring(1);
}
