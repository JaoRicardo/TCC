<?php
declare(strict_types=1);

namespace App\Controller\Api\V1;

use AllowDynamicProperties;
use App\Controller\Api\ApiController;
use App\Model\Table\FormCorrectionsTable;
use App\Model\Table\UserDocumentsTable;
use App\Service\CasalService;
use App\Service\CategoriasService;
use App\Service\FormulariosService;
use App\Service\PagamentoService;
use App\Service\ParticipacoesService;
use App\Service\PrazoFormularioService;
use App\Service\SorteioService;
use Cake\Datasource\EntityInterface;
use Cake\Http\Response;
use Cake\I18n\DateTime;

#[AllowDynamicProperties]
class InscricoesController extends ApiController
{
    public function initialize(): void
    {
        parent::initialize();
        $this->PreRegistrations            = $this->fetchTable('PreRegistrations');
        $this->Activities                  = $this->fetchTable('Activities');
        $this->ActivitiesCategoriesSectors = $this->fetchTable('ActivitiesCategoriesSectors');
        $this->AcsSectorsUsers             = $this->fetchTable('ActivitiesCategoriesSectorsUsers');
        $this->Answers                     = $this->fetchTable('Answers');
        $this->Questions                   = $this->fetchTable('Questions');
        $this->Addresses                   = $this->fetchTable('Addresses');
        $this->Campings                    = $this->fetchTable('Campings');
        $this->prazoFormularioService      = new PrazoFormularioService();
        $this->pagamentoService            = new PagamentoService();
    }

    /**
     * Status de acampamento em que a pessoa tem formulário para responder: só
     * quem tem vaga (decisão do usuário em 2026-11-26). O suplente na fila não
     * responde; recebe o formulário quando é chamado (vira "Sorteado"), com
     * prazo contado da chamada.
     */
    private const STATUS_COM_FORMULARIO = ['Sorteado', 'Indicado', 'Formulário Enviado', 'Correção pedida'];

    /** Situações em que a organização pediu correção do formulário enviado. */
    private const STATUS_CORRECAO = ['Correção pedida'];

    /** Cache de acampamentos por id, para não reconsultar o mesmo a cada inscrição. */
    private array $campingsCache = [];

    /** Pedido de correção aberto por inscrição (null = sem pedido), para as listas não consultarem um a um. */
    private array $correcoesCache = [];

    /** Cache de "categoria+tipo tem formulário montado?", usado na listagem. */
    private array $formulariosCache = [];

    /**
     * GET /activities/{id}/elegibilidade — para a pessoa logada: pode se
     * inscrever como campista e como servo? Quando não pode, vem o código do
     * motivo (a página escolhe o texto) e a mensagem do servidor. Evento: só
     * "participante", sempre liberado (as vagas e o prazo são conferidos na hora).
     */
    public function elegibilidade(int $activityId): Response
    {
        $this->request->allowMethod(['get']);
        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        $activity = $this->Activities->find()
            ->contain(['Categories'])
            ->where(['Activities.id' => $activityId, 'Activities.deleted IS' => null])
            ->first();
        if (!$activity) return $this->apiError('Atividade não encontrada', 404);

        $resultado = fn(?array $erro) => [
            'pode'     => $erro === null,
            'codigo'   => $erro['codigo'] ?? null,
            'mensagem' => $erro['mensagem'] ?? null,
        ];
        if ($activity->camping_id === null) {
            $erro = $this->foraDaFaixaEtaria($identity, $activity);

            return $this->apiResponse(['data' => ['participante' => $resultado($erro) + [
                // "de 18 a 35 anos" — para o aviso da página antes de tentar.
                'faixa' => $this->textoDaFaixa($activity),
            ]]]);
        }

        return $this->apiResponse(['data' => [
            'campista' => $resultado($this->checkAcampamentoEligibility($identity, $activity, 'Campista')),
            'servo'    => $resultado($this->checkAcampamentoEligibility($identity, $activity, 'Servo')),
        ]]);
    }

    // POST /api/v1/activities/{id}/inscricoes
    public function subscribe(int $activityId): Response
    {
        $this->request->allowMethod(['post']);

        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        $activity = $this->Activities->find()
            ->contain(['Categories'])
            ->where(['Activities.id' => $activityId, 'Activities.deleted IS' => null])
            ->first();

        if (!$activity) {
            return $this->apiError('Atividade não encontrada', 404);
        }

        $jaInscrito = $this->PreRegistrations->find()
            ->where([
                'user_id'    => $identity->id,
                'activity_id' => $activityId,
                'deleted IS' => null,
            ])
            ->count();

        if ($jaInscrito > 0) {
            return $this->apiError('Você já está inscrito nesta atividade', 422);
        }

        $tipo = ucfirst(strtolower($this->request->getData('tipo') ?? 'campista'));
        if (!in_array($tipo, ['Campista', 'Servo', 'Participante'], true)) {
            return $this->apiError('Tipo inválido. Use Campista, Servo ou Participante', 422);
        }

        // A hierarquia de categorias (idade, estado civil, pré-requisitos e a regra de
        // "campista uma vez, depois só servo") só existe para Acampamentos — Eventos
        // (Evento Geral, Celebração) não têm essa estrutura e ficam sem restrição aqui.
        if ($activity->camping_id !== null) {
            $foraDoPeriodo = $this->foraDoPeriodoDeInscricao($activity, $tipo);
            if ($foraDoPeriodo !== null) {
                return $this->apiError($foraDoPeriodo, 422);
            }
            $erro = $this->checkAcampamentoEligibility($identity, $activity, $tipo);
            if ($erro !== null) {
                return $this->apiError($erro['mensagem'], 422);
            }
        } else {
            // Evento: sem sorteio, por ordem de chegada até o fim das inscrições
            // (sem data, até o início do evento) ou até acabarem as vagas. Com
            // formulário, a vaga só fica garantida quando a pessoa envia.
            $inicioDasInscricoes = $activity->participant_registration_start_date;
            if ($inicioDasInscricoes && $inicioDasInscricoes->getTimestamp() > time()) {
                return $this->apiError('As inscrições deste evento abrem em ' . $this->dataDoDia($inicioDasInscricoes) . '.', 422);
            }
            $fimDasInscricoes = $activity->participant_registration_end_date ?? $activity->start_date;
            if ($fimDasInscricoes && $fimDasInscricoes->getTimestamp() < time()) {
                return $this->apiError('As inscrições deste evento terminaram.', 422);
            }
            if (!$this->eventoTemVaga($activity)) {
                return $this->apiError('As vagas deste evento acabaram.', 422);
            }
            $foraDaFaixa = $this->foraDaFaixaEtaria($identity, $activity);
            if ($foraDaFaixa !== null) {
                return $this->apiError($foraDaFaixa['mensagem'], 422);
            }
        }

        // Casado(a)/união estável precisa informar o CPF do(a) cônjuge, e essa pessoa
        // precisa já estar cadastrada (o pareamento do sorteio de Casais depende disso).
        $maritalTitle = $this->fetchTable('MaritalStatuses')->find()
            ->where(['id' => $identity->marital_status_id])
            ->first()?->title;
        $exigeConjuge = in_array($maritalTitle, ['Casado', 'União estável'], true);

        $spouseCpf = $this->request->getData('spouse_cpf');
        if ($exigeConjuge && !$spouseCpf) {
            return $this->apiError("Como seu estado civil é \"{$maritalTitle}\", é necessário informar o CPF do(a) cônjuge para se inscrever.", 422);
        }

        // Campista no acampamento de Casais: o casal se inscreve junto e o
        // cônjuge confirma depois (CasalService).
        $doCasal = $activity->camping_id !== null && $tipo === 'Campista' && CategoriasService::soCasais($activity->category);
        if ($doCasal && !$spouseCpf) {
            return $this->apiError('Informe o CPF do(a) seu cônjuge: no acampamento de Casais, vocês se inscrevem juntos.', 422);
        }

        $spouseId = null;
        $spouse = null;
        if ($spouseCpf) {
            if (!$this->fetchTable('Users')->isValidCpf($spouseCpf)) {
                return $this->apiError('CPF do(a) cônjuge inválido. Confira os números.', 422);
            }
            $spouseCpfClean = preg_replace('/\D/', '', $spouseCpf);
            $spouse = $this->fetchTable('Users')->find()->where(['cpf' => $spouseCpfClean, 'deleted IS' => null])->first();
            if ($spouse) {
                $spouseId = $spouse->id;
            } elseif ($exigeConjuge || $doCasal) {
                return $this->apiError('CPF do(a) cônjuge não encontrado. Ele(a) precisa estar cadastrado(a) no sistema antes da inscrição.', 422);
            }
        }

        if ($doCasal) {
            $erroDoConjuge = $this->conjugeNaoPodeEntrar($identity, $spouse, $activity);
            if ($erroDoConjuge !== null) {
                return $this->apiError($erroDoConjuge, 422);
            }
        }

        // Endereço define elegibilidade de sorteio (só residentes de Primavera do
        // Leste/Poxoréu são sorteados) — se ainda não tem endereço salvo, exige aqui.
        $addressesTable  = $this->fetchTable('Addresses');
        $existingAddress = $addressesTable->find()
            ->where(['user_id' => $identity->id, 'deleted IS' => null])
            ->first();
        if (!$existingAddress) {
            // O cadastro guarda só cidade e CEP (rua, número e bairro saíram).
            $addrData = [
                'city' => trim((string)$this->request->getData('city')),
                'cep'  => preg_replace('/\D/', '', (string)$this->request->getData('cep')),
            ];
            if (in_array('', $addrData, true)) {
                return $this->apiError('Informe a cidade e o CEP para se inscrever.', 422);
            }
            $address = $addressesTable->newEntity(array_merge($addrData, ['user_id' => $identity->id]));
            if (!$addressesTable->save($address)) {
                return $this->apiResponse(['error' => 'Erro ao salvar endereço', 'errors' => $address->getErrors()], 422);
            }
        }

        if ($doCasal) {
            $preReg = (new CasalService())->inscrever((int)$identity->id, (int)$spouseId, $activityId);
        } else {
            $preReg = $this->PreRegistrations->newEntity([
                'subscription_type' => $tipo,
                'is_fee_paid'       => false,
                'is_quitter'        => false,
                'user_id'           => $identity->id,
                'activity_id'       => $activityId,
                'spouse_id'         => $spouseId,
            ]);

            if (!$this->PreRegistrations->save($preReg)) {
                return $this->apiResponse(['error' => 'Erro ao salvar inscrição', 'errors' => $preReg->getErrors()], 422);
            }
        }

        $preRegFull = $this->PreRegistrations->find()
            ->contain(['Activities.Categories', 'SelectionMethods'])
            ->where(['PreRegistrations.id' => $preReg->id])
            ->first();

        return $this->apiResponse(['data' => $this->serializeInscricao($preRegFull)], 201);
    }

    public function adminList(int $activityId): Response
    {
        $this->request->allowMethod(['get']);
        $identity = $this->requirePermissao('inscricoes');
        if ($identity instanceof Response) return $identity;

        // Os prazos vencidos (formulário e pagamento) valem antes de montar a lista.
        $this->prazoFormularioService->executarPrazosVencidos();

        $subs = $this->PreRegistrations->find()
            ->contain(['Users' => ['MaritalStatuses'], 'SelectionMethods', 'Activities'])
            ->where([
                'PreRegistrations.activity_id' => $activityId,
                'PreRegistrations.deleted IS'  => null,
                // Conta apagada não aparece na lista da organização.
                'Users.deleted IS'             => null,
            ])
            ->all()
            ->toArray();
        $this->carregarCorrecoes($subs);
        $quemRegistrou = $this->nomesDeQuemRegistrou($subs);

        $spouseIds = array_filter(array_column($subs, 'spouse_id'));
        $spousesMap = [];
        if ($spouseIds) {
            foreach ($this->fetchTable('Users')->find()->where(['id IN' => array_values($spouseIds)])->all() as $u) {
                $spousesMap[$u->id] = $u->cpf;
            }
        }

        // Cônjuge inscrito na mesma atividade (o vínculo pode estar gravado em
        // qualquer um dos dois), setor do servo e cidade: a tela junta o casal,
        // mostra o setor e explica quem não concorre ao sorteio.
        $porUsuario = [];
        foreach ($subs as $sub) {
            $porUsuario[$sub->subscription_type][$sub->user_id] = $sub;
        }
        $conjugeDe = function (object $sub) use ($porUsuario) {
            $mesmos = $porUsuario[$sub->subscription_type] ?? [];
            if ($sub->spouse_id && isset($mesmos[$sub->spouse_id])) return $mesmos[$sub->spouse_id];
            foreach ($mesmos as $outro) {
                if ($outro->spouse_id === $sub->user_id && $outro->id !== $sub->id) return $outro;
            }

            return null;
        };
        $userIds = array_values(array_unique(array_map(fn($s) => $s->user_id, $subs)));
        $cidades = [];
        if ($userIds) {
            foreach ($this->Addresses->find()->where(['user_id IN' => $userIds, 'deleted IS' => null])->all() as $end) {
                $cidades[$end->user_id] = $end->city;
            }
        }
        $setores = [];
        foreach (
            $this->fetchTable('ActivitiesCategoriesSectorsUsers')->find()
                ->contain(['ActivitiesCategoriesSectors' => ['CategoriesSectors' => ['Sectors']]])
                ->where([
                    'ActivitiesCategoriesSectors.activity_id' => $activityId,
                    'ActivitiesCategoriesSectors.deleted IS'  => null,
                ])
                ->all() as $linha
        ) {
            $setores[$linha->user_id] = [
                'nome'     => $linha->activities_categories_sector->categories_sector->sector->name ?? '',
                'lider'    => (bool)$linha->is_coordinator,
                'suplente' => (bool)$linha->is_substitute,
            ];
        }
        $geral = $this->fetchTable('ActivitiesGeneralServants')->find()
            ->where(['activity_id' => $activityId])
            ->all()
            ->map(fn($g) => $g->user_id)
            ->toArray();

        $result = [];
        foreach ($subs as $sub) {
            $user = $sub->user;
            $conjuge = $conjugeDe($sub);
            $cidade = $cidades[$sub->user_id] ?? null;
            $result[] = [
                'id'                  => $sub->id,
                'subscription_type'   => $sub->subscription_type,
                'metodo'              => $sub->selection_method?->method,
                'formularioEnviado'   => (bool)$sub->form_submitted,
                // Chamado da fila de suplentes para uma vaga aberta.
                'chamadoEm'           => $sub->promoted_at?->format('Y-m-d\TH:i'),
                'saiuEm'              => $sub->disqualified_at?->format('Y-m-d\TH:i'),
                'motivoSaida'         => $sub->disqualification_reason,
                'conjuge'             => $conjuge ? ['id' => $conjuge->id, 'user_id' => $conjuge->user_id, 'nome' => $conjuge->user->name] : null,
                'setor'               => $sub->subscription_type === 'Servo' ? ($setores[$sub->user_id] ?? null) : null,
                'servoGeral'          => $sub->subscription_type === 'Servo' && in_array($sub->user_id, $geral, true),
                'cidade'              => $cidade,
                // Só quem mora em Primavera do Leste/Poxoréu concorre ao sorteio.
                'daArea'              => SorteioService::moraNaArea($cidade),
                'status'              => $this->calcularStatus($sub),
                'motivo'              => $this->motivoDaSituacao($sub, $this->calcularStatus($sub)),
                'spouse_cpf'          => $sub->spouse_id ? ($spousesMap[$sub->spouse_id] ?? null) : null,
                'selection_method_id' => $sub->selection_method_id,
                'substitute_position' => $sub->substitute_position,
                'created'             => $sub->created?->format('Y-m-d\TH:i:s'),
                // Coluna "Pagamento" e janela "Pagamentos" (situacao null = não entra).
                'pagamento'           => $this->pagamentoService->resumo($sub, $sub->activity, $quemRegistrou),
                'user' => [
                    'id'             => $user->id,
                    'name'           => $user->name,
                    'cpf'            => $user->cpf,
                    'sex'            => $user->sex,
                    'birthday'       => $user->birthday ? $user->birthday->format('d/m/Y') : null,
                    'marital_status' => $user->marital_status?->title ?? 'Solteiro(a)',
                ]
            ];
        }

        return $this->apiResponse(['subscriptions' => $result]);
    }

    public function indicate(int $activityId): Response
    {
        $this->request->allowMethod(['post']);
        $identity = $this->requirePermissao('inscricoes');
        if ($identity instanceof Response) return $identity;

        $preRegId = $this->request->getData('pre_registration_id');
        $methodId = $this->request->getData('selection_method_id');

        if (!$preRegId || !$methodId) return $this->apiError('Faltam dados', 422);

        $preReg = $this->PreRegistrations->find()
            ->where(['id' => $preRegId, 'activity_id' => $activityId, 'deleted IS' => null])
            ->first();
        if (!$preReg) return $this->apiError('Inscrição não encontrada', 404);
        if ($preReg->awaiting_spouse) {
            return $this->apiError('Este casal ainda não confirmou a inscrição: o cônjuge precisa confirmar antes.', 422);
        }

        // Indicação vale para qualquer cidade (decisão do usuário, 2026-11-22):
        // só o sorteio fica restrito a Primavera do Leste e Poxoréu.

        $preReg->selection_method_id = $methodId;
        $preReg->substitute_position = null;
        if (!$this->PreRegistrations->save($preReg)) return $this->apiError('Erro ao salvar indicação', 422);
        $this->clearServoRaffleTrackingIfNeeded($preReg);

        // Casais: se essa inscrição tem cônjuge vinculado (nos dois sentidos — quem
        // declarou o CPF do outro no momento da inscrição pode ter sido qualquer um
        // dos dois), indica a inscrição do cônjuge junto, com o mesmo motivo — mesmo
        // que ele esteja só como suplente (um casal não fica com metade confirmada e
        // metade na fila de espera). Só não mexe se o cônjuge já tem vaga garantida
        // por outro caminho (sorteado titular ou já indicado por conta própria).
        $conjugeIndicado = false;
        $conjugePreReg = $this->findConjugePreReg($preReg);

        if ($conjugePreReg && $conjugePreReg->selection_method_id === null) {
            $conjugePreReg->selection_method_id = $methodId;
            $conjugePreReg->substitute_position = null;
            $this->PreRegistrations->save($conjugePreReg);
            $this->clearServoRaffleTrackingIfNeeded($conjugePreReg);
            $conjugeIndicado = true;
        }

        return $this->apiResponse([
            'message'          => 'Indicação salva com sucesso',
            'conjuge_indicado' => $conjugeIndicado,
        ]);
    }

    // DELETE /api/v1/inscricoes/{id}/indicacao  (admin — desfaz uma indicação por engano)
    public function removeIndication(int $id): Response
    {
        $this->request->allowMethod(['delete']);
        $identity = $this->requirePermissao('inscricoes');
        if ($identity instanceof Response) return $identity;

        $preReg = $this->PreRegistrations->find()
            ->contain(['SelectionMethods'])
            ->where(['PreRegistrations.id' => $id, 'PreRegistrations.deleted IS' => null])
            ->first();
        if (!$preReg) return $this->apiError('Inscrição não encontrada', 404);

        $metodo = $preReg->selection_method?->method;
        if ($preReg->selection_method_id === null || $metodo === 'Sorteio') {
            return $this->apiError('Esta inscrição não está indicada — só é possível remover indicações (não resultados de sorteio).', 422);
        }

        $preReg->selection_method_id = null;
        $preReg->substitute_position = null;
        $this->PreRegistrations->save($preReg);
        $this->clearServoRaffleTrackingIfNeeded($preReg);

        // Desfaz também a indicação do cônjuge, já que os dois foram indicados juntos.
        $conjugeRemovido = false;
        $conjugePreReg = $this->findConjugePreReg($preReg);
        if ($conjugePreReg && $conjugePreReg->selection_method_id !== null) {
            $conjugePreReg->selection_method_id = null;
            $conjugePreReg->substitute_position = null;
            $this->PreRegistrations->save($conjugePreReg);
            $this->clearServoRaffleTrackingIfNeeded($conjugePreReg);
            $conjugeRemovido = true;
        }

        return $this->apiResponse([
            'message'          => 'Indicação removida com sucesso',
            'conjuge_removido' => $conjugeRemovido,
        ]);
    }

    // Encontra a pré-inscrição do cônjuge na mesma atividade, em qualquer direção
    // do vínculo (quem declarou o CPF de quem no momento da inscrição varia).
    private function findConjugePreReg(object $preReg): ?object
    {
        $orConditions = [['spouse_id' => $preReg->user_id]];
        if ($preReg->spouse_id) {
            $orConditions[] = ['user_id' => $preReg->spouse_id];
        }

        return $this->PreRegistrations->find()
            ->where([
                'activity_id' => $preReg->activity_id,
                'id !='       => $preReg->id,
                'deleted IS'  => null,
                'OR'          => $orConditions,
            ])
            ->first();
    }

    // Ao indicar (ou remover a indicação de) um Servo, limpa qualquer vestígio de
    // sorteio de setor anterior para essa pessoa, para não sobrar posição/suplência
    // desatualizada na tela de resultado do sorteio.
    private function clearServoRaffleTrackingIfNeeded(object $preReg): void
    {
        if ($preReg->subscription_type !== 'Servo') return;

        $acsIds = $this->ActivitiesCategoriesSectors->find()
            ->where(['activity_id' => $preReg->activity_id, 'deleted IS' => null])
            ->all()
            ->map(fn($s) => $s->id)
            ->toArray();

        if (empty($acsIds)) return;

        $this->AcsSectorsUsers->updateAll(
            ['raffle_position' => null, 'is_substitute' => null],
            [
                'activities_categories_sector_id IN' => $acsIds,
                'user_id'                             => $preReg->user_id,
                'is_coordinator'                      => false,
            ]
        );
    }

    // DELETE /api/v1/inscricoes/{id}
    public function cancel(int $id): Response
    {
        $this->request->allowMethod(['delete']);

        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        $preReg = $this->PreRegistrations->find()
            ->where([
                'PreRegistrations.id'      => $id,
                'PreRegistrations.user_id' => $identity->id,
                'PreRegistrations.deleted IS' => null,
            ])
            ->first();

        if (!$preReg) {
            return $this->apiError('Inscrição não encontrada', 404);
        }

        // Casal esperando a confirmação: cancelar pelo cônjuge é dizer que não
        // está ciente; cancelar por quem inscreveu leva a do cônjuge junto.
        if ($preReg->awaiting_spouse) {
            $casal = new CasalService();
            if ($preReg->added_by_spouse) {
                $nome = $this->Activities->get($preReg->activity_id)->name;
                $casal->recusar($preReg, $casal->outraDoCasal($preReg), $nome);

                return $this->apiResponse(['deleted' => true]);
            }
            $casal->cancelarJunto($preReg);
        }

        $this->PreRegistrations->updateAll(
            ['deleted' => date('Y-m-d H:i:s')],
            ['id' => $id]
        );

        return $this->apiResponse(['deleted' => true]);
    }

    // GET /api/v1/me/inscricoes
    public function minhas(): Response
    {
        $this->request->allowMethod(['get']);

        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        // Oportunista: o painel do campista é a tela que ele mais abre, então é um
        // bom lugar para aplicar prazos de formulário já vencidos (desclassificar
        // quem não respondeu e chamar suplentes) sem depender de agendador.
        $this->prazoFormularioService->executarPrazosVencidos();

        $preRegs = $this->PreRegistrations->find()
            ->contain(['Activities.Categories', 'SelectionMethods'])
            ->where([
                'Activities.deleted IS'         => null, // atividade excluída some da área do participante
                'PreRegistrations.user_id'   => $identity->id,
                'PreRegistrations.deleted IS' => null,
            ])
            ->orderBy(['PreRegistrations.created' => 'DESC'])
            ->all();
        $this->carregarCorrecoes($preRegs->toArray());

        return $this->apiResponse([
            'data' => array_values(
                array_map([$this, 'serializeInscricao'], $preRegs->toArray())
            ),
        ]);
    }

    /**
     * GET /api/v1/admin/users/{userId}/inscricoes — inscrições da pessoa, só
     * para consulta na ficha do painel. "Em andamento" = a atividade ainda não
     * terminou. A situação é a mesma que a pessoa vê no site.
     */
    public function daPessoa(int $userId): Response
    {
        $this->request->allowMethod(['get']);

        $identity = $this->requirePermissao('usuarios');
        if ($identity instanceof Response) return $identity;

        $this->prazoFormularioService->executarPrazosVencidos();

        $preRegs = $this->PreRegistrations->find()
            ->contain(['Activities', 'SelectionMethods'])
            ->where([
                'Activities.deleted IS'       => null,
                'PreRegistrations.user_id'    => $userId,
                'PreRegistrations.deleted IS' => null,
            ])
            ->orderBy(['Activities.start_date' => 'DESC'])
            ->all();
        $this->carregarCorrecoes($preRegs->toArray());

        $hoje = new \DateTimeImmutable('today');
        $data = [];
        foreach ($preRegs as $preReg) {
            $activity = $preReg->activity;
            $fim = $activity->start_date?->modify('+' . max(0, (int)$activity->duration_days - 1) . ' days');
            $status = $this->calcularStatus($preReg);
            $data[] = [
                'id'        => $preReg->id,
                'atividade' => $activity->name,
                'ano'       => $activity->year ?? $activity->start_date?->format('Y'),
                'como'      => $this->ehEvento($preReg) ? 'Participante de evento' : $preReg->subscription_type,
                'status'    => $status,
                // Correção pedida, cancelada ou recusada: o motivo aparece embaixo da atividade.
                'motivo'    => $this->motivoDaSituacao($preReg, $status),
                'andamento' => $fim === null || $fim->format('Y-m-d') >= $hoje->format('Y-m-d'),
                // "Pago em {data} · {forma} · registrado por {nome}".
                'pagamento' => $preReg->is_fee_paid ? $this->resumoParaAPessoa($preReg, $activity) : null,
            ];
        }

        return $this->apiResponse(['data' => $data]);
    }

    // GET /api/v1/inscricoes/{id}/formulario
    public function formulario(int $id): Response
    {
        $this->request->allowMethod(['get']);

        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        // Aplica os prazos já vencidos antes de montar a tela: ninguém deve ver um
        // formulário aberto cujo prazo já passou (nem conseguir enviar depois disso).
        $this->prazoFormularioService->executarPrazosVencidos();

        $preReg = $this->PreRegistrations->find()
            ->contain(['Activities.Categories', 'SelectionMethods'])
            ->where([
                'Activities.deleted IS'         => null, // atividade excluída some da área do participante
                'PreRegistrations.id'         => $id,
                'PreRegistrations.user_id'    => $identity->id,
                'PreRegistrations.deleted IS' => null,
            ])
            ->first();

        if (!$preReg) {
            return $this->apiError('Inscrição não encontrada', 404);
        }

        $activity = $preReg->activity ?? null;
        $status   = $this->calcularStatus($preReg);
        $ehEvento = $this->ehEvento($preReg);

        // Com correção pedida, o prazo que aparece (e que fecha o formulário) é o da correção.
        $correcao     = $this->correcaoDa($preReg);
        $prazo        = $correcao ? $correcao->deadline : $this->prazoDoFormulario($preReg);
        $prazoVencido = $prazo !== null && $prazo->getTimestamp() < time();
        $fechaEm      = $this->limiteParaEnviar($preReg);

        $questions = $this->perguntasDoFormulario($preReg);

        // Três coisas diferentes, que antes estavam misturadas num único
        // "formulario_disponivel": (1) é a vez dessa pessoa responder,
        // (2) existe formulário montado para o acampamento dela, e
        // (3) o prazo ainda está aberto para mexer nas respostas.
        //
        // Suplente na fila não responde: o formulário abre quando ele é chamado
        // para uma vaga, com prazo contado da chamada (PrazoFormularioService).
        $statusPermite     = $this->statusPermiteFormulario($preReg, $status);
        $formularioMontado = !empty($questions);
        $temFormulario     = $statusPermite && $formularioMontado;
        $editavel          = $temFormulario && ($fechaEm === null || $fechaEm->getTimestamp() >= time());

        $respostas = [];
        foreach ($this->Answers->find()->where(['pre_registration_id' => $preReg->id, 'deleted IS' => null])->all() as $ans) {
            $respostas[(int)$ans->question_id] = $ans->answer;
        }

        return $this->apiResponse([
            'data' => [
                'status'                => $status,
                'formulario_disponivel' => $temFormulario,
                'formulario_montado'    => $formularioMontado,
                'editavel'              => $editavel,
                'motivo_indisponivel'   => $this->motivoFormularioIndisponivel(
                    $status,
                    $statusPermite,
                    $formularioMontado,
                    $prazoVencido,
                    $prazo,
                    (bool)$preReg->form_submitted,
                    $preReg->substitute_position !== null,
                    (string)$preReg->disqualification_reason,
                    $ehEvento,
                    (string)$preReg->disqualification_note
                ),
                // Evento: o formulário faz parte da inscrição, que só conclui no envio.
                'eh_evento'             => $ehEvento,
                'respondido'            => (bool)$preReg->form_submitted,
                // Primeiro envio (guardado desde 2026-11-15; envios anteriores vêm null).
                'enviado_em'            => $preReg->form_submitted_at?->format('Y-m-d\TH:i'),
                // Quando autorizou o uso das respostas sensíveis (LGPD, art. 11).
                'consentimento_em'      => $preReg->sensitive_consent_at?->format('Y-m-d\TH:i'),
                'total_perguntas'       => count($questions),
                'prazo'                 => $prazo === null ? null : [
                    'limite'      => $prazo->format('Y-m-d\TH:i'),
                    'vencido'     => $prazoVencido,
                    // Suplente vê o mesmo prazo, com outra explicação na tela.
                    'eh_suplente' => $status === 'Suplente',
                ],
                'atividade' => $activity ? [
                    'id'        => $activity->id,
                    'nome'      => $activity->name,
                    'categoria' => $activity->category->name ?? null,
                    // Regra da categoria: quem preenche é o responsável, na conta da criança.
                    'preenchidoPeloResponsavel' => (bool)($activity->category->filled_by_guardian ?? false),
                    'local'     => $activity->place,
                    'inicio'    => $activity->start_date?->format('Y-m-d\TH:i'),
                    'fim'       => $activity->start_date
                        ?->modify('+' . max(0, (int)$activity->duration_days - 1) . ' days')
                        ->format('Y-m-d'),
                ] : null,
                'perfil'    => $this->serializePerfilConfirmacao($identity),
                // Pedido de correção aberto (sem o nome de quem pediu).
                'correcao'  => $correcao ? array_diff_key(FormCorrectionsTable::resumo($correcao), ['por' => true]) : null,
                'sections'  => $temFormulario
                    ? $this->montarSections($questions, $respostas, $this->fetchTable('UserDocuments')->dasInscricoes([(int)$preReg->id])[(int)$preReg->id] ?? [])
                    : [],
                'pagamento' => $activity ? $this->serializePagamento($preReg, $activity) : null,
            ],
        ]);
    }

    /**
     * Mensagem pronta explicando por que a pessoa não pode responder/alterar o
     * formulário agora. Antes a tela dizia sempre "ainda não está disponível", o
     * que era enganoso: para um acampamento sem perguntas cadastradas ela abria
     * um formulário vazio que podia ser "enviado" sem nada dentro.
     */
    private function motivoFormularioIndisponivel(
        string $status,
        bool $statusPermite,
        bool $formularioMontado,
        bool $prazoVencido,
        mixed $prazo,
        bool $jaEnviado,
        bool $eraSuplente,
        string $motivoDesclassificacao = '',
        bool $ehEvento = false,
        string $nota = ''
    ): ?string {
        $prazoFmt = $prazo !== null ? $prazo->format('d/m/Y') . ' às ' . $prazo->format('H:i') : null;

        if ($status === 'Cancelada pela organização') {
            return 'A organização cancelou esta inscrição' . ($nota !== '' ? ": “{$nota}”" : '.');
        }
        if ($status === 'Recusada') {
            return 'A inscrição foi recusada: ' . ($nota !== '' ? $nota : 'a correção pedida pela organização não foi feita no prazo.');
        }

        if ($ehEvento) {
            if (!$statusPermite) return 'Esta inscrição foi cancelada, então não há formulário para responder.';
            if (!$formularioMontado) return null; // evento sem perguntas: a inscrição já está concluída
            if ($prazoVencido) {
                return $jaEnviado
                    ? "As inscrições terminaram em {$prazoFmt}. Suas respostas não podem mais ser alteradas."
                    : "As inscrições terminaram em {$prazoFmt} e o formulário não foi enviado, então a inscrição não foi concluída.";
            }

            return null;
        }

        if (!$statusPermite) {
            if ($status === 'Prazo Perdido' && $motivoDesclassificacao === PrazoFormularioService::MOTIVO_PRAZO_PAGAMENTO) {
                return 'O prazo para pagar a inscrição terminou e sua vaga ficou aberta para um suplente. '
                    . 'Procure a organização se achar que houve algum erro.';
            }
            if ($status === 'Prazo Perdido') {
                // A consequência é diferente para titular e suplente: um perde a
                // vaga, o outro perde o lugar na fila.
                return $eraSuplente
                    ? 'O prazo para responder o formulário terminou'
                        . ($prazoFmt ? " em {$prazoFmt}" : '')
                        . ' e você saiu da fila de suplentes, porque só é chamado quem já entregou o formulário. '
                        . 'Procure a organização se achar que houve algum erro.'
                    : 'O prazo para responder o formulário terminou'
                        . ($prazoFmt ? " em {$prazoFmt}" : '')
                        . ' e sua vaga ficou aberta para um suplente. Procure a organização se achar que houve algum erro.';
            }
            if ($status === 'Desistência') {
                return 'Esta inscrição foi cancelada, então não há formulário para responder.';
            }
            if ($status === 'Retirado do sorteio') {
                return 'Seus dados foram corrigidos e você não pode mais participar deste sorteio. Fale com a organização.';
            }
            if ($status === 'Suplente') {
                return 'Você está na lista de suplentes. O formulário abre se você for chamado(a) para uma vaga.';
            }

            return 'O formulário fica disponível depois que você for sorteado ou indicado neste acampamento.';
        }

        if (!$formularioMontado) {
            return 'A organização ainda não montou o formulário deste acampamento. '
                . 'Nada a fazer por aqui agora — você será avisado quando as perguntas estiverem prontas.';
        }

        if ($prazoVencido && !in_array($status, self::STATUS_CORRECAO, true)) {
            return $jaEnviado
                ? "O prazo terminou em {$prazoFmt}. Seu formulário já foi enviado e não pode mais ser alterado."
                : "O prazo para responder terminou em {$prazoFmt}.";
        }

        return null;
    }

    // Perguntas de um formulário (categoria + tipo de inscrição), na ordem de exibição.
    private function perguntasDoFormulario(object $preReg): array
    {
        $formulario = $this->formularioDaInscricao($preReg);
        if ($formulario === null) return [];

        return $this->Questions->find()
            ->contain(['Options', 'Sections'])
            ->where(FormulariosService::condicoes($formulario, 'Questions.') + ['Questions.deleted IS' => null])
            ->orderBy(['Sections.order' => 'ASC', 'Questions.order' => 'ASC'])
            ->all()
            ->toArray();
    }

    /**
     * Agrupa as perguntas nas seções, do jeito que a tela exibe. Pergunta de
     * arquivo leva o arquivo atual (mesmo antes do envio do formulário: ele
     * sobe na hora em que a pessoa escolhe).
     *
     * @param array<int, \Cake\Datasource\EntityInterface> $arquivos id da pergunta => arquivo
     */
    private function montarSections(array $questions, array $respostas, array $arquivos = []): array
    {
        $sectionsMap = [];

        foreach ($questions as $q) {
            $sId = $q->section->id ?? 0;
            if (!isset($sectionsMap[$sId])) {
                $sectionsMap[$sId] = [
                    'id'        => $sId,
                    'title'     => $q->section->title ?? 'Geral',
                    'order'     => $q->section->order ?? 0,
                    'questions' => [],
                ];
            }

            $sectionsMap[$sId]['questions'][] = [
                'id'                => $q->id,
                'text'              => $q->text,
                'type'              => $q->type,
                'isRequired'        => (bool)$q->is_required,
                'isSensitive'       => (bool)$q->is_sensitive,
                'order'             => $q->order,
                'dependsOnOptionId' => $q->depends_on_option_id,
                'options'           => array_map(
                    fn($o) => ['id' => $o->id, 'text' => $o->text],
                    $this->opcoesDaPergunta($q)
                ),
                'answer'            => $respostas[(int)$q->id] ?? null,
                'arquivo'           => $q->type === 'arquivo' ? UserDocumentsTable::resumo($arquivos[(int)$q->id] ?? null) : null,
            ];
        }

        $sections = array_values($sectionsMap);
        usort($sections, fn($a, $b) => $a['order'] <=> $b['order']);

        return $sections;
    }

    // Dados que o usuário já cadastrou, mostrados no topo do formulário só pra
    // confirmação — não são editáveis por aqui (mudança de perfil é outra tela).
    private function serializePerfilConfirmacao(object $identity): array
    {
        $user = $this->fetchTable('Users')->find()
            ->contain(['MaritalStatuses'])
            ->where(['Users.id' => $identity->id])
            ->first();

        $address = $this->Addresses->find()
            ->where(['user_id' => $identity->id, 'deleted IS' => null])
            ->first();

        return [
            'nome'          => $user->name,
            'cpf'           => $user->cpf,
            'telefone'      => $user->phone,
            'email'         => $user->email,
            'data_nascimento' => $user->birthday?->format('Y-m-d'),
            'sexo'          => $user->sex,
            'estado_civil'  => $user->marital_status->title ?? null,
            'endereco'      => $address ? [
                'cidade' => $address->city,
                'cep'    => $address->cep,
            ] : null,
        ];
    }

    /**
     * Bloco de pagamento exibido no fim do formulário.
     *
     * Duas regras do processo ficam aqui:
     * - **Suplente não paga.** A taxa só é cobrada de quem tem vaga de verdade.
     *   Se ele for chamado para uma vaga, o formulário abre e o pagamento
     *   aparece nesta mesma tela.
     * - Pagar vem **depois** do formulário enviado, e dentro da data de pagamento
     *   cadastrada na atividade. A pessoa paga direto com a organização, que
     *   registra no painel (PagamentoService).
     */
    /**
     * O resumo do pagamento para a própria pessoa: sem o nome de quem saiu da
     * vaga nem de quem entrou nela (são de outros participantes).
     */
    private function resumoParaAPessoa(object $preReg, object $activity): array
    {
        $resumo = $this->pagamentoService->resumo($preReg, $activity);
        unset($resumo['herdadoDe'], $resumo['passouPara']);

        return $resumo;
    }

    private function serializePagamento(object $preReg, object $activity): array
    {
        $valor    = $this->pagamentoService->valor($preReg, $activity);
        $prazoPag = $this->pagamentoService->prazo($preReg, $activity);

        return [
            'necessario'    => $valor > 0,
            'valor'         => $valor,
            'pago'          => (bool)$preReg->is_fee_paid,
            // Suplente aparece com a taxa informada, mas sem cobrança.
            'eh_suplente'   => $preReg->substitute_position !== null,
            'prazo_vencido' => $prazoPag !== null && $prazoPag->getTimestamp() < time(),
            'prazo'         => $this->formatarDataHora($prazoPag),
        ];
    }

    /**
     * POST /api/v1/inscricoes/{id}/arquivo (multipart: question_id e "arquivo")
     *
     * Resposta de uma pergunta do tipo "arquivo". O arquivo sobe na hora em que
     * a pessoa escolhe (não no "Enviar formulário"); a tela guarda o id que
     * volta daqui como a resposta. Cada inscrição envia o seu, e só enquanto o
     * formulário pode ser enviado ou corrigido.
     */
    public function enviarArquivo(int $id): Response
    {
        $this->request->allowMethod(['post']);

        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        $preReg = $this->inscricaoComFormularioAberto($id, $identity);
        if ($preReg instanceof Response) return $preReg;

        $questionId = (int)$this->request->getData('question_id');
        $pergunta = null;
        foreach ($this->perguntasDoFormulario($preReg) as $q) {
            if ((int)$q->id === $questionId && $q->type === 'arquivo') $pergunta = $q;
        }
        if (!$pergunta) {
            return $this->apiError('Esta pergunta não pede arquivo. Recarregue a página e tente de novo.', 422);
        }

        $novo = $this->fetchTable('UserDocuments')
            ->guardar($this->request->getUploadedFile('arquivo'), (int)$identity->id, (int)$preReg->id, $questionId);
        if (is_string($novo)) return $this->apiError($novo, 422);

        return $this->apiResponse(['data' => UserDocumentsTable::resumo($novo)], 201);
    }

    // POST /api/v1/inscricoes/{id}/formulario
    public function salvarFormulario(int $id): Response
    {
        $this->request->allowMethod(['post']);

        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        $preReg = $this->inscricaoComFormularioAberto($id, $identity);
        if ($preReg instanceof Response) return $preReg;

        $activity = $preReg->activity;
        $ehEvento = $this->ehEvento($preReg);
        $questions = $this->perguntasDoFormulario($preReg);

        // Sem perguntas cadastradas não existe "formulário enviado": antes dessa
        // checagem era possível enviar um formulário vazio e a inscrição ficava
        // marcada como respondida sem nenhum dado.
        if (empty($questions)) {
            return $this->apiError(
                'A organização ainda não montou o formulário ' . ($ehEvento ? 'deste evento' : 'deste acampamento')
                    . ', então não há nada para enviar.',
                422
            );
        }

        return $this->gravarRespostas($preReg, $questions, (int)$identity->id);
    }

    /**
     * A inscrição da pessoa, se o formulário dela ainda pode ser enviado ou
     * corrigido (situação permite e o prazo não fechou); senão, a resposta de erro.
     */
    private function inscricaoComFormularioAberto(int $id, object $identity): EntityInterface|Response
    {
        $this->prazoFormularioService->executarPrazosVencidos();

        $preReg = $this->PreRegistrations->find()
            ->contain(['Activities.Categories', 'SelectionMethods'])
            ->where([
                'Activities.deleted IS'         => null, // atividade excluída some da área do participante
                'PreRegistrations.id'         => $id,
                'PreRegistrations.user_id'    => $identity->id,
                'PreRegistrations.deleted IS' => null,
            ])
            ->first();

        if (!$preReg) {
            return $this->apiError('Inscrição não encontrada', 404);
        }

        $status = $this->calcularStatus($preReg);
        if (!$this->statusPermiteFormulario($preReg, $status)) {
            return $this->apiError(
                match ($status) {
                    'Prazo Perdido'              => 'O prazo para responder o formulário terminou.',
                    'Cancelada pela organização' => 'A organização cancelou esta inscrição.',
                    'Recusada'                   => 'Esta inscrição foi recusada.',
                    default                      => 'Formulário não disponível para esta inscrição',
                },
                422
            );
        }

        $activity = $preReg->activity ?? null;
        if (!$activity) {
            return $this->apiError('Atividade não encontrada', 404);
        }
        $ehEvento = $this->ehEvento($preReg);

        // Prazo fechado: não aceita mais nem primeira resposta nem correção.
        // (Evento: o prazo é o fim das inscrições. Correção pedida pela
        // organização: o prazo da correção.)
        $prazo = $this->limiteParaEnviar($preReg);
        if ($prazo !== null && $prazo->getTimestamp() < time()) {
            $quando = $prazo->format('d/m/Y') . ' às ' . $prazo->format('H:i');

            return $this->apiError(
                match (true) {
                    in_array($status, self::STATUS_CORRECAO, true) => "O prazo para corrigir o formulário terminou em {$quando}.",
                    $ehEvento => "As inscrições terminaram em {$quando}.",
                    default   => "O prazo para responder o formulário terminou em {$quando}.",
                },
                422
            );
        }

        return $preReg;
    }

    /**
     * Até quando a pessoa pode enviar: com correção pedida, o prazo da correção
     * (sem ele, o início da atividade); senão, o prazo do formulário (evento: o
     * fim das inscrições).
     */
    private function limiteParaEnviar(object $preReg): mixed
    {
        $correcao = $this->correcaoDa($preReg);
        if ($correcao) {
            return $correcao->deadline ?? $preReg->activity->start_date ?? null;
        }

        return $this->prazoDoFormulario($preReg);
    }

    /** Valida e grava as respostas enviadas (parte final de salvarFormulario). */
    private function gravarRespostas(EntityInterface $preReg, array $questions, int $quem): Response
    {
        $activity = $preReg->activity;
        $ehEvento = $this->ehEvento($preReg);
        $arquivos = $this->fetchTable('UserDocuments')->dasInscricoes([(int)$preReg->id])[(int)$preReg->id] ?? [];

        $enviadas = [];
        foreach ((array)($this->request->getData('answers') ?? []) as $item) {
            $qId = (int)($item['question_id'] ?? 0);
            if ($qId > 0) {
                $enviadas[$qId] = trim((string)($item['answer'] ?? ''));
            }
        }

        $visiveis = $this->perguntasVisiveis($questions, $enviadas);

        foreach ($questions as $q) {
            $qId = (int)$q->id;
            // Pergunta condicional que não está valendo (ex.: "Qual remédio?" para
            // quem respondeu que não toma remédio) não é exigida nem validada.
            if (!isset($visiveis[$qId])) continue;

            $valor = $enviadas[$qId] ?? '';
            // Arquivo: a resposta é o arquivo atual da pergunta (o que subiu por
            // último), seja qual for o id que a tela guardou.
            if ($q->type === 'arquivo' && $valor !== '') {
                if (!isset($arquivos[$qId])) {
                    return $this->apiError("O arquivo da pergunta \"{$q->text}\" não foi encontrado. Envie de novo.", 422);
                }
                $valor = (string)$arquivos[$qId]->id;
                $enviadas[$qId] = $valor;
            }
            if ($valor === '') {
                if ($q->is_required) {
                    return $this->apiError(
                        $q->type === 'arquivo'
                            ? "Envie o arquivo da pergunta \"{$q->text}\"."
                            : "A pergunta \"{$q->text}\" é obrigatória.",
                        422
                    );
                }
                continue;
            }

            $erro = $this->validarResposta($q, $valor);
            if ($erro !== null) {
                return $this->apiError($erro, 422);
            }
        }

        // LGPD, art. 11: resposta de saúde, religião etc. só é guardada com a
        // autorização da pessoa (ou do responsável), dada em cada envio.
        $temSensivel = false;
        foreach ($questions as $q) {
            if ($q->is_sensitive && isset($visiveis[(int)$q->id]) && ($enviadas[(int)$q->id] ?? '') !== '') $temSensivel = true;
        }
        $autorizou = filter_var($this->request->getData('consentimento_dados_sensiveis'), FILTER_VALIDATE_BOOLEAN);
        if ($temSensivel && !$autorizou) {
            return $this->apiResponse([
                'error'  => 'Para enviar, autorize o uso das respostas marcadas como dado sensível.',
                'codigo' => 'consentimento_dados_sensiveis',
            ], 422);
        }

        $salvas = 0;
        $semVaga = false;
        $ok = $this->Answers->getConnection()->transactional(function () use ($questions, $visiveis, $enviadas, $preReg, $activity, $ehEvento, $arquivos, $temSensivel, &$salvas, &$semVaga) {
            // Evento: a vaga só é garantida no primeiro envio, por ordem de chegada.
            // A linha do evento fica travada até o fim da transação, então dois
            // envios ao mesmo tempo não levam a mesma última vaga.
            if ($ehEvento && !$preReg->form_submitted) {
                $evento = $this->Activities->find()->where(['id' => $activity->id])->epilog('FOR UPDATE')->first();
                if (!$this->eventoTemVaga($evento)) {
                    $semVaga = true;

                    return false;
                }
            }

            // Inclui as excluídas: uma pergunta respondida de novo reaproveita a
            // mesma linha em vez de criar outra.
            $existentes = $this->Answers->find()
                ->where(['pre_registration_id' => $preReg->id])
                ->orderBy(['id' => 'ASC'])
                ->all()
                ->indexBy('question_id')
                ->toArray();
            $agora = date('Y-m-d H:i:s');

            foreach ($questions as $q) {
                $qId   = (int)$q->id;
                $valor = $enviadas[$qId] ?? '';

                if (!isset($visiveis[$qId]) || $valor === '') {
                    // Resposta que deixou de valer não pode continuar valendo: se a
                    // pessoa marcou "tem alergia: amendoim" e depois trocou para
                    // "não tem alergia", a ficha não pode continuar dizendo amendoim.
                    // Exclusão lógica: a linha fica no banco, marcada como excluída.
                    $antiga = $existentes[$qId] ?? null;
                    if ($antiga && $antiga->deleted === null) {
                        $antiga->deleted = $agora;
                        if (!$this->Answers->save($antiga)) return false;
                    }
                    // Arquivo removido (pergunta opcional) ou que deixou de valer sai junto.
                    if ($q->type === 'arquivo' && isset($arquivos[$qId])) {
                        $this->fetchTable('UserDocuments')->updateAll(
                            ['deleted' => $agora],
                            ['pre_registration_id' => $preReg->id, 'question_id' => $qId, 'deleted IS' => null]
                        );
                    }
                    continue;
                }

                $ans = $existentes[$qId] ?? $this->Answers->newEntity([
                    'pre_registration_id' => $preReg->id,
                    'question_id'         => $qId,
                ]);
                $ans->answer = $valor;
                $ans->deleted = null;

                if (!$this->Answers->save($ans)) {
                    return false;
                }
                $salvas++;
            }

            $preReg->form_submitted = true;
            if ($temSensivel) $preReg->sensitive_consent_at = DateTime::now();

            return (bool)$this->PreRegistrations->save($preReg);
        });

        if ($semVaga) {
            return $this->apiError('As vagas deste evento acabaram antes do envio, então a inscrição não foi concluída.', 422);
        }
        if (!$ok) {
            return $this->apiError('Não foi possível salvar o formulário. Tente novamente.', 500);
        }

        // Reenviou depois de a organização pedir correção: o pedido fecha e a
        // situação volta a "Formulário Enviado".
        $corrigiu = $this->correcaoDa($preReg) !== null;
        if ($corrigiu) {
            $this->fetchTable('FormCorrections')->resolver((int)$preReg->id, FormCorrectionsTable::REENVIADO, $quem);
            $this->fetchTable('UserChangeLogs')->registrar(
                (int)$preReg->user_id,
                $quem,
                "Formulário de {$activity->name} reenviado depois da correção."
            );
            $this->correcoesCache[(int)$preReg->id] = null;
        }

        return $this->apiResponse([
            'saved'            => $salvas,
            'message'          => 'Formulário salvo com sucesso',
            'correcao_enviada' => $corrigiu,
            'pagamento'        => $this->serializePagamento($preReg, $activity),
        ]);
    }

    /**
     * Quais perguntas estão valendo de fato, resolvendo as condicionais: uma
     * pergunta com `depends_on_option_id` só vale se a pergunta "mãe" (a dona
     * daquela opção) estiver valendo E tiver sido respondida com aquela opção.
     */
    private function perguntasVisiveis(array $questions, array $respostas): array
    {
        $perguntaDaOpcao = [];
        foreach ($questions as $q) {
            foreach ($this->opcoesDaPergunta($q) as $opt) {
                $perguntaDaOpcao[(int)$opt->id] = (int)$q->id;
            }
        }

        $visiveis = [];
        foreach ($questions as $q) {
            if ($q->depends_on_option_id === null) {
                $visiveis[(int)$q->id] = true;
            }
        }

        // Dependência pode ter mais de um nível, e a pergunta-mãe não é
        // necessariamente a anterior na lista — repete até parar de mudar.
        do {
            $mudou = false;
            foreach ($questions as $q) {
                $qId = (int)$q->id;
                if (isset($visiveis[$qId]) || $q->depends_on_option_id === null) continue;

                $dep = (int)$q->depends_on_option_id;
                $mae = $perguntaDaOpcao[$dep] ?? 0;

                // Opção que não existe mais: não dá para avaliar a condição, então
                // a pergunta é tratada como solta (aparece) em vez de desaparecer.
                if ($mae === 0) {
                    $visiveis[$qId] = true;
                    $mudou = true;
                    continue;
                }

                if (isset($visiveis[$mae]) && $this->respostaContemOpcao($respostas[$mae] ?? '', $dep)) {
                    $visiveis[$qId] = true;
                    $mudou = true;
                }
            }
        } while ($mudou);

        return $visiveis;
    }

    // A resposta guardada é o id da opção; múltipla escolha guarda um JSON de ids.
    private function respostaContemOpcao(?string $resposta, int $optionId): bool
    {
        $resposta = trim((string)$resposta);
        if ($resposta === '') return false;
        if ($resposta === (string)$optionId) return true;

        $decodificada = json_decode($resposta, true);
        if (is_array($decodificada)) {
            foreach ($decodificada as $valor) {
                if ((int)$valor === $optionId) return true;
            }
        }

        return false;
    }

    /**
     * Confere se a resposta combina com o tipo da pergunta. Antes qualquer texto
     * era aceito em qualquer pergunta — dava para gravar "abc" num campo de número
     * ou o id de uma opção de outra pergunta numa escolha única.
     *
     * @return string|null Mensagem de erro, ou null se estiver tudo certo.
     */
    private function validarResposta(object $q, string $valor): ?string
    {
        $idsValidos = [];
        foreach ($this->opcoesDaPergunta($q) as $opt) {
            $idsValidos[(int)$opt->id] = true;
        }

        switch ((string)$q->type) {
            case 'numero':
                if (!is_numeric(str_replace(',', '.', $valor))) {
                    return "A pergunta \"{$q->text}\" espera um número.";
                }
                break;

            case 'data':
                if (!$this->dataValida($valor)) {
                    return "A pergunta \"{$q->text}\" espera uma data válida.";
                }
                break;

            case 'arquivo':
                // Conferido em gravarRespostas: o arquivo precisa ser desta inscrição e desta pergunta.
                break;

            case 'texto':
                if (mb_strlen($valor) > 2000) {
                    return "A resposta da pergunta \"{$q->text}\" passou de 2000 caracteres.";
                }
                break;

            case 'sim_nao':
            case 'unica_escolha':
            case 'lista_suspensa':
                if (!isset($idsValidos[(int)$valor])) {
                    return "Escolha uma das opções da pergunta \"{$q->text}\".";
                }
                break;

            case 'multipla_escolha':
                $ids = json_decode($valor, true);
                if (!is_array($ids) || empty($ids)) {
                    return "Marque ao menos uma opção da pergunta \"{$q->text}\".";
                }
                foreach ($ids as $id) {
                    if (!isset($idsValidos[(int)$id])) {
                        return "Uma das opções marcadas em \"{$q->text}\" não existe mais. Recarregue a página e tente de novo.";
                    }
                }
                break;
        }

        return null;
    }

    private function dataValida(string $valor): bool
    {
        foreach (['Y-m-d', 'd/m/Y'] as $formato) {
            $data = \DateTimeImmutable::createFromFormat($formato, $valor);
            if ($data !== false && $data->format($formato) === $valor) {
                return true;
            }
        }

        return false;
    }

    // Options vem como array (pergunta sem opção) ou coleção, dependendo do contain.
    private function opcoesDaPergunta(object $q): array
    {
        $opcoes = $q->options ?? [];

        return is_array($opcoes) ? $opcoes : $opcoes->toArray();
    }

    // Acampamento (campings) da inscrição — é lá que ficam as datas de sorteio e
    // os prazos de formulário.
    private function campingDaInscricao(object $preReg): ?object
    {
        $campingId = $preReg->activity->camping_id ?? null;

        if ($campingId === null) {
            $activity = $this->Activities->find()
                ->select(['camping_id'])
                ->where(['id' => $preReg->activity_id])
                ->first();
            $campingId = $activity->camping_id ?? null;
        }

        if ($campingId === null) return null;

        if (!array_key_exists((int)$campingId, $this->campingsCache)) {
            $this->campingsCache[(int)$campingId] = $this->Campings->find()
                ->where(['id' => $campingId])
                ->first();
        }

        return $this->campingsCache[(int)$campingId];
    }

    /**
     * Existe pergunta cadastrada para o formulário desta inscrição (categoria da
     * atividade + tipo de inscrição)? O resultado é guardado por chave para a
     * listagem não repetir a mesma contagem em cada inscrição.
     */
    private function temFormularioMontado(object $preReg): bool
    {
        $formulario = $this->formularioDaInscricao($preReg);
        if ($formulario === null) return false;

        $chave = implode('|', array_map(fn($v) => (string)$v, $formulario));
        if (!array_key_exists($chave, $this->formulariosCache)) {
            $this->formulariosCache[$chave] = $this->Questions->find()
                ->where(FormulariosService::condicoes($formulario) + ['deleted IS' => null])
                ->count() > 0;
        }

        return $this->formulariosCache[$chave];
    }

    /**
     * Qual formulário a inscrição responde: acampamento = categoria + tipo
     * (Campista/Servo); evento = o formulário escolhido para ele (null se não tem).
     */
    private function formularioDaInscricao(object $preReg): ?array
    {
        $activity = $preReg->activity ?? null;
        if (!$activity) return null;
        if ($activity->camping_id === null) {
            return $activity->event_form_id ? FormulariosService::deEvento((int)$activity->event_form_id) : null;
        }
        $categoryId = $activity->category_id ?? ($activity->category->id ?? null);

        return $categoryId === null
            ? null
            : ['category_id' => (int)$categoryId, 'subscription_type' => (string)$preReg->subscription_type, 'event_form_id' => null];
    }

    private function formatarDataHora(mixed $valor): ?string
    {
        if ($valor === null) return null;
        if (is_object($valor) && method_exists($valor, 'format')) {
            return $valor->format('Y-m-d\TH:i');
        }

        return (string)$valor;
    }

    // ─── Helpers ───────────────────────────────────────────────────────────

    /**
     * Acampamento: a inscrição só vale dentro do período do tipo — campista
     * pelas datas de inscrição da atividade, servo pelas de inscrição de servos.
     * Sem data de fim, as inscrições ainda não foram abertas (a página faz igual).
     * Null = dentro do período; senão, a mensagem de erro.
     */
    private function foraDoPeriodoDeInscricao(object $activity, string $tipo): ?string
    {
        if ($tipo === 'Servo') {
            $camping = $this->Campings->find()->where(['id' => $activity->camping_id])->first();
            [$de, $ate, $quem] = [$camping?->raffle_servant_subscription_start_date, $camping?->raffle_servant_subscription_end_date, 'servos'];
        } else {
            [$de, $ate, $quem] = [$activity->participant_registration_start_date, $activity->participant_registration_end_date, 'campistas'];
        }

        if ($ate === null) {
            return "As inscrições de {$quem} ainda não foram abertas.";
        }
        if ($de !== null && $de->getTimestamp() > time()) {
            return "As inscrições de {$quem} abrem em " . $this->dataDoDia($de) . '.';
        }
        if ($ate->getTimestamp() < time()) {
            return "As inscrições de {$quem} terminaram em " . $this->dataDoDia($ate) . '.';
        }

        return null;
    }

    /** As datas das inscrições não têm hora (abrem às 00h00, fecham às 23h59): só o dia. */
    private function dataDoDia(\DateTimeInterface $data): string
    {
        return $data->format('d/m/Y');
    }

    /**
     * Regras de elegibilidade de Acampamento. As regras de cada categoria vêm das
     * colunas dela (tela Gestão › Categorias, CategoriasService), nunca do nome:
     * campista uma vez só por categoria; idade do campista; quem não aceita
     * casados; categoria só de casais; "precisa ter sido campista em…". Para
     * servir, precisa ter sido campista nela ou, na escada por idade, numa que
     * vem depois dela.
     *
     * Pode se inscrever como campista/servo neste acampamento? Null = pode;
     * senão, um código (a página da atividade escolhe o texto por ele) e a
     * mensagem que a inscrição devolve.
     *
     * @return array{codigo: string, mensagem: string}|null
     */
    private function checkAcampamentoEligibility(object $identity, object $activity, string $tipo): ?array
    {
        $nao = fn(string $codigo, string $mensagem) => ['codigo' => $codigo, 'mensagem' => $mensagem];
        $categoria = $activity->category ?? null;
        if ($categoria === null) {
            return null;
        }
        $categoryName = $categoria->name;
        $categorias = new CategoriasService();

        // Só acampamento concluído (titular até o início, formulário e pagamento)
        // ou participação anterior cadastrada pelo CPF — ver ParticipacoesService.
        $participacoes = new ParticipacoesService();
        $foiCampistaEm = $participacoes->categoriasEmQueFoiCampista($identity);

        if ($tipo === 'Servo') {
            if (!in_array((int)$categoria->id, $categorias->liberadasParaServir($foiCampistaEm), true)) {
                return empty($foiCampistaEm)
                    ? $nao('nunca_campista', 'Você ainda não pode se inscrever como servo(a): é preciso ter participado como campista em ao menos uma categoria de acampamento antes.')
                    : $nao('nao_pode_servir', "Você ainda não pode servir em {$categoryName}. Só é possível servir nas categorias em que você já foi campista ou nas categorias abaixo delas na hierarquia.");
            }
            return null;
        }

        // tipo === 'Campista'
        if (in_array((int)$categoria->id, $foiCampistaEm, true)) {
            return $nao('ja_campista', "Você já participou como campista em {$categoryName} anteriormente. Não é possível se inscrever novamente como campista nessa categoria.");
        }

        $outro = $participacoes->concorrendoEmOutro((int)$identity->id, (int)$categoria->id, (int)$activity->id);
        if ($outro !== null) {
            return $nao('inscrito_em_outro', "Você já está inscrito(a) como campista no {$outro->name}, da mesma categoria. Só é possível concorrer em um acampamento {$categoryName} por vez.");
        }

        $min = $categoria->min_age;
        $max = $categoria->max_age;
        // Idade no primeiro dia do acampamento (não no dia da inscrição).
        $age = CategoriasService::idadeNoAcampamento($identity->birthday, $activity->start_date ?? null);
        if ($age !== null && (($min !== null && $age < $min) || ($max !== null && $age > $max))) {
            $faixa = match (true) {
                $min !== null && $max !== null => "de {$min} a {$max} anos",
                $min !== null                  => "a partir de {$min} anos",
                default                        => "de até {$max} anos",
            };
            return $nao('idade', "A categoria {$categoryName} é para campistas {$faixa}, e no primeiro dia do acampamento você terá {$age} anos.");
        }

        $casado = null;
        $ehCasado = function () use ($identity, &$casado): bool {
            if ($casado === null) {
                $titulo = $this->fetchTable('MaritalStatuses')->find()
                    ->where(['id' => $identity->marital_status_id])
                    ->first()?->title;
                $casado = in_array($titulo, ['Casado', 'União estável'], true);
            }
            return $casado;
        };

        if (!$categoria->couples_only && !$categoria->accepts_married && $ehCasado()) {
            $proxima = $categorias->proximaQueAceitaCasados($categoria);
            return $nao('nao_aceita_casados', $proxima
                ? "Campistas casados(as) ou em união estável devem se inscrever na categoria {$proxima->name}, não no {$categoryName}."
                : "A categoria {$categoryName} não aceita campistas casados(as) ou em união estável.");
        }

        // Categoria só de casais (o casal é sorteado junto): quem não é casado(a)
        // nem vive em união estável nunca seria sorteado.
        if ($categoria->couples_only && !$ehCasado()) {
            return $nao('so_casados', "O acampamento {$categoryName} é só para pessoas casadas ou em união estável. Se o seu estado civil mudou, atualize em Meu cadastro.");
        }

        if ($categoria->required_category_id !== null && !in_array((int)$categoria->required_category_id, $foiCampistaEm, true)) {
            $requerida = $this->fetchTable('Categories')->find()
                ->where(['id' => $categoria->required_category_id, 'deleted IS' => null])
                ->first();
            if ($requerida !== null) {
                return $nao('pre_requisito', "Para se inscrever no {$categoryName} é necessário ter participado de um acampamento {$requerida->name} antes.");
            }
        }

        return null;
    }

    /**
     * Acampamento de Casais: o cônjuge informado pode entrar junto? O estado
     * civil dele não conta aqui — ele corrige ao confirmar (CasalService).
     * Devolve a mensagem para quem está inscrevendo, ou null.
     */
    private function conjugeNaoPodeEntrar(object $identity, ?object $conjuge, object $activity): ?string
    {
        if ($conjuge === null) return null;
        if ((int)$conjuge->id === (int)$identity->id) {
            return 'Informe o CPF do(a) seu cônjuge, não o seu.';
        }
        $nome = $conjuge->name;
        $jaInscrito = $this->PreRegistrations->find()
            ->where(['user_id' => $conjuge->id, 'activity_id' => $activity->id, 'deleted IS' => null])
            ->count();
        if ($jaInscrito > 0) {
            return "{$nome} já está inscrito(a) neste acampamento.";
        }

        $erro = $this->checkAcampamentoEligibility($conjuge, $activity, 'Campista');
        if ($erro === null || $erro['codigo'] === 'so_casados') return null;

        $categoria = $activity->category->name ?? '';

        return 'Não foi possível inscrever o casal: ' . match ($erro['codigo']) {
            'ja_campista'       => "{$nome} já participou como campista em {$categoria}.",
            'inscrito_em_outro' => "{$nome} já está inscrito(a) como campista em outro acampamento {$categoria}.",
            'idade'             => "{$nome} não está na faixa de idade da categoria {$categoria}.",
            'pre_requisito'     => "{$nome} ainda não cumpre o pré-requisito da categoria {$categoria}.",
            default             => "{$nome} não pode se inscrever neste acampamento.",
        };
    }

    /**
     * GET /me/casal — para a janela que aparece em qualquer tela: inscrições do
     * casal que esperam a confirmação desta pessoa, e avisos de que o cônjuge
     * recusou uma inscrição feita por ela.
     */
    public function casal(): Response
    {
        $this->request->allowMethod(['get']);
        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        $casal = new CasalService();
        $users = $this->fetchTable('Users');
        $eu = $users->get($identity->id);
        $temEndereco = $this->Addresses->find()->where(['user_id' => $identity->id, 'deleted IS' => null])->count() > 0;

        $pendentes = [];
        foreach ($casal->pendentesDe((int)$identity->id) as $p) {
            $outra = $casal->outraDoCasal($p);
            if ($outra === null) continue;
            $quem = $users->get($outra->user_id);
            $estadoNovo = null;
            if (!$casal->ehCasado($eu->marital_status_id)) {
                $estadoNovo = $casal->ehCasado($quem->marital_status_id) ? $casal->tituloDoEstadoCivil($quem->marital_status_id) : 'Casado';
            }
            $a = $p->activity;
            $pendentes[] = [
                'id'          => $p->id,
                'conjuge'     => $quem->name,
                'atividade'   => [
                    'id'     => $a->id,
                    'nome'   => $a->name,
                    'inicio' => $a->start_date?->format('Y-m-d'),
                    'fim'    => $a->start_date?->modify('+' . max(0, (int)$a->duration_days - 1) . ' days')->format('Y-m-d'),
                ],
                // Ao confirmar, o estado civil passa a ser este (null = não muda).
                'estadoCivil' => $estadoNovo === null ? null : [
                    'atual' => $casal->tituloDoEstadoCivil($eu->marital_status_id),
                    'novo'  => $estadoNovo,
                ],
                // Sem cidade e CEP no cadastro: a janela pede (o sorteio precisa da cidade).
                'precisaEndereco' => !$temEndereco,
            ];
        }

        $recusas = [];
        foreach ($casal->recusasNaoVistasDe((int)$identity->id) as $r) {
            $recusas[] = [
                'id'        => $r->id,
                'conjuge'   => $r->spouse_id ? $users->find()->where(['id' => $r->spouse_id])->first()?->name : null,
                'atividade' => ['id' => $r->activity->id, 'nome' => $r->activity->name],
            ];
        }

        return $this->apiResponse(['data' => ['pendentes' => $pendentes, 'recusas' => $recusas]]);
    }

    /**
     * POST /inscricoes/{id}/casal — o cônjuge responde: `resposta` = "confirmar"
     * (com `city` e `cep` se ainda não tem endereço) ou "recusar".
     */
    public function responderCasal(int $id): Response
    {
        $this->request->allowMethod(['post']);
        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        $p = $this->PreRegistrations->find()
            ->contain(['Activities' => ['Categories']])
            ->where([
                'PreRegistrations.id'              => $id,
                'PreRegistrations.user_id'         => $identity->id,
                'PreRegistrations.deleted IS'      => null,
                'PreRegistrations.awaiting_spouse' => true,
                'PreRegistrations.added_by_spouse' => true,
            ])
            ->first();
        if (!$p) return $this->apiError('Inscrição não encontrada', 404);

        $casal = new CasalService();
        if ($casal->sorteioFeito((int)$p->activity_id)) {
            return $this->apiError('O sorteio deste acampamento já foi feito: não é mais possível responder.', 422);
        }
        $outra = $casal->outraDoCasal($p);
        $atividade = $p->activity->name;

        $resposta = (string)$this->request->getData('resposta');
        if ($resposta === 'recusar') {
            $casal->recusar($p, $outra, $atividade);

            return $this->apiResponse(['data' => ['resposta' => 'recusada']]);
        }
        if ($resposta !== 'confirmar') return $this->apiError('Resposta inválida.', 422);
        if ($outra === null) return $this->apiError('A inscrição do seu cônjuge não existe mais.', 422);

        // Sem endereço: a cidade decide o sorteio, então pede aqui.
        $temEndereco = $this->Addresses->find()->where(['user_id' => $identity->id, 'deleted IS' => null])->count() > 0;
        if (!$temEndereco) {
            $endereco = [
                'city' => trim((string)$this->request->getData('city')),
                'cep'  => preg_replace('/\D/', '', (string)$this->request->getData('cep')),
            ];
            $erros = [];
            if ($endereco['city'] === '') $erros['city'] = 'Informe a cidade.';
            if (strlen($endereco['cep']) !== 8) $erros['cep'] = $endereco['cep'] === '' ? 'Informe o CEP.' : 'O CEP tem 8 números.';
            if ($erros) return $this->apiResponse(['error' => 'Confira os campos marcados.', 'errors' => $erros], 422);
        }

        // As regras do acampamento continuam valendo para quem confirma (o estado
        // civil é corrigido na confirmação).
        $eu = $this->fetchTable('Users')->get($identity->id);
        $erro = $this->checkAcampamentoEligibility($eu, $p->activity, 'Campista');
        if ($erro !== null && $erro['codigo'] !== 'so_casados') {
            return $this->apiError($erro['mensagem'], 422);
        }

        if (!$temEndereco) {
            $this->Addresses->saveOrFail($this->Addresses->newEntity($endereco + ['user_id' => $identity->id]));
        }
        $novoEstado = $casal->confirmar($p, $outra, $atividade);

        return $this->apiResponse(['data' => ['resposta' => 'confirmada', 'estadoCivil' => $novoEstado]]);
    }

    /** POST /inscricoes/{id}/casal/visto — quem inscreveu viu que o cônjuge recusou. */
    public function recusaVista(int $id): Response
    {
        $this->request->allowMethod(['post']);
        $identity = $this->requireIdentity();
        if ($identity instanceof Response) return $identity;

        if (!(new CasalService())->marcarRecusaVista($id, (int)$identity->id)) {
            return $this->apiError('Aviso não encontrado', 404);
        }

        return $this->apiResponse(['ok' => true]);
    }

    /** Inscrição em evento (atividade sem acampamento). */
    private function ehEvento(object $preReg): bool
    {
        return isset($preReg->activity) && $preReg->activity->camping_id === null;
    }

    /**
     * Até quando dá para responder: no acampamento, o prazo do formulário; no
     * evento, o fim das inscrições (sem ele, o início do evento).
     */
    private function prazoDoFormulario(object $preReg): mixed
    {
        if ($this->ehEvento($preReg)) {
            return $preReg->activity->participant_registration_end_date ?? $preReg->activity->start_date;
        }

        return $this->prazoFormularioService->prazoDaInscricao($preReg, $this->campingDaInscricao($preReg));
    }

    /** O formulário vale para a situação desta inscrição? */
    private function statusPermiteFormulario(object $preReg, string $status): bool
    {
        return $this->ehEvento($preReg)
            ? in_array($status, ['Inscrição em andamento', 'Inscrito', ...self::STATUS_CORRECAO], true)
            : in_array($status, self::STATUS_COM_FORMULARIO, true);
    }

    /** O pedido de correção aberto da inscrição (do cache das listas, ou consultado). */
    private function correcaoDa(object $preReg): ?EntityInterface
    {
        $id = (int)$preReg->id;
        if (!array_key_exists($id, $this->correcoesCache)) {
            $this->correcoesCache[$id] = $this->fetchTable('FormCorrections')->aberta($id);
        }

        return $this->correcoesCache[$id];
    }

    /** Carrega de uma vez os pedidos de correção abertos de uma lista de inscrições. */
    private function carregarCorrecoes(array $preRegs): void
    {
        $ids = array_map(fn($p) => (int)$p->id, $preRegs);
        $abertas = $this->fetchTable('FormCorrections')->abertas($ids);
        foreach ($ids as $id) {
            $this->correcoesCache[$id] = $abertas[$id] ?? null;
        }
    }

    /** Quando a situação começou: pedido da correção, cancelamento ou recusa. */
    private function dataDaSituacao(object $preReg, string $status): ?string
    {
        if (in_array($status, self::STATUS_CORRECAO, true)) {
            return $this->correcaoDa($preReg)?->created?->format('Y-m-d\TH:i');
        }
        if (in_array($status, ['Cancelada pela organização', 'Recusada'], true)) {
            return $preReg->disqualified_at?->format('Y-m-d\TH:i');
        }

        return null;
    }

    /**
     * Acampamento: a organização já fez o sorteio do tipo da inscrição? Quem
     * continua só "Inscrito" depois dele não foi sorteado nem ficou de suplente.
     * O sorteio é só manual: a data cadastrada é a prevista e não conta.
     */
    private function sorteioJaPassou(object $preReg): bool
    {
        $activity = $preReg->activity ?? null;
        if (!$activity || $activity->camping_id === null) return false;

        return (new SorteioService())->sorteioFeitoEm((int)$activity->id, (string)$preReg->subscription_type) !== null;
    }

    /**
     * Nomes de quem registrou os pagamentos destas inscrições, por id.
     *
     * @return array<int, string>
     */
    private function nomesDeQuemRegistrou(array $preRegs): array
    {
        $ids = array_values(array_unique(array_filter(array_column($preRegs, 'fee_registered_by'))));
        if (!$ids) return [];

        return $this->fetchTable('Users')->find('list', valueField: 'name')->where(['id IN' => $ids])->toArray();
    }

    /** "de 18 a 35 anos", "a partir de 15 anos", "até 12 anos"; null sem faixa. */
    private function textoDaFaixa(object $activity): ?string
    {
        $min = $activity->min_age;
        $max = $activity->max_age;
        if ($min !== null && $max !== null) return "de {$min} a {$max} anos";
        if ($min !== null) return "a partir de {$min} anos";
        if ($max !== null) return "até {$max} anos";

        return null;
    }

    /**
     * Evento com faixa etária: a pessoa está fora dela? A idade é a do primeiro
     * dia do evento, pela data de nascimento do cadastro.
     *
     * @return array{codigo: string, mensagem: string}|null
     */
    private function foraDaFaixaEtaria(object $identity, object $activity): ?array
    {
        $faixa = $this->textoDaFaixa($activity);
        if ($faixa === null) return null;

        $nascimento = $this->fetchTable('Users')->find()->select(['birthday'])->where(['id' => $identity->id])->first()?->birthday;
        if ($nascimento === null) {
            return ['codigo' => 'sem_nascimento', 'mensagem' => 'Para se inscrever neste evento, complete a data de nascimento em Meu cadastro.'];
        }
        $dia = new \DateTimeImmutable(($activity->start_date ?? new \DateTimeImmutable('today'))->format('Y-m-d'));
        $idade = (new \DateTimeImmutable($nascimento->format('Y-m-d')))->diff($dia)->y;
        $foraMin = $activity->min_age !== null && $idade < $activity->min_age;
        $foraMax = $activity->max_age !== null && $idade > $activity->max_age;
        if (!$foraMin && !$foraMax) return null;

        return [
            'codigo'   => 'fora_faixa_etaria',
            'mensagem' => "Não foi possível fazer a inscrição: este evento é para pessoas {$faixa}, e no dia do evento você terá {$idade} anos.",
        ];
    }

    /** O texto que explica a situação: motivo da correção, do cancelamento ou da recusa. */
    private function motivoDaSituacao(object $preReg, string $status): ?string
    {
        if (in_array($status, self::STATUS_CORRECAO, true)) {
            return (string)$this->correcaoDa($preReg)?->reason;
        }
        if (in_array($status, ['Cancelada pela organização', 'Recusada'], true)) {
            return $preReg->disqualification_note;
        }

        return null;
    }

    /**
     * Ainda há vaga no evento? Por ordem de chegada, contando quem já concluiu
     * a inscrição: com formulário, quem enviou (a vaga só é garantida no envio);
     * sem formulário, todos os inscritos. No envio, chamar dentro da transação
     * com a linha do evento travada, para duas pessoas não levarem a mesma vaga.
     */
    private function eventoTemVaga(object $activity): bool
    {
        if ((int)$activity->total_vacancies <= 0) return true;

        $concluidas = ['activity_id' => $activity->id, 'deleted IS' => null, 'is_quitter' => false, 'disqualified_at IS' => null];
        // Com formulário, só conta quem enviou; sem formulário, toda inscrição já é concluída.
        if ($activity->event_form_id) $concluidas['form_submitted'] = true;

        return $this->PreRegistrations->find()->where($concluidas)->count() < (int)$activity->total_vacancies;
    }

    private function calcularStatus(object $preReg): string
    {
        if ($preReg->is_quitter) return 'Desistência';
        // Decisões da organização (aba Respostas) valem para acampamento e evento.
        if ($preReg->disqualified_at !== null) {
            if ($preReg->disqualification_reason === PrazoFormularioService::MOTIVO_CANCELADA) return 'Cancelada pela organização';
            if ($preReg->disqualification_reason === PrazoFormularioService::MOTIVO_CORRECAO) return 'Recusada';
        }
        // Casal do acampamento de Casais esperando o cônjuge confirmar: não
        // concorre. Com o sorteio feito, ficou de fora.
        if ($preReg->awaiting_spouse) {
            return $this->sorteioJaPassou($preReg) ? 'Casal não confirmado' : 'Aguardando cônjuge';
        }
        // A organização pediu correção do formulário enviado: a vaga continua
        // até o prazo da correção (depois dele, a varredura recusa a inscrição).
        $correcao = $preReg->form_submitted && $preReg->disqualified_at === null ? $this->correcaoDa($preReg) : null;
        if ($correcao) return 'Correção pedida';
        // Evento que perdeu a vaga por não pagar (PagamentoService).
        if ($this->ehEvento($preReg) && $preReg->disqualified_at !== null) return 'Prazo Perdido';
        // Evento não tem sorteio. Com formulário (que tenha perguntas), a
        // inscrição só conclui quando a pessoa envia.
        if ($this->ehEvento($preReg)) {
            $pendente = $preReg->activity->event_form_id !== null
                && !$preReg->form_submitted
                && $this->temFormularioMontado($preReg);

            return $pendente ? 'Inscrição em andamento' : 'Inscrito';
        }
        // Perdeu o prazo do formulário: a vaga já foi repassada a um suplente.
        // Vem antes do sorteio/indicação de propósito — o selection_method_id
        // continua gravado (registra como a pessoa tinha sido escolhida), então
        // sem essa checagem ela continuaria aparecendo como "Sorteado".
        if ($preReg->disqualified_at !== null) return 'Prazo Perdido';
        if ($preReg->substitute_position !== null) return 'Suplente';
        if ($preReg->selection_method_id !== null) {
            if ($preReg->form_submitted) return 'Formulário Enviado';
            $metodo = $preReg->selection_method?->method ?? '';
            return $metodo === 'Sorteio' ? 'Sorteado' : 'Indicado';
        }
        // A organização corrigiu nascimento, sexo ou cidade e a pessoa deixou de
        // poder concorrer (RetiradaDoSorteioService). Uma indicação depois disso vale.
        if ($preReg->removed_from_raffle_at !== null) return 'Retirado do sorteio';
        return 'Inscrito';
    }

    private function serializeInscricao(object $preReg): array
    {
        $activity = $preReg->activity ?? null;

        $status = $this->calcularStatus($preReg);
        $prazoFormulario = $this->prazoDoFormulario($preReg);
        $correcao = $status === 'Correção pedida' ? $this->correcaoDa($preReg) : null;

        return [
            'id'           => $preReg->id,
            'tipo'         => $preReg->subscription_type,
            'status'       => $status,
            'dataInscricao' => $preReg->created?->format('Y-m-d'),
            'isPago'       => $preReg->is_fee_paid,
            // Prazo e pendências do formulário, para o painel avisar antes de vencer.
            'prazoFormulario'    => $prazoFormulario?->format('Y-m-d\TH:i'),
            'formularioEnviado'  => (bool)$preReg->form_submitted,
            'formularioPendente' => (in_array($status, ['Sorteado', 'Indicado', 'Inscrição em andamento'], true)
                && !$preReg->form_submitted) || in_array($status, self::STATUS_CORRECAO, true),
            // Correção pedida, cancelada ou recusada pela organização: o motivo que a pessoa lê.
            'motivoOrganizacao'  => $this->motivoDaSituacao($preReg, $status),
            // Quando a organização pediu a correção / cancelou / recusou.
            'motivoEm'           => $this->dataDaSituacao($preReg, $status),
            'prazoCorrecao'      => $correcao?->deadline?->format('Y-m-d\TH:i'),
            // Prazo perdido: por não enviar o formulário ou por não pagar.
            'perdeuPor'          => $status === 'Prazo Perdido'
                ? ($preReg->disqualification_reason === PrazoFormularioService::MOTIVO_PRAZO_PAGAMENTO ? 'pagamento' : 'formulario')
                : null,
            'pagoEm'             => $this->pagamentoService->pagoEm($preReg),
            // Pagamento direto com a organização: valor, prazo e se já precisa pagar.
            'pagamento'          => $activity ? $this->resumoParaAPessoa($preReg, $activity) : null,
            'naoSorteado'        => $status === 'Inscrito' && $this->sorteioJaPassou($preReg),
            // Existe formulário montado para a categoria/tipo desta inscrição? Sem
            // isso a tela "Meus Formulários" listaria inscrição que não tem o que responder.
            'temFormulario'      => $this->temFormularioMontado($preReg),
            'perdeuPrazo'        => $preReg->disqualified_at !== null,
            // Acampamento de Casais esperando a confirmação do cônjuge: quem é o
            // cônjuge e se é esta pessoa quem precisa confirmar.
            'casal'              => $preReg->awaiting_spouse ? [
                'conjuge'      => $preReg->spouse_id
                    ? $this->fetchTable('Users')->find()->select(['name'])->where(['id' => $preReg->spouse_id])->first()?->name
                    : null,
                'euConfirmo'   => (bool)$preReg->added_by_spouse,
            ] : null,
            'activity'     => $activity ? [
                'id'           => $activity->id,
                'nome'         => $activity->name,
                'tipo'         => $activity->camping_id ? 'Acampamento' : 'Evento',
                'imagem'       => $activity->image ? '/' . $activity->image : null,
                'categoria'    => $activity->category?->name ?? '',
                'inicioEvento' => $activity->start_date?->format('Y-m-d\TH:i'),
                'fimEvento'    => $activity->start_date
                    ? $activity->start_date->modify('+' . max(0, $activity->duration_days - 1) . ' days')->format('Y-m-d\TH:i')
                    : null,
            ] : null,
        ];
    }
}
