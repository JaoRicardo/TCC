// O aviso de cada inscrição no cartão do Início e os grupos da aba Minhas
// inscrições. Mesmas regras de front-acamp/src/routes/dashboard/+page.svelte
// (avisoDoCartao) e de dashboard/formularios/+page.svelte (Meus formulários).

import '../modelos/inscricao.dart';
import 'bloco_inscricao.dart';
import 'datas.dart';

/// O aviso do cartão: [antes] + [forte] (em negrito) + [depois].
class AvisoDoCartao {
  const AvisoDoCartao(
    this.tom,
    this.forte, {
    this.antes = '',
    this.depois = '',
  });

  final Tom tom;
  final String antes;
  final String forte;
  final String depois;

  String get texto => '$antes$forte$depois';
}

const _encerradas = {
  'Cancelada pela organização': 'Inscrição cancelada pela organização',
  'Recusada': 'Inscrição recusada',
  'Prazo Perdido': 'Prazo perdido',
  'Desistência': 'Você desistiu desta inscrição',
  'Retirado do sorteio': 'Retirado do sorteio',
  'Casal não confirmado': 'Casal não confirmado antes do sorteio',
};

AvisoDoCartao avisoDoCartao(MinhaInscricao i) {
  final aviso = _avisoSemPagamento(i);
  // Qualquer inscrição ativa com pagamento registrado (até adiantado) mostra a data.
  final pagoEm = i.pagoEm;
  if (pagoEm != null &&
      aviso.tom != Tom.cancel &&
      !aviso.depois.contains('pago em') &&
      !aviso.depois.contains('vaga já paga')) {
    return AvisoDoCartao(
      aviso.tom,
      aviso.forte,
      antes: aviso.antes,
      depois:
          aviso.depois +
          ((i.pagamento?.herdado ?? false)
              ? ' · vaga já paga'
              : ' · pago em ${diaMes(pagoEm)}'),
    );
  }
  return aviso;
}

AvisoDoCartao _avisoSemPagamento(MinhaInscricao i) {
  final p = i.pagamento;
  // Já precisa pagar (direto com a organização) e ainda não pagou.
  if (p != null && p.situacao == 'nao_pago' && p.precisaPagar) {
    return AvisoDoCartao(
      Tom.espera,
      'Falta o pagamento',
      depois: p.prazo != null ? ' · pague até ${diaMes(p.prazo!)}' : '',
    );
  }
  final garantida =
      (i.evento && i.status == 'Inscrito') || i.status == 'Formulário Enviado';
  if (garantida) {
    return AvisoDoCartao(
      Tom.ok,
      'Vaga garantida',
      // Suplente chamado para a vaga de quem pagou e saiu: não pagou nada.
      depois: (p?.herdado ?? false)
          ? ' · vaga já paga'
          : i.pagoEm != null
          ? ' · pago em ${diaMes(i.pagoEm!)}'
          : '',
    );
  }
  final encerrada = _encerradas[i.status];
  if (encerrada != null) return AvisoDoCartao(Tom.cancel, encerrada);
  switch (i.status) {
    case 'Correção pedida':
      return AvisoDoCartao(
        Tom.espera,
        'Correção pedida',
        depois: i.prazoCorrecao != null
            ? ' · corrija até ${diaMes(i.prazoCorrecao!)}'
            : '',
      );
    case 'Inscrição em andamento':
      return const AvisoDoCartao(Tom.espera, 'Falta concluir a inscrição');
    case 'Aguardando cônjuge':
      return i.euConfirmoOCasal
          ? const AvisoDoCartao(
              Tom.espera,
              'Falta você confirmar a inscrição do casal',
            )
          : const AvisoDoCartao(
              Tom.espera,
              'aguardando o cônjuge confirmar',
              antes: 'Inscrição do casal · ',
            );
    case 'Inscrito':
      if (i.evento) return const AvisoDoCartao(Tom.ok, 'Você está inscrito(a)');
      if (i.naoSorteado) {
        return const AvisoDoCartao(Tom.cinza, 'Não sorteado(a) desta vez');
      }
      return const AvisoDoCartao(
        Tom.pend,
        'aguardando o sorteio',
        antes: 'Você está inscrito(a) · ',
      );
    case 'Suplente':
      return const AvisoDoCartao(
        Tom.espera,
        'Suplente',
        antes: 'Você está inscrito(a) · ',
      );
  }
  return AvisoDoCartao(Tom.ok, i.status, antes: 'Você está inscrito(a) · ');
}

// ─── Minhas inscrições ───────────────────────────────────────────────────

/// Situações em que a pessoa tem um formulário para responder ou rever.
/// Evento com formulário: "em andamento" até enviar, "Inscrito" depois.
/// Correção pedida reabre o formulário até o prazo dela.
const _statusComFormulario = {
  'Sorteado',
  'Indicado',
  'Formulário Enviado',
  'Inscrição em andamento',
  'Inscrito',
  'Correção pedida',
};

bool temFormularioParaMostrar(MinhaInscricao i) =>
    i.temFormulario && _statusComFormulario.contains(i.status);

bool correcaoPedida(MinhaInscricao i) => i.status == 'Correção pedida';

class GruposDeInscricoes {
  const GruposDeInscricoes(this.paraResponder, this.enviados, this.outras);

  final List<MinhaInscricao> paraResponder;
  final List<MinhaInscricao> enviados;

  /// Inscrições sem formulário (ainda) — aguardando sorteio, suplente,
  /// encerradas… (desistências ficam de fora).
  final List<MinhaInscricao> outras;

  bool get vazio => paraResponder.isEmpty && enviados.isEmpty && outras.isEmpty;
}

GruposDeInscricoes agruparInscricoes(List<MinhaInscricao> lista) {
  final comFormulario = lista.where(temFormularioParaMostrar).toList();
  return GruposDeInscricoes(
    comFormulario
        .where((i) => correcaoPedida(i) || !i.formularioEnviado)
        .toList(),
    comFormulario
        .where((i) => !correcaoPedida(i) && i.formularioEnviado)
        .toList(),
    lista
        .where((i) => !comFormulario.contains(i) && i.status != 'Desistência')
        .toList(),
  );
}

DateTime? prazoParaResponder(MinhaInscricao i) =>
    correcaoPedida(i) ? i.prazoCorrecao : i.prazoFormulario;

/// Dias até o fim do dia do prazo (0 = último dia; negativo = passou).
int? diasRestantes(DateTime? prazo, DateTime hoje) =>
    prazo == null ? null : difDias(hoje, prazo);

/// "Faltam 5 dias: responda até 05/01/2027."
String textoDoPrazo(MinhaInscricao i, DateTime hoje) {
  final prazo = prazoParaResponder(i);
  final dias = diasRestantes(prazo, hoje);
  if (prazo == null || dias == null) return 'Sem prazo definido.';
  final ate = 'até ${dataCompleta(prazo)}';
  if (dias < 0) return 'O prazo terminou em ${dataCompleta(prazo)}.';
  if (dias == 0) return 'Último dia: responda $ate.';
  if (dias == 1) return 'Falta 1 dia: responda $ate.';
  return 'Faltam $dias dias: responda $ate.';
}

/// Prazo em até 2 dias: o cartão fica em destaque.
bool prazoUrgente(MinhaInscricao i, DateTime hoje) {
  final dias = diasRestantes(prazoParaResponder(i), hoje);
  return dias != null && dias <= 2;
}

String? textoDoPagamento(MinhaInscricao i) {
  final p = i.pagamento;
  final pagoEm = p?.pagoEm ?? i.pagoEm;
  if (pagoEm != null) return 'Pago em ${dataCompleta(pagoEm)}.';
  if (i.isPago) return 'Inscrição paga.';
  if (i.status == 'Suplente') {
    return 'Suplente só paga se for chamado para uma vaga.';
  }
  if (p != null && p.precisaPagar && p.valor > 0) {
    final ate = p.prazo != null ? ' até ${dataCompleta(p.prazo!)}' : '';
    return 'Pague ${reais(p.valor)} diretamente com a organização$ate.';
  }
  return null;
}
