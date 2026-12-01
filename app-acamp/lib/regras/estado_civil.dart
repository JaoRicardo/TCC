// Os estados civis vêm do banco no masculino ("Casado", "Solteiro"…). Para
// falar com a pessoa, o texto acompanha o sexo do cadastro: "Casada" para uma
// mulher. Os que não mudam ("União estável", "Namorando", "Segunda união")
// ficam como estão. Mesma regra de front-acamp/src/lib/estadoCivil.ts.

const _noFeminino = {
  'Solteiro': 'Solteira',
  'Casado': 'Casada',
  'Viúvo': 'Viúva',
  'Separado': 'Separada',
  'Divorciado': 'Divorciada',
};

String estadoCivilNoGenero(String titulo, String? sexo) =>
    sexo == 'F' ? (_noFeminino[titulo] ?? titulo) : titulo;
