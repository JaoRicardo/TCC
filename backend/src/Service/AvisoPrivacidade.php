<?php
declare(strict_types=1);

namespace App\Service;

/**
 * Texto do Aviso de Privacidade (LGPD, art. 9º), num lugar só: o site e o app
 * mostram o que vem de GET /privacidade. A pessoa aceita ao criar a conta
 * (`users.privacy_accepted_at`).
 *
 * Mudou o texto? Troque também a data em ATUALIZADO_EM.
 */
class AvisoPrivacidade
{
    public const ATUALIZADO_EM = '2026-12-02';

    /** @var array<int, array{titulo: string, paragrafos: array<int, string>}> */
    public const SECOES = [
        [
            'titulo' => 'Quem cuida dos seus dados',
            'paragrafos' => [
                'A organização do Acampamento São Miguel Arcanjo, da comunidade, é a responsável pelos dados deste sistema.',
                'Dúvidas e pedidos sobre os seus dados: fale com a organização.',
            ],
        ],
        [
            'titulo' => 'Quais dados guardamos',
            'paragrafos' => [
                'Da conta: nome, CPF, data de nascimento, sexo, estado civil, e-mail, telefone, cidade e CEP.',
                'Das inscrições: as respostas dos formulários e os arquivos enviados, como o documento de identidade.',
                'Alguns formulários pedem dados sensíveis, como saúde (remédios, alergias) e religião (paróquia, sacramentos). Esses só são guardados com a sua autorização, pedida no envio do formulário.',
            ],
        ],
        [
            'titulo' => 'Para que usamos',
            'paragrafos' => [
                'Para fazer as inscrições, os sorteios e as equipes de servos. A cidade decide quem participa do sorteio; a data de nascimento decide a categoria.',
                'Os dados de saúde servem para cuidar de você durante a atividade.',
                'Para falar com você sobre as suas inscrições.',
            ],
        ],
        [
            'titulo' => 'Quem vê',
            'paragrafos' => [
                'Só as pessoas da organização que têm permissão para cada parte do painel.',
                'Os documentos enviados não ficam em endereço público: só abrem para quem tem permissão.',
                'Não vendemos nem passamos seus dados para outras empresas ou pessoas.',
            ],
        ],
        [
            'titulo' => 'Crianças e adolescentes',
            'paragrafos' => [
                'O formulário de criança é preenchido pelo pai, pela mãe ou pelo responsável, que autoriza o uso dos dados dela.',
            ],
        ],
        [
            'titulo' => 'Por quanto tempo',
            'paragrafos' => [
                'Enquanto a sua conta existir.',
                'Arquivos de formulários que não foram enviados são apagados 30 dias depois do início da atividade.',
            ],
        ],
        [
            'titulo' => 'Seus direitos',
            'paragrafos' => [
                'Você pode corrigir seus dados em Meu cadastro. CPF e data de nascimento são corrigidos pela organização.',
                'Você pode pedir à organização: saber quais dados temos, receber uma cópia, apagar a conta ou retirar uma autorização.',
            ],
        ],
        [
            'titulo' => 'Segurança',
            'paragrafos' => [
                'A senha é guardada de um jeito que ninguém consegue ler, nem a organização.',
                'O sistema registra quem alterou seus dados e quando.',
            ],
        ],
    ];

    /** O que GET /privacidade devolve. */
    public static function paraApi(): array
    {
        return ['atualizado_em' => self::ATUALIZADO_EM, 'secoes' => self::SECOES];
    }
}
