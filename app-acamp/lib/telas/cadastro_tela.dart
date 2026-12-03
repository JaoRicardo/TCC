import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../api/cliente_api.dart';
import '../componentes/botoes.dart';
import '../componentes/campos.dart';
import '../componentes/moldura_acesso.dart';
import '../regras/mascaras.dart';
import '../regras/navegacao.dart';
import '../regras/senha.dart';
import '../servicos/usuario_servico.dart';
import '../sessao.dart';
import '../tema.dart';

/// Criar conta (`POST /users`), em duas etapas como no site:
/// 1) Seus dados  2) Contato e senha.
///
/// A API já devolve os tokens, então a pessoa entra direto e segue para
/// [voltar] (ex.: a atividade em que ia se inscrever) ou para o Início.
class CadastroTela extends StatefulWidget {
  const CadastroTela({super.key, this.voltar});

  final String? voltar;

  @override
  State<CadastroTela> createState() => _CadastroTelaState();
}

// Os nomes dos campos são os mesmos da API, para o erro dela marcar o campo certo.
const _etapa1 = ['name', 'cpf', 'birthday', 'sex', 'marital_status_id'];
const _etapa2 = ['email', 'phone', 'password', 'password_confirmation'];

class _CadastroTelaState extends State<CadastroTela> {
  final _textos = {
    for (final campo in [..._etapa1, ..._etapa2])
      if (campo != 'sex' && campo != 'marital_status_id')
        campo: TextEditingController(),
  };
  String? _sexo;
  int? _estadoCivilId;
  List<EstadoCivil> _estadosCivis = [];

  int _etapa = 1;
  bool _carregando = false;
  String? _erro;
  Set<String> _comErro = {};
  bool _cpfJaCadastrado = false;

  /// LGPD: a conta só é criada com o Aviso de Privacidade aceito (o servidor confere).
  bool _aceitou = false;

  @override
  void initState() {
    super.initState();
    _carregarEstadosCivis();
  }

  Future<void> _carregarEstadosCivis() async {
    try {
      final lista = await UsuarioServico.estadosCivis();
      if (mounted) setState(() => _estadosCivis = lista);
    } on SemConexao {
      if (mounted) setState(() => _erro = SemConexao.mensagem);
    }
  }

  @override
  void dispose() {
    for (final controle in _textos.values) {
      controle.dispose();
    }
    super.dispose();
  }

  String _valor(String campo) => switch (campo) {
    'sex' => _sexo ?? '',
    'marital_status_id' => _estadoCivilId?.toString() ?? '',
    _ => _textos[campo]!.text.trim(),
  };

  /// Tira a marca de erro do campo quando a pessoa mexe nele.
  void _mexeu(String campo) {
    if (!_comErro.contains(campo) && !(campo == 'cpf' && _cpfJaCadastrado)) {
      return;
    }
    setState(() {
      _comErro = {..._comErro}..remove(campo);
      if (campo == 'cpf') _cpfJaCadastrado = false;
    });
  }

  bool _marcarVazios(List<String> campos) {
    final vazios = campos.where((c) => _valor(c).isEmpty).toSet();
    if (vazios.isEmpty) return false;
    setState(() {
      _erro = 'Por favor, preencha todos os campos desta etapa.';
      _comErro = vazios;
    });
    return true;
  }

  void _proximaEtapa() {
    setState(() {
      _erro = null;
      _comErro = {};
    });
    if (_marcarVazios(_etapa1)) return;
    if (dataParaIso(_valor('birthday')) == null) {
      setState(() {
        _erro = 'Informe a data de nascimento no formato dd/mm/aaaa.';
        _comErro = {'birthday'};
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _etapa = 2);
  }

  Future<void> _finalizar() async {
    setState(() {
      _erro = null;
      _comErro = {};
    });
    if (_marcarVazios(_etapa2)) return;
    final senha = _textos['password']!.text;
    final erroSenha = conferirNovaSenha(
      senha,
      _textos['password_confirmation']!.text,
    );
    if (erroSenha != null) {
      setState(() {
        _erro = erroSenha;
        _comErro = {
          erroSenha.contains('coincidem')
              ? 'password_confirmation'
              : 'password',
        };
      });
      return;
    }
    if (!_aceitou) {
      setState(() {
        _erro = 'Para criar a conta, aceite o Aviso de Privacidade.';
        _comErro = {'aceite_privacidade'};
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _carregando = true);
    final erro = await context.read<Sessao>().cadastrar({
      'name': _valor('name'),
      'cpf': soDigitos(_valor('cpf')),
      'birthday': dataParaIso(_valor('birthday')),
      'sex': _sexo,
      'marital_status_id': _estadoCivilId,
      'email': _valor('email'),
      'phone': soDigitos(_valor('phone')),
      'password': senha,
      'password_confirmation': _textos['password_confirmation']!.text,
      'aceite_privacidade': _aceitou,
    });

    if (!mounted) return;
    if (erro == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conta criada com sucesso!')),
      );
      context.go(destinoSeguro(widget.voltar) ?? '/');
      return;
    }
    setState(() {
      _carregando = false;
      _erro = erro.mensagem;
      final campo = erro.campo;
      if (campo != null) {
        _comErro = {campo};
        if (_etapa1.contains(campo)) _etapa = 1;
        _cpfJaCadastrado =
            campo == 'cpf' && erro.mensagem.startsWith('CPF já cadastrado');
      }
    });
  }

  void _irParaEntrar() =>
      context.pushReplacement(comVoltar(telaEntrar, widget.voltar));

  @override
  Widget build(BuildContext context) {
    final veioDeInscricao = widget.voltar?.startsWith('/atividade/') ?? false;
    return MolduraAcesso(
      aoVoltar: _etapa == 2
          ? () => setState(() {
              _etapa = 1;
              _erro = null;
              _comErro = {};
            })
          : () => context.canPop() ? context.pop() : context.go('/'),
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Etapas(etapa: _etapa),
          const SizedBox(height: 18),
          TitulosAcesso(
            sobretitulo: 'Etapa $_etapa de 2',
            titulo: 'Criar conta',
            subtitulo: _etapa == 2
                ? 'Quase lá! Agora só faltam seu contato e uma senha.'
                : veioDeInscricao
                ? 'Crie sua conta para concluir a inscrição. Leva cerca de 2 minutos.'
                : 'Leva cerca de 2 minutos. Seus dados ajudam a equipe a cuidar de cada inscrição.',
          ),
          const SizedBox(height: 20),
          if (_erro != null) ...[CaixaErro(_erro!), const SizedBox(height: 16)],
          ...(_etapa == 1 ? _camposEtapa1() : _camposEtapa2()),
          const SizedBox(height: 14),
          TextoComLink(
            texto: 'Já tem uma conta?',
            link: 'Faça login',
            aoTocar: _irParaEntrar,
          ),
        ],
      ),
    );
  }

  List<Widget> _camposEtapa1() => [
    CampoTexto(
      rotulo: 'Nome completo',
      controle: _textos['name']!,
      dica: 'Como está no documento',
      mascara: mascaraNome,
      maiusculas: TextCapitalization.words,
      autofill: const [AutofillHints.name],
      comErro: _comErro.contains('name'),
      aoMudar: (_) => _mexeu('name'),
    ),
    const SizedBox(height: 16),
    CampoTexto(
      rotulo: 'CPF',
      controle: _textos['cpf']!,
      dica: '000.000.000-00',
      teclado: TextInputType.number,
      mascara: mascaraCpf,
      comErro: _comErro.contains('cpf'),
      aoMudar: (_) => _mexeu('cpf'),
    ),
    if (_cpfJaCadastrado)
      Align(
        alignment: Alignment.centerLeft,
        child: TextoComLink(
          texto: 'Este CPF já tem uma conta.',
          link: 'Fazer login',
          aoTocar: _irParaEntrar,
        ),
      ),
    const SizedBox(height: 16),
    CampoTexto(
      rotulo: 'Data de nascimento',
      controle: _textos['birthday']!,
      dica: 'dd/mm/aaaa',
      teclado: TextInputType.number,
      mascara: mascaraData,
      comErro: _comErro.contains('birthday'),
      aoMudar: (_) => _mexeu('birthday'),
    ),
    const SizedBox(height: 16),
    const Rotulo('Sexo'),
    const SizedBox(height: 6),
    OpcoesLadoALado(
      opcoes: const {'M': 'Masculino', 'F': 'Feminino'},
      selecionada: _sexo,
      comErro: _comErro.contains('sex'),
      aoEscolher: (valor) {
        setState(() => _sexo = valor);
        _mexeu('sex');
      },
    ),
    const SizedBox(height: 16),
    const Rotulo('Estado civil'),
    const SizedBox(height: 6),
    DropdownButtonFormField<int>(
      initialValue: _estadoCivilId,
      hint: const Text('Selecione'),
      style: const TextStyle(
        fontSize: 18,
        color: Cores.tinta,
        fontFamily: Fontes.texto,
      ),
      dropdownColor: Cores.pergaminho,
      decoration: InputDecoration(
        errorText: _comErro.contains('marital_status_id') ? '' : null,
        errorStyle: const TextStyle(height: 0, fontSize: 0),
      ),
      items: [
        for (final estado in _estadosCivis)
          DropdownMenuItem(value: estado.id, child: Text(estado.titulo)),
      ],
      onChanged: (valor) {
        setState(() => _estadoCivilId = valor);
        _mexeu('marital_status_id');
      },
    ),
    const SizedBox(height: 22),
    BotaoPrincipal(texto: 'Próximo →', aoTocar: _proximaEtapa),
  ];

  List<Widget> _camposEtapa2() => [
    CampoTexto(
      rotulo: 'E-mail',
      controle: _textos['email']!,
      dica: 'nome@email.com',
      teclado: TextInputType.emailAddress,
      autofill: const [AutofillHints.email],
      comErro: _comErro.contains('email'),
      aoMudar: (_) => _mexeu('email'),
    ),
    const SizedBox(height: 16),
    CampoTexto(
      rotulo: 'Telefone (WhatsApp)',
      controle: _textos['phone']!,
      dica: '(00) 00000-0000',
      teclado: TextInputType.phone,
      mascara: mascaraTelefone,
      autofill: const [AutofillHints.telephoneNumber],
      comErro: _comErro.contains('phone'),
      aoMudar: (_) => _mexeu('phone'),
    ),
    const SizedBox(height: 16),
    CampoTexto(
      rotulo: 'Senha',
      controle: _textos['password']!,
      dica: 'Crie uma senha',
      ajuda: 'Pelo menos 6 caracteres, sem espaços.',
      senha: true,
      autofill: const [AutofillHints.newPassword],
      comErro: _comErro.contains('password'),
      aoMudar: (_) => _mexeu('password'),
    ),
    const SizedBox(height: 16),
    CampoTexto(
      rotulo: 'Confirmar senha',
      controle: _textos['password_confirmation']!,
      dica: 'Digite a senha novamente',
      senha: true,
      acao: TextInputAction.done,
      comErro: _comErro.contains('password_confirmation'),
      aoMudar: (_) => _mexeu('password_confirmation'),
      aoConfirmar: (_) => _finalizar(),
    ),
    const SizedBox(height: 16),
    _CaixaAceite(
      aceitou: _aceitou,
      comErro: _comErro.contains('aceite_privacidade'),
      aoMudar: (valor) => setState(() {
        _aceitou = valor;
        _comErro = {..._comErro}..remove('aceite_privacidade');
      }),
      aoVerAviso: () => context.push(telaPrivacidade),
    ),
    const SizedBox(height: 22),
    BotaoPrincipal(
      texto: 'Finalizar',
      textoCarregando: 'Enviando...',
      carregando: _carregando,
      aoTocar: _finalizar,
    ),
  ];
}

/// "Li e aceito o Aviso de Privacidade" (LGPD, arts. 8º e 9º).
class _CaixaAceite extends StatelessWidget {
  const _CaixaAceite({
    required this.aceitou,
    required this.comErro,
    required this.aoMudar,
    required this.aoVerAviso,
  });

  final bool aceitou;
  final bool comErro;
  final ValueChanged<bool> aoMudar;
  final VoidCallback aoVerAviso;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      decoration: BoxDecoration(
        color: comErro ? const Color(0xFFFDF5F4) : Cores.douradoSuave,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: comErro ? Cores.erroBorda : Cores.bordaSuave),
      ),
      child: Row(
        children: [
          Checkbox(
            value: aceitou,
            activeColor: Cores.azul,
            onChanged: (v) => aoMudar(v ?? false),
          ),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                GestureDetector(
                  onTap: () => aoMudar(!aceitou),
                  child: const Text(
                    'Li e aceito o ',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
                GestureDetector(
                  onTap: aoVerAviso,
                  child: const Text(
                    'Aviso de Privacidade',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Cores.azul,
                      decoration: TextDecoration.underline,
                      decorationColor: Cores.ouro,
                    ),
                  ),
                ),
                const Text('.', style: TextStyle(fontSize: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "① Seus dados ── ② Contato e senha"
class _Etapas extends StatelessWidget {
  const _Etapas({required this.etapa});

  final int etapa;

  @override
  Widget build(BuildContext context) {
    Widget numero(String texto, {required bool ativo}) => Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ativo ? Cores.azul : Cores.pergaminho,
        border: Border.all(color: ativo ? Cores.azul : Cores.borda),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: ativo ? Colors.white : Cores.tinta3,
        ),
      ),
    );
    const estilo = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

    return Semantics(
      label: 'Etapa $etapa de 2',
      child: Row(
        children: [
          numero(etapa == 2 ? '✓' : '1', ativo: true),
          const SizedBox(width: 6),
          const Text('Seus dados', style: estilo),
          Expanded(
            child: Container(
              height: 2,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: etapa == 2 ? Cores.azul : Cores.bordaSuave,
            ),
          ),
          numero('2', ativo: etapa == 2),
          const SizedBox(width: 6),
          Text(
            'Contato e senha',
            style: estilo.copyWith(
              color: etapa == 2 ? Cores.tinta : Cores.tinta3,
            ),
          ),
        ],
      ),
    );
  }
}
