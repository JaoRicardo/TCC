<?php
declare(strict_types=1);

use Migrations\BaseMigration;

/**
 * LGPD (2026-12-02):
 *
 * - `users.privacy_accepted_at`: quando a pessoa aceitou o Aviso de
 *   Privacidade ao criar a conta (arts. 8º e 9º). Contas antigas ficam null.
 * - `questions.is_sensitive`: pergunta que pede dado sensível (saúde,
 *   religião… art. 5º, II). A organização marca no editor de formulários.
 * - `pre_registrations.sensitive_consent_at`: quando a pessoa autorizou, no
 *   envio do formulário, o uso das respostas sensíveis (art. 11, I).
 *
 * As perguntas de saúde e de religião dos formulários padrão já existentes
 * são marcadas pelo texto (o mesmo do FormulariosSeed), e depois as
 * condicionais delas ("Qual remédio?", "Quais sacramentos?"…).
 */
class AddConsentimentosLgpd extends BaseMigration
{
    private const PERGUNTAS_SENSIVEIS = [
        'Qual igreja e paróquia você frequenta',
        'Possui algum sacramento?',
        'Toma algum remédio controlado?',
        'Possui alguma restrição médica ou fez alguma cirurgia recente?',
        'Possui alguma alergia?',
        'Possui alguma restrição alimentar?',
    ];

    public function up(): void
    {
        $this->table('users')
            ->addColumn('privacy_accepted_at', 'datetime', ['null' => true, 'default' => null])
            ->update();

        $this->table('questions')
            ->addColumn('is_sensitive', 'boolean', ['null' => false, 'default' => false, 'after' => 'is_required'])
            ->update();

        $this->table('pre_registrations')
            ->addColumn('sensitive_consent_at', 'datetime', ['null' => true, 'default' => null])
            ->update();

        $marcas = implode(', ', array_fill(0, count(self::PERGUNTAS_SENSIVEIS), '?'));
        $this->getAdapter()->getConnection()->execute(
            "UPDATE questions SET is_sensitive = 1 WHERE deleted IS NULL AND text IN ({$marcas})",
            self::PERGUNTAS_SENSIVEIS
        );

        // Condicionais de uma pergunta sensível também são sensíveis.
        $this->execute(
            'UPDATE questions filha
             JOIN options o ON o.id = filha.depends_on_option_id
             JOIN questions pai ON pai.id = o.question_id
             SET filha.is_sensitive = 1
             WHERE pai.is_sensitive = 1 AND filha.deleted IS NULL'
        );
    }

    public function down(): void
    {
        $this->table('pre_registrations')->removeColumn('sensitive_consent_at')->update();
        $this->table('questions')->removeColumn('is_sensitive')->update();
        $this->table('users')->removeColumn('privacy_accepted_at')->update();
    }
}
