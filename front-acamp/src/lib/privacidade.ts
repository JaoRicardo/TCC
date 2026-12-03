import { apiFetch } from '$lib/api';

/**
 * LGPD. O texto do Aviso de Privacidade vem do servidor (GET /privacidade,
 * `AvisoPrivacidade.php`), o mesmo que o app mostra.
 */
export type AvisoPrivacidade = {
	atualizado_em: string;
	secoes: { titulo: string; paragrafos: string[] }[];
};

export async function carregarAvisoPrivacidade(): Promise<AvisoPrivacidade | null> {
	try {
		const res = await apiFetch('/privacidade', { redirectOnUnauthorized: false });
		if (!res.ok) return null;
		return ((await res.json()).data as AvisoPrivacidade) ?? null;
	} catch {
		return null;
	}
}

export const ACEITE_OBRIGATORIO = 'Para criar a conta, aceite o Aviso de Privacidade.';

/** Pergunta do formulário, no mínimo que a regra do consentimento precisa. */
type PerguntaSensivel = { id: number; text: string; isSensitive?: boolean };

/**
 * Perguntas marcadas como dado sensível (saúde, religião…) que vão no envio:
 * visíveis e respondidas. Com alguma, o envio pede a autorização (LGPD, art. 11).
 */
export function sensiveisRespondidas<P extends PerguntaSensivel>(
	visiveis: P[],
	respondida: (p: P) => boolean
): P[] {
	return visiveis.filter((p) => p.isSensitive && respondida(p));
}

/** Texto da autorização no fim do formulário (o responsável fala pela criança). */
export function textoDaAutorizacao(peloResponsavel: boolean): string {
	return peloResponsavel
		? 'Como responsável, autorizo a organização a usar estas respostas da criança para cuidar dela durante a atividade.'
		: 'Autorizo a organização a usar estas respostas para cuidar de mim durante a atividade.';
}
