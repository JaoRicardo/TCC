<?php
declare(strict_types=1);

use Migrations\BaseMigration;

/**
 * Estados civis "Namorando" e "Separado" deixam de existir (decisão do
 * usuário, 2026-12-03): quem estava com um deles passa a "Solteiro".
 *
 * Os dois ficam apagados (soft delete), não somem da tabela: assim nenhuma
 * conta fica apontando para um estado civil que não existe. A mudança fica
 * anotada no registro de alterações da ficha, como feita pelo "Sistema".
 * Ids procurados pelo título, nunca fixos.
 */
class TirarNamorandoESeparado extends BaseMigration
{
    private const SAEM = ['Namorando', 'Separado'];

    public function up(): void
    {
        $conexao = $this->getAdapter()->getConnection();
        $agora = date('Y-m-d H:i:s');

        $saem = $conexao->execute(
            'SELECT id, title FROM marital_statuses WHERE deleted IS NULL AND title IN (?, ?)',
            self::SAEM
        )->fetchAll('assoc');
        if (!$saem) return;

        $solteiro = $conexao->execute(
            "SELECT id FROM marital_statuses WHERE deleted IS NULL AND title = 'Solteiro' ORDER BY id LIMIT 1"
        )->fetch('assoc');

        foreach ($saem as $estado) {
            $pessoas = $conexao->execute(
                'SELECT id FROM users WHERE marital_status_id = ? AND deleted IS NULL',
                [$estado['id']]
            )->fetchAll('assoc');
            if ($pessoas && !$solteiro) {
                throw new RuntimeException('Estado civil "Solteiro" não encontrado.');
            }

            foreach ($pessoas as $pessoa) {
                $conexao->execute(
                    'INSERT INTO user_change_logs (user_id, author_id, description, created) VALUES (?, NULL, ?, ?)',
                    [
                        $pessoa['id'],
                        "Estado civil passou de {$estado['title']} para Solteiro ({$estado['title']} saiu da lista).",
                        $agora,
                    ]
                );
            }
            if ($solteiro) {
                $conexao->execute(
                    'UPDATE users SET marital_status_id = ?, modified = ? WHERE marital_status_id = ?',
                    [$solteiro['id'], $agora, $estado['id']]
                );
            }
            $conexao->execute(
                'UPDATE marital_statuses SET deleted = ?, modified = ? WHERE id = ?',
                [$agora, $agora, $estado['id']]
            );
        }
    }

    /** Os dois voltam para a lista; quem passou a Solteiro continua Solteiro. */
    public function down(): void
    {
        $this->getAdapter()->getConnection()->execute(
            'UPDATE marital_statuses SET deleted = NULL WHERE title IN (?, ?)',
            self::SAEM
        );
    }
}
