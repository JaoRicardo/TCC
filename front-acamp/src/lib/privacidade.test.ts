import { describe, expect, it } from 'vitest';
import { sensiveisRespondidas, textoDaAutorizacao } from './privacidade';

const p = (id: number, isSensitive: boolean) => ({ id, text: `P${id}`, isSensitive });

describe('sensiveisRespondidas', () => {
	it('pega só as sensíveis que foram respondidas', () => {
		const respostas: Record<number, string> = { 1: 'M', 2: 'Não', 3: '' };
		const lista = sensiveisRespondidas([p(1, false), p(2, true), p(3, true)], (q) => !!respostas[q.id]);
		expect(lista.map((q) => q.id)).toEqual([2]);
	});

	it('sem pergunta sensível, não pede autorização', () => {
		expect(sensiveisRespondidas([p(1, false)], () => true)).toEqual([]);
	});

	it('pergunta antiga sem o campo conta como não sensível', () => {
		expect(sensiveisRespondidas([{ id: 1, text: 'x' }], () => true)).toEqual([]);
	});
});

describe('textoDaAutorizacao', () => {
	it('o responsável autoriza pela criança', () => {
		expect(textoDaAutorizacao(true)).toContain('responsável');
		expect(textoDaAutorizacao(false)).not.toContain('responsável');
	});
});
