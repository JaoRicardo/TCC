import { describe, expect, it } from 'vitest';
import { senhaTemEspaco } from './senha';

describe('senhaTemEspaco', () => {
	it('aceita senha sem espaço', () => {
		expect(senhaTemEspaco('senha123')).toBe(false);
		expect(senhaTemEspaco('S3nh@!_forte')).toBe(false);
	});

	it('recusa espaço em qualquer lugar', () => {
		expect(senhaTemEspaco('nova senha')).toBe(true);
		expect(senhaTemEspaco(' novasenha')).toBe(true);
		expect(senhaTemEspaco('novasenha ')).toBe(true);
		expect(senhaTemEspaco('      ')).toBe(true);
	});

	it('recusa tab e espaço "invisível" colado', () => {
		expect(senhaTemEspaco('nova\tsenha')).toBe(true);
		expect(senhaTemEspaco('nova senha')).toBe(true);
	});
});
