import { apiFetch, API_BASE_URL } from '$lib/api';

export interface OpcaoPergunta {
	id: number;
	text: string;
}

export interface PerguntaFormulario {
	id: number;
	text: string;
	type: string;
	isRequired: boolean;
	/** Dado sensível da LGPD (saúde, religião…): o envio pede autorização. */
	isSensitive?: boolean;
	order: number;
	dependsOnOptionId: number | null;
	options: OpcaoPergunta[];
	/** Escolha: id da opção (múltipla: JSON de ids). Arquivo: id do arquivo. */
	answer: string | null;
	/** Pergunta de arquivo: o arquivo atual (já sobe ao ser escolhido, antes do envio). */
	arquivo: ArquivoEnviado | null;
}

export interface SecaoFormulario {
	id: number;
	title: string;
	order: number;
	questions: PerguntaFormulario[];
}

export interface PerfilConfirmacao {
	nome: string;
	cpf: string;
	telefone: string;
	email: string;
	data_nascimento: string | null;
	sexo: string;
	estado_civil: string | null;
	endereco: { cidade: string; cep: string } | null;
}

/** Arquivo enviado numa pergunta do tipo "arquivo" (sem o arquivo em si: ele só abre no painel). */
export interface ArquivoEnviado {
	id: number;
	nome: string;
	tipo: 'imagem' | 'pdf';
	/** Em bytes. */
	tamanho: number;
	enviado_em: string | null;
}

/** Pedido de correção aberto (a pessoa não vê o nome de quem pediu). */
export interface CorrecaoPedida {
	id: number;
	pedida_em: string | null;
	motivo: string;
	/** Perguntas que a organização marcou para corrigir. */
	perguntas: number[];
	/** Corrigir até (AAAA-MM-DDTHH:mm). */
	prazo: string | null;
}

export interface PrazoFormulario {
	/** Data-limite para responder, no formato YYYY-MM-DDTHH:mm. */
	limite: string;
	vencido: boolean;
	/** Suplente responde no mesmo prazo, mas a consequência de perder é outra. */
	eh_suplente: boolean;
}

export interface PagamentoInscricao {
	necessario: boolean;
	valor: number;
	pago: boolean;
	/** Suplente responde o formulário mas não paga a taxa. */
	eh_suplente: boolean;
	/** A data de pagamento cadastrada na atividade já passou. */
	prazo_vencido: boolean;
	prazo: string | null;
}

export interface AtividadeFormulario {
	id: number;
	nome: string;
	categoria: string | null;
	/** Regra da categoria: o responsável preenche, na conta da criança (os textos falam da criança). */
	preenchidoPeloResponsavel?: boolean;
	local: string | null;
	inicio: string | null;
	/** Último dia (YYYY-MM-DD). */
	fim: string | null;
}

export interface FormularioData {
	status: string;
	/** Inscrição em evento: o formulário faz parte da inscrição, que só conclui no envio. */
	eh_evento: boolean;
	atividade: AtividadeFormulario | null;
	/** Existe formulário para esta pessoa ver (ela foi selecionada E há perguntas). */
	formulario_disponivel: boolean;
	/** A organização já cadastrou perguntas para este acampamento. */
	formulario_montado: boolean;
	/** Ainda dá para responder/alterar (prazo aberto). */
	editavel: boolean;
	/** Explicação pronta de por que não é possível responder agora. */
	motivo_indisponivel: string | null;
	respondido: boolean;
	/** Primeiro envio (YYYY-MM-DDTHH:mm); null em envios de antes de o sistema guardar a data. */
	enviado_em: string | null;
	/** Quando autorizou o uso das respostas sensíveis (null = ainda não). */
	consentimento_em?: string | null;
	total_perguntas: number;
	prazo: PrazoFormulario | null;
	perfil: PerfilConfirmacao;
	/** A organização pediu correção: o formulário reabre até o prazo da correção. */
	correcao: CorrecaoPedida | null;
	sections: SecaoFormulario[];
	pagamento: PagamentoInscricao | null;
}

export async function getFormulario(
	preRegId: number | string
): Promise<{ data?: FormularioData; error?: string }> {
	const res = await apiFetch(`/inscricoes/${preRegId}/formulario`);
	const data = await res.json();
	if (res.ok) return { data: data.data };
	return { error: data.error || 'Erro ao carregar formulário' };
}

export async function salvarFormulario(
	preRegId: number | string,
	answers: { question_id: number; answer: string }[],
	/** Autorização das respostas sensíveis (LGPD, art. 11). */
	consentimentoDadosSensiveis = false
): Promise<{ success: boolean; error?: string; pagamento?: PagamentoInscricao; correcaoEnviada?: boolean }> {
	const res = await apiFetch(`/inscricoes/${preRegId}/formulario`, {
		method: 'POST',
		body: JSON.stringify({ answers, consentimento_dados_sensiveis: consentimentoDadosSensiveis })
	});
	const data = await res.json();
	if (res.ok) return { success: true, pagamento: data.pagamento, correcaoEnviada: !!data.correcao_enviada };
	return { success: false, error: data.error || 'Erro ao salvar formulário' };
}

/** Foto ou PDF, até 5 MB (o servidor confere de novo pelo conteúdo). */
export const TAMANHO_MAXIMO_ARQUIVO = 5 * 1024 * 1024;
export const TIPOS_DE_ARQUIVO = ['image/jpeg', 'image/png', 'image/webp', 'application/pdf'];

/** Envio em andamento: `cancelar()` interrompe; `resultado` diz como terminou. */
export interface EnvioDeArquivo {
	cancelar: () => void;
	resultado: Promise<{ data?: ArquivoEnviado; error?: string; conexao?: boolean; cancelado?: boolean }>;
}

/**
 * Envia o arquivo de uma pergunta na hora em que a pessoa escolhe. Usa
 * XMLHttpRequest (e não fetch) para mostrar o progresso do envio.
 */
export function enviarArquivo(
	preRegId: number | string,
	questionId: number,
	arquivo: File,
	progresso: (pct: number) => void
): EnvioDeArquivo {
	const xhr = new XMLHttpRequest();
	const resultado = new Promise<Awaited<EnvioDeArquivo['resultado']>>((resolve) => {
		const corpo = new FormData();
		corpo.append('question_id', String(questionId));
		corpo.append('arquivo', arquivo);
		xhr.open('POST', `${API_BASE_URL}/inscricoes/${preRegId}/arquivo`);
		xhr.setRequestHeader('Accept', 'application/json');
		const token = localStorage.getItem('token');
		if (token) xhr.setRequestHeader('Authorization', `Bearer ${token}`);
		xhr.upload.onprogress = (e) => {
			if (e.lengthComputable) progresso(Math.min(99, Math.round((e.loaded * 100) / e.total)));
		};
		xhr.onload = () => {
			let data: { data?: ArquivoEnviado; error?: string } = {};
			try {
				data = JSON.parse(xhr.responseText);
			} catch {
				/* resposta sem JSON (ex.: limite do servidor) */
			}
			if (xhr.status >= 200 && xhr.status < 300 && data.data) {
				progresso(100);
				resolve({ data: data.data });
			} else if (xhr.status === 413) {
				resolve({ error: 'O arquivo é grande demais. Envie uma foto ou PDF de até 5 MB.' });
			} else {
				resolve({ error: data.error || 'Não foi possível enviar o arquivo. Tente de novo.' });
			}
		};
		xhr.onerror = () => resolve({ conexao: true });
		xhr.onabort = () => resolve({ cancelado: true });
		xhr.send(corpo);
	});
	return { cancelar: () => xhr.abort(), resultado };
}
