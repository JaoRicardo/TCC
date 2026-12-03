import { describe, expect, it } from 'vitest';
import { camposAlterados, listaPt, textoSairSemSalvar, type DadosDoCadastro } from './meuCadastro';

const antes: DadosDoCadastro = {
	name: 'Ana Souza',
	sex: 'F',
	marital_status_id: '1',
	phone: '(66) 99876-5432',
	email: 'ana@exemplo.com',
	cep: '78850-000',
	city: 'Primavera do Leste'
};

describe('camposAlterados', () => {
	it('nada mudou', () => {
		expect(camposAlterados(antes, { ...antes })).toEqual([]);
	});

	it('na ordem da tela, com o nome de cada campo', () => {
		const agora = { ...antes, city: 'Poxoréu', phone: '(66) 99999-0000', marital_status_id: '3' };
		expect(camposAlterados(antes, agora)).toEqual(['Estado civil', 'Telefone', 'Cidade']);
	});
});

describe('textoSairSemSalvar', () => {
	it('um dado', () => {
		expect(textoSairSemSalvar(['Telefone'])).toBe('Você alterou 1 dado: Telefone. Se sair, as alterações se perdem.');
	});

	it('vários dados', () => {
		expect(textoSairSemSalvar(['Sexo', 'Telefone', 'Cidade'])).toBe(
			'Você alterou 3 dados: Sexo, Telefone e Cidade. Se sair, as alterações se perdem.'
		);
	});

	it('lista em português', () => {
		expect(listaPt([])).toBe('');
		expect(listaPt(['CEP', 'Cidade'])).toBe('CEP e Cidade');
	});
});
