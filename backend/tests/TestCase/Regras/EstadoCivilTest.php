<?php
declare(strict_types=1);

namespace App\Test\TestCase\Regras;

use Cake\I18n\DateTime;

/**
 * "Namorando" e "Separado" saíram da lista de estados civis (2026-12-03):
 * ficam apagados na tabela e nenhuma tela aceita mais um estado apagado.
 */
class EstadoCivilTest extends RegrasTestCase
{
    private int $apagado;

    protected function setUp(): void
    {
        parent::setUp();
        $this->apagado = (int)$this->salvar('MaritalStatuses', [
            'title' => 'Namorando',
            'deleted' => DateTime::now(),
        ])->id;
    }

    public function testListaNaoTrazOApagado(): void
    {
        $this->get('/api/v1/marital-statuses');
        $this->assertResponseOk();
        $titulos = array_column($this->respostaJson()['data'], 'title');
        $this->assertNotContains('Namorando', $titulos);
        $this->assertContains('Solteiro', $titulos);
    }

    public function testCadastroRecusaOApagado(): void
    {
        $this->post('/api/v1/users', [
            'name' => 'João Pedro',
            'cpf' => '52998224725',
            'birthday' => '2000-01-01',
            'sex' => 'M',
            'marital_status_id' => $this->apagado,
            'email' => 'joao.novo@exemplo.com',
            'phone' => '66999998888',
            'password' => 'senha123',
            'password_confirmation' => 'senha123',
            'aceite_privacidade' => true,
        ]);
        $this->assertResponseCode(422);
        $this->assertArrayHasKey('marital_status_id', $this->respostaJson()['errors']);
        $this->assertSame(0, $this->fetchTable('Users')->find()->where(['cpf' => '52998224725'])->count());
    }

    public function testMeuCadastroRecusaOApagado(): void
    {
        $pessoa = $this->criarUsuario('Ana Souza', idade: 20, sexo: 'F');

        $this->autenticarComo($pessoa);
        $this->patch('/api/v1/users/me', ['marital_status_id' => $this->apagado]);
        $this->assertResponseCode(422);
        $this->assertArrayHasKey('marital_status_id', $this->respostaJson()['errors']);
        $this->assertSame($this->estadosCivis['Solteiro'], (int)$this->fetchTable('Users')->get($pessoa->id)->marital_status_id);
    }

    public function testFichaRecusaOApagado(): void
    {
        $admin = $this->criarUsuario('Antônio Admin', idade: 50, admin: true);
        $pessoa = $this->criarUsuario('Ana Souza', idade: 20, sexo: 'F');

        $this->autenticarComo($admin);
        $this->get("/api/v1/admin/users/{$pessoa->id}");
        $atual = $this->respostaJson()['data'];

        $this->autenticarComo($admin);
        $this->patch("/api/v1/admin/users/{$pessoa->id}", [
            'versao' => $atual['versao'],
            'name' => $atual['name'],
            'cpf' => $atual['cpf'],
            'birthday' => $atual['birthday'],
            'sex' => $atual['sex'],
            'marital_status_id' => $this->apagado,
            'phone' => $atual['phone'],
            'email' => $atual['email'],
            'address' => $atual['address'],
        ]);
        $this->assertResponseCode(422);
        $this->assertArrayHasKey('marital_status_id', $this->respostaJson()['errors']);
        $this->assertSame($this->estadosCivis['Solteiro'], (int)$this->fetchTable('Users')->get($pessoa->id)->marital_status_id);
    }
}
