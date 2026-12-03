import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../api/cliente_api.dart';
import '../componentes/botoes.dart';
import '../componentes/cabecalho.dart';
import '../componentes/campos.dart';
import '../componentes/pedir_login.dart';
import '../modelos/usuario.dart';
import '../regras/estado_civil.dart';
import '../regras/mascaras.dart';
import '../regras/navegacao.dart';
import '../regras/perfil.dart';
import '../servicos/usuario_servico.dart';
import '../sessao.dart';
import '../tema.dart';

/// Aba Perfil = "Meu cadastro" do site (front-acamp/src/routes/dashboard/perfil):
/// a pessoa confere os próprios dados, corrige o que mudou, troca a senha e
/// sai da conta. CPF e data de nascimento só aparecem.
class PerfilTela extends StatelessWidget {
  const PerfilTela({super.key});

  @override
  Widget build(BuildContext context) {
    final usuario = context.select<Sessao, Usuario?>((s) => s.usuario);
    if (usuario == null) {
      return const PedirLogin(
        icone: Icons.person_outline,
        titulo: 'Sua conta',
        texto: 'Entre para ver e atualizar o seu cadastro.',
        voltar: '/perfil',
      );
    }
    // Outra pessoa entrou: o formulário começa do zero.
    return _MeuCadastro(key: ValueKey(usuario.id));
  }
}

class _MeuCadastro extends StatefulWidget {
  const _MeuCadastro({super.key});

  @override
  State<_MeuCadastro> createState() => _MeuCadastroState();
}

class _MeuCadastroState extends State<_MeuCadastro> {
  late final Sessao _sessao;

  final _nome = TextEditingController();
  final _telefone = TextEditingController();
  final _email = TextEditingController();
  final _cep = TextEditingController();
  final _cidade = TextEditingController();
  String? _sexo;
  int? _estadoCivilId;

  /// O cadastro que está nos campos, e como ele veio do servidor (para saber
  /// se há algo a salvar e para o "Desfazer").
  late Usuario _base;
  late DadosDoCadastro _original;

  List<EstadoCivil> _estadosCivis = [];
  bool _salvando = false;
  String? _erroSalvar;

  /// Erro por campo, com a chave da API ('name', 'address.cep'...).
  Map<String, String> _erros = {};

  @override
  void initState() {
    super.initState();
    _sessao = context.read<Sessao>();
    _aplicar(_sessao.usuario!);
    _sessao.addListener(_sessaoMudou);
    _carregarEstadosCivis();
    // Busca o cadastro de novo: a organização pode ter corrigido algo na ficha.
    _sessao.recarregarUsuario();
  }

  @override
  void dispose() {
    _sessao.removeListener(_sessaoMudou);
    for (final c in [_nome, _telefone, _email, _cep, _cidade]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _carregarEstadosCivis() async {
    try {
      final lista = await UsuarioServico.estadosCivis();
      if (mounted) setState(() => _estadosCivis = lista);
    } on SemConexao {
      // O campo mostra o estado civil atual; dá para tentar de novo ao voltar.
    }
  }

  /// O cadastro mudou fora daqui (recarregou, confirmou o casal...): só
  /// troca os campos se a pessoa não estiver no meio de uma alteração.
  void _sessaoMudou() {
    final u = _sessao.usuario;
    if (u == null || identical(u, _base) || _alterado) return;
    setState(() => _aplicar(u));
  }

  void _aplicar(Usuario u) {
    _base = u;
    _original = DadosDoCadastro.doUsuario(u);
    _preencher(_original);
  }

  void _preencher(DadosDoCadastro d) {
    _nome.text = d.nome;
    _telefone.text = d.telefone;
    _email.text = d.email;
    _cep.text = d.cep;
    _cidade.text = d.cidade;
    _sexo = d.sexo;
    _estadoCivilId = d.estadoCivilId;
  }

  DadosDoCadastro get _atuais => DadosDoCadastro(
    nome: _nome.text,
    sexo: _sexo,
    estadoCivilId: _estadoCivilId,
    telefone: _telefone.text,
    email: _email.text,
    cep: _cep.text,
    cidade: _cidade.text,
  );

  bool get _alterado => _atuais != _original;

  /// A pessoa mexeu no campo: tira a marca de erro dele e redesenha (a barra
  /// de salvar aparece quando há alteração).
  void _mexeu(String campo) => setState(() {
    _erros.remove(campo);
    _erroSalvar = null;
  });

  void _desfazer() => setState(() {
    _preencher(_original);
    _erros = {};
    _erroSalvar = null;
  });

  Future<void> _salvar({bool confirmouSaidaDoSorteio = false}) async {
    if (_salvando) return;
    final dados = _atuais;
    final erros = conferirCadastro(dados);
    if (erros.isNotEmpty) {
      setState(() {
        _erros = erros;
        _erroSalvar = 'Confira os campos marcados.';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _salvando = true;
      _erroSalvar = null;
    });

    ResultadoDoSalvar r;
    try {
      r = await UsuarioServico.salvarCadastro(
        dados,
        confirmarSaidaDoSorteio: confirmouSaidaDoSorteio,
      );
    } on SemConexao {
      r = const ResultadoDoSalvar(
        erro: 'Não foi possível salvar. Verifique sua conexão e tente de novo.',
      );
    }
    if (!mounted) return;
    setState(() => _salvando = false);

    // Com os dados novos a pessoa sai de algum sorteio: nada foi gravado
    // ainda; ela vê quais e decide.
    final saida = r.saidaDoSorteio;
    if (saida != null) {
      final confirmou = await _perguntarSaidaDoSorteio(saida, dados.sexo);
      if (confirmou == true && mounted) {
        await _salvar(confirmouSaidaDoSorteio: true);
      }
      return;
    }

    final usuario = r.usuario;
    if (usuario != null) {
      setState(() {
        _erros = {};
        _aplicar(usuario);
      });
      _sessao.usarCadastro(usuario);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(textoDeSalvo(r.retiradas))));
      return;
    }

    setState(() {
      _erros = r.erros;
      _erroSalvar = r.erro;
    });
  }

  Future<bool?> _perguntarSaidaDoSorteio(
    List<InscricaoAfetada> afetadas,
    String? sexo,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        backgroundColor: Cores.pergaminho,
        title: Text('Antes de salvar', style: estiloTitulo(28)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(textoDaSaida(afetadas.length), style: _textoJanela),
              const SizedBox(height: 10),
              for (final a in afetadas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text.rich(
                    TextSpan(
                      style: _textoJanela,
                      children: [
                        const TextSpan(text: '•  '),
                        TextSpan(
                          text: a.nomeComAno,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text:
                              ' (${a.como}): ${motivoDaSaida(a.motivo, sexo)}.',
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              const Text(
                'Se for um engano, volte e corrija. Depois de salvar, só a '
                'organização consegue rever.',
                style: _textoJanela,
              ),
              const SizedBox(height: 20),
              BotaoSecundario(
                texto: 'Voltar e revisar',
                aoTocar: () => Navigator.of(contexto).pop(false),
              ),
              const SizedBox(height: 10),
              BotaoPrincipal(
                texto: 'Salvar mesmo assim',
                aoTocar: () => Navigator.of(contexto).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Sair sem salvar (como no site) ─────────────────────────────────
  // Trocar de aba não perde nada (cada aba guarda a sua tela); perde o
  // "voltar" do Android, que fecha o app, e o "Sair da conta".

  Future<bool> _confirmarSaida() async {
    if (!_alterado) return true;
    final campos = camposAlterados(_original, _atuais);
    final sair = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        backgroundColor: Cores.pergaminho,
        title: Text('Sair sem salvar?', style: estiloTitulo(28)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(textoSairSemSalvar(campos), style: _textoJanela),
            const SizedBox(height: 20),
            BotaoPrincipal(
              texto: 'Continuar editando',
              aoTocar: () => Navigator.of(contexto).pop(false),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(contexto).pop(true),
              style: OutlinedButton.styleFrom(
                foregroundColor: Cores.vermelho,
                side: const BorderSide(color: Color(0xFFE2B4B4)),
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontFamily: Fontes.texto,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Sair sem salvar'),
            ),
          ],
        ),
      ),
    );
    if (sair != true || !mounted) return false;
    _desfazer();
    return true;
  }

  /// "Voltar" do Android com alteração pendente: pergunta antes. Se a pessoa
  /// sair, o voltar segue o caminho normal (fecha o app na raiz da aba).
  Future<void> _aoVoltar(bool voltou, Object? _) async {
    if (voltou || !await _confirmarSaida()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!await Navigator.of(context).maybePop()) SystemNavigator.pop();
    });
  }

  Future<void> _sairDaConta() async {
    if (await _confirmarSaida()) _sessao.sair();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_alterado,
      onPopInvokedWithResult: _aoVoltar,
      child: _conteudo(),
    );
  }

  Widget _conteudo() {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
            children: [
              const TituloDaTela(
                'Meu cadastro',
                apoio:
                    'Confira seus dados e corrija o que estiver errado ou '
                    'tiver mudado.',
              ),
              const SizedBox(height: 18),
              _Cartao(
                titulo: 'Dados pessoais',
                apoio:
                    'Esses dados vão para as fichas de inscrição dos '
                    'acampamentos e eventos.',
                filhos: _dadosPessoais(),
              ),
              const SizedBox(height: 16),
              _Cartao(
                titulo: 'Endereço',
                apoio:
                    'Só quem mora em Primavera do Leste ou Poxoréu participa '
                    'dos sorteios dos acampamentos.',
                filhos: _endereco(),
              ),
              const SizedBox(height: 16),
              _Cartao(
                titulo: 'Senha',
                apoio: 'A senha que você usa para entrar com o seu CPF.',
                filhos: [
                  BotaoSecundario(
                    texto: 'Alterar senha',
                    aoTocar: () => context.go('/perfil/senha'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Cartao(
                titulo: 'Privacidade',
                apoio: 'Como usamos e protegemos os seus dados.',
                filhos: [
                  BotaoSecundario(
                    texto: 'Aviso de Privacidade',
                    aoTocar: () => context.push(telaPrivacidade),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              TextButton.icon(
                onPressed: _salvando ? null : _sairDaConta,
                icon: const Icon(Icons.logout),
                label: const Text('Sair da conta'),
                style: TextButton.styleFrom(
                  foregroundColor: Cores.vermelho,
                  minimumSize: const Size.fromHeight(48),
                  textStyle: const TextStyle(
                    fontFamily: Fontes.texto,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Com alteração pendente, a barra fica embaixo, sempre à mão
        // (como a barra que acompanha a rolagem no site).
        if (_alterado) _barraDeSalvar(),
      ],
    );
  }

  List<Widget> _dadosPessoais() => [
    CampoTexto(
      rotulo: 'Nome completo',
      controle: _nome,
      mascara: mascaraNome,
      maiusculas: TextCapitalization.words,
      autofill: const [AutofillHints.name],
      comErro: _erros.containsKey('name'),
      ajuda: _erros['name'],
      aoMudar: (_) => _mexeu('name'),
    ),
    const SizedBox(height: 16),
    _CampoFixo(
      rotulo: 'CPF',
      valor: _base.cpf,
      ajuda: 'O CPF é o seu login. Para corrigir, fale com a organização.',
    ),
    const SizedBox(height: 16),
    _CampoFixo(
      rotulo: 'Data de nascimento',
      valor: dataDeIso(_base.nascimento),
      ajuda:
          'A idade decide a categoria do acampamento. Para corrigir, fale '
          'com a organização.',
    ),
    const SizedBox(height: 16),
    const Rotulo('Sexo'),
    const SizedBox(height: 6),
    OpcoesLadoALado(
      opcoes: const {'M': 'Masculino', 'F': 'Feminino'},
      selecionada: _sexo,
      comErro: _erros.containsKey('sex'),
      aoEscolher: (valor) {
        _sexo = valor;
        _mexeu('sex');
      },
    ),
    ..._erroAbaixo('sex'),
    const SizedBox(height: 16),
    const Rotulo('Estado civil'),
    const SizedBox(height: 6),
    _estadoCivil(),
    ..._erroAbaixo('marital_status_id'),
    const SizedBox(height: 16),
    CampoTexto(
      rotulo: 'Telefone (WhatsApp)',
      controle: _telefone,
      dica: '(00) 00000-0000',
      mascara: mascaraTelefone,
      teclado: TextInputType.phone,
      autofill: const [AutofillHints.telephoneNumber],
      comErro: _erros.containsKey('phone'),
      ajuda: _erros['phone'],
      aoMudar: (_) => _mexeu('phone'),
    ),
    const SizedBox(height: 16),
    CampoTexto(
      rotulo: 'E-mail',
      controle: _email,
      dica: 'nome@email.com',
      teclado: TextInputType.emailAddress,
      autofill: const [AutofillHints.email],
      acao: TextInputAction.done,
      comErro: _erros.containsKey('email'),
      ajuda: _erros['email'],
      aoMudar: (_) => _mexeu('email'),
    ),
  ];

  Widget _estadoCivil() {
    // O valor só entra quando está na lista (o Dropdown exige); enquanto a
    // lista carrega, o atual aparece como dica.
    final naLista = _estadosCivis.any((e) => e.id == _estadoCivilId);
    final atual = _base.estadoCivil;
    return DropdownButtonFormField<int>(
      // A key muda com o valor: o "Desfazer" e o recarregar trocam o escolhido.
      key: ValueKey('estado-civil-$_estadoCivilId-${_estadosCivis.length}'),
      initialValue: naLista ? _estadoCivilId : null,
      hint: Text(
        atual != null && _estadoCivilId == _base.estadoCivilId
            ? estadoCivilNoGenero(atual, _sexo)
            : 'Selecione',
      ),
      style: const TextStyle(
        fontSize: 18,
        color: Cores.tinta,
        fontFamily: Fontes.texto,
      ),
      dropdownColor: Cores.pergaminho,
      decoration: InputDecoration(
        errorText: _erros.containsKey('marital_status_id') ? '' : null,
        errorStyle: const TextStyle(height: 0, fontSize: 0),
      ),
      items: [
        for (final estado in _estadosCivis)
          DropdownMenuItem(
            value: estado.id,
            // No gênero de quem lê: "Casada" para uma mulher.
            child: Text(estadoCivilNoGenero(estado.titulo, _sexo)),
          ),
      ],
      onChanged: (valor) {
        _estadoCivilId = valor;
        _mexeu('marital_status_id');
      },
    );
  }

  List<Widget> _endereco() => [
    CampoTexto(
      rotulo: 'CEP',
      controle: _cep,
      dica: '00000-000',
      mascara: mascaraCep,
      teclado: TextInputType.number,
      autofill: const [AutofillHints.postalCode],
      comErro: _erros.containsKey('address.cep'),
      ajuda: _erros['address.cep'],
      aoMudar: (_) => _mexeu('address.cep'),
    ),
    const SizedBox(height: 16),
    CampoTexto(
      rotulo: 'Cidade',
      controle: _cidade,
      maiusculas: TextCapitalization.words,
      autofill: const [AutofillHints.addressCity],
      acao: TextInputAction.done,
      comErro: _erros.containsKey('address.city'),
      ajuda: _erros['address.city'],
      aoMudar: (_) => _mexeu('address.city'),
    ),
  ];

  /// A mensagem vermelha embaixo dos campos que não são CampoTexto.
  List<Widget> _erroAbaixo(String campo) => [
    if (_erros[campo] != null) ...[
      const SizedBox(height: 4),
      Text(
        _erros[campo]!,
        style: const TextStyle(fontSize: 14, color: Cores.erroTexto),
      ),
    ],
  ];

  Widget _barraDeSalvar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Cores.pergaminho,
        border: Border(top: BorderSide(color: Cores.ouro, width: 1.5)),
        boxShadow: [
          BoxShadow(
            color: Color(0x330F1D3D),
            offset: Offset(0, -6),
            blurRadius: 18,
            spreadRadius: -10,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_erroSalvar != null) ...[
            CaixaErro(_erroSalvar!),
            const SizedBox(height: 10),
          ] else ...[
            const Text(
              'Você tem alterações que ainda não foram salvas.',
              style: TextStyle(fontSize: 15, color: Cores.tinta3),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                flex: 2,
                child: BotaoSecundario(
                  texto: 'Desfazer',
                  aoTocar: _salvando ? null : _desfazer,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: BotaoPrincipal(
                  texto: 'Salvar',
                  textoCarregando: 'Salvando...',
                  carregando: _salvando,
                  aoTocar: _salvar,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

const _textoJanela = TextStyle(
  fontSize: 16.5,
  height: 1.45,
  color: Color(0xFF2B3045),
);

/// Cartão de uma parte do cadastro (como os cartões do Meu cadastro no site).
class _Cartao extends StatelessWidget {
  const _Cartao({required this.titulo, required this.filhos, this.apoio});

  final String titulo;
  final String? apoio;
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: Cores.pergaminho,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Cores.bordaSuave),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: estiloTitulo(26)),
          if (apoio != null) ...[
            const SizedBox(height: 2),
            Text(
              apoio!,
              style: const TextStyle(
                fontSize: 15,
                height: 1.4,
                color: Cores.tinta3,
              ),
            ),
          ],
          const SizedBox(height: 16),
          ...filhos,
        ],
      ),
    );
  }
}

/// Um dado que a pessoa vê mas não muda (CPF, nascimento).
class _CampoFixo extends StatelessWidget {
  const _CampoFixo({
    required this.rotulo,
    required this.valor,
    required this.ajuda,
  });

  final String rotulo;
  final String valor;
  final String ajuda;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Rotulo(rotulo),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          decoration: BoxDecoration(
            color: const Color(0xFFF3EEE2),
            border: Border.all(color: Cores.bordaSuave),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            valor.isEmpty ? '—' : valor,
            style: const TextStyle(fontSize: 18, color: Cores.tinta3),
          ),
        ),
        const SizedBox(height: 4),
        Text(ajuda, style: const TextStyle(fontSize: 14, color: Cores.dica)),
      ],
    );
  }
}
