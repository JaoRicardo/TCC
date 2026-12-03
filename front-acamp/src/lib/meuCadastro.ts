/**
 * Meu cadastro (`dashboard/perfil`): quais dados a pessoa mudou e ainda não
 * salvou, para o aviso "Sair sem salvar?" (o mesmo da ficha no painel).
 */
export type DadosDoCadastro = {
	name: string;
	sex: string;
	marital_status_id: string;
	phone: string;
	email: string;
	cep: string;
	city: string;
};

/** Na ordem em que aparecem na tela. */
const ROTULOS: Record<keyof DadosDoCadastro, string> = {
	name: 'Nome completo',
	sex: 'Sexo',
	marital_status_id: 'Estado civil',
	phone: 'Telefone',
	email: 'E-mail',
	cep: 'CEP',
	city: 'Cidade'
};

/** Rótulos dos campos que mudaram: ["Telefone", "Cidade"]. */
export function camposAlterados(antes: DadosDoCadastro, agora: DadosDoCadastro): string[] {
	return (Object.keys(ROTULOS) as (keyof DadosDoCadastro)[])
		.filter((campo) => antes[campo] !== agora[campo])
		.map((campo) => ROTULOS[campo]);
}

/** "Telefone e Cidade", "Sexo, Telefone e Cidade" */
export function listaPt(itens: string[]): string {
	return itens.length <= 1 ? (itens[0] ?? '') : `${itens.slice(0, -1).join(', ')} e ${itens[itens.length - 1]}`;
}

/** "Você alterou 2 dados: Telefone e Cidade. Se sair, as alterações se perdem." */
export function textoSairSemSalvar(campos: string[]): string {
	const quantos = campos.length === 1 ? '1 dado' : `${campos.length} dados`;
	return `Você alterou ${quantos}: ${listaPt(campos)}. Se sair, as alterações se perdem.`;
}
