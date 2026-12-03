<?php
declare(strict_types=1);

namespace App\Test\TestCase\Regras;

use Cake\Datasource\EntityInterface;

/**
 * LGPD (2026-12-02):
 * - a conta só é criada com o Aviso de Privacidade aceito (arts. 8º e 9º);
 * - resposta a pergunta marcada como dado sensível (saúde, religião) só é
 *   guardada com a autorização dada no envio do formulário (art. 11).
 */
class LgpdTest extends RegrasTestCase
{
    private EntityInterface $campista;

    private EntityInterface $inscricao;

    private int $remedio;

    private int $sim;

    private int $nao;

    private int $qualRemedio;

    private int $camiseta;

    protected function setUp(): void
    {
        parent::setUp();

        $secao = (int)$this->salvar('Sections', ['title' => 'Saúde', 'order' => 1])->id;
        $pergunta = fn(string $texto, string $tipo, bool $sensivel, ?int $dependeDe = null, int $ordem = 1) => (int)$this->salvar('Questions', [
            'category_id' => $this->categorias['FAC'], 'subscription_type' => 'Campista', 'section_id' => $secao,
            'text' => $texto, 'type' => $tipo, 'is_required' => $dependeDe === null, 'is_sensitive' => $sensivel,
            'order' => $ordem, 'accept_generic_answer' => false, 'depends_on_option_id' => $dependeDe,
        ])->id;
        $this->camiseta = $pergunta('Tamanho da camiseta', 'texto', false);
        $this->remedio = $pergunta('Toma remédio?', 'sim_nao', true, null, 2);
        $this->sim = (int)$this->salvar('Options', ['question_id' => $this->remedio, 'text' => 'Sim', 'order' => 1])->id;
        $this->nao = (int)$this->salvar('Options', ['question_id' => $this->remedio, 'text' => 'Não', 'order' => 2])->id;
        $this->qualRemedio = $pergunta('Qual remédio?', 'texto', true, $this->sim, 3);

        $acampamento = $this->criarAcampamento('FAC', ['camper_form_deadline' => $this->amanha()]);
        $this->campista = $this->criarUsuario('Ana');
        $this->inscricao = $this->inscrever($this->campista, $acampamento, 'Campista', ['selection_method_id' => $this->metodos['Sorteio']]);
    }

    private function cadastrar(array $extra = []): void
    {
        $this->post('/api/v1/users', $extra + [
            'name' => 'João Pedro',
            'cpf' => '52998224725',
            'birthday' => '2000-01-01',
            'sex' => 'M',
            'marital_status_id' => $this->estadosCivis['Solteiro'],
            'email' => 'joao.novo@exemplo.com',
            'phone' => '66999998888',
            'password' => 'senha123',
            'password_confirmation' => 'senha123',
        ]);
    }

    private function enviar(array $respostas, ?bool $autorizou = null): void
    {
        $answers = [];
        foreach ($respostas as $questionId => $answer) {
            $answers[] = ['question_id' => $questionId, 'answer' => $answer];
        }
        $corpo = ['answers' => $answers];
        if ($autorizou !== null) $corpo['consentimento_dados_sensiveis'] = $autorizou;
        $this->autenticarComo($this->campista);
        $this->post("/api/v1/inscricoes/{$this->inscricao->id}/formulario", $corpo);
    }

    public function testContaSemAceiteDoAvisoNaoECriada(): void
    {
        $this->cadastrar();
        $this->assertResponseCode(422);
        $this->assertArrayHasKey('aceite_privacidade', $this->respostaJson()['errors']);

        $this->cadastrar(['aceite_privacidade' => false]);
        $this->assertResponseCode(422);
        $this->assertSame(0, $this->fetchTable('Users')->find()->where(['cpf' => '52998224725'])->count());
    }

    public function testContaComAceiteGuardaQuandoAceitou(): void
    {
        $this->cadastrar(['aceite_privacidade' => true]);
        $this->assertResponseCode(201);
        $usuario = $this->fetchTable('Users')->find()->where(['cpf' => '52998224725'])->firstOrFail();
        $this->assertNotNull($usuario->privacy_accepted_at);
    }

    public function testErroDeCampoVemJuntoComOAceite(): void
    {
        $this->cadastrar(['name' => 'J0ão']);
        $this->assertResponseCode(422);
        $erros = $this->respostaJson()['errors'];
        $this->assertArrayHasKey('name', $erros);
        $this->assertArrayHasKey('aceite_privacidade', $erros);
    }

    public function testAvisoDePrivacidadeEPublico(): void
    {
        $this->get('/api/v1/privacidade');
        $this->assertResponseOk();
        $dados = $this->respostaJson()['data'];
        $this->assertNotEmpty($dados['secoes']);
        $this->assertNotEmpty($dados['atualizado_em']);
    }

    public function testRespostaSensivelSemAutorizacaoERecusada(): void
    {
        $this->enviar([$this->camiseta => 'M', $this->remedio => (string)$this->nao]);
        $this->assertResponseCode(422);
        $this->assertSame('consentimento_dados_sensiveis', $this->respostaJson()['codigo']);
        $this->assertFalse((bool)$this->recarregar($this->inscricao)->form_submitted);
        $this->assertSame(0, $this->fetchTable('Answers')->find()->where(['pre_registration_id' => $this->inscricao->id])->count());

        $this->enviar([$this->camiseta => 'M', $this->remedio => (string)$this->nao], false);
        $this->assertResponseCode(422);
    }

    public function testComAutorizacaoGuardaQuandoAutorizou(): void
    {
        $this->enviar([$this->camiseta => 'M', $this->remedio => (string)$this->sim, $this->qualRemedio => 'Ritalina'], true);
        $this->assertResponseOk();
        $inscricao = $this->recarregar($this->inscricao);
        $this->assertTrue((bool)$inscricao->form_submitted);
        $this->assertNotNull($inscricao->sensitive_consent_at);

        // A data aparece para a pessoa e na aba Respostas.
        $this->autenticarComo($this->campista);
        $this->get("/api/v1/inscricoes/{$this->inscricao->id}/formulario");
        $dados = $this->respostaJson()['data'];
        $this->assertNotNull($dados['consentimento_em']);
        $perguntas = array_column($dados['sections'][0]['questions'], 'isSensitive', 'id');
        $this->assertTrue($perguntas[$this->remedio]);
        $this->assertFalse($perguntas[$this->camiseta]);
    }

    public function testFormularioSemRespostaSensivelNaoPedeAutorizacao(): void
    {
        // Só a condicional "Qual remédio?" fica sensível, e ela não aparece para quem respondeu Não.
        $this->fetchTable('Questions')->updateAll(['is_sensitive' => false], ['id' => $this->remedio]);
        $this->enviar([$this->camiseta => 'M', $this->remedio => (string)$this->nao]);
        $this->assertResponseOk();
        $this->assertNull($this->recarregar($this->inscricao)->sensitive_consent_at);
    }

    public function testEditorMarcaDadoSensivel(): void
    {
        $admin = $this->criarUsuario('Organizadora', admin: true);
        $this->autenticarComo($admin);
        $this->patch("/api/v1/admin/perguntas/{$this->camiseta}", ['is_sensitive' => true]);
        $this->assertResponseOk();
        $this->assertTrue($this->respostaJson()['data']['is_sensitive']);
        $this->assertTrue((bool)$this->fetchTable('Questions')->get($this->camiseta)->is_sensitive);
    }
}
