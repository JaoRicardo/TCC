/**
 * Regras da senha que as telas conferem antes de enviar (criar conta e
 * alterar senha). O servidor repete as duas (UsersTable / trocarSenha).
 */

export const SENHA_MINIMO = 6;

export const SENHA_COM_ESPACO = 'A senha não pode ter espaços.';

/** Qualquer espaço: no meio, no começo/fim, tab ou espaço "invisível" colado. */
export function senhaTemEspaco(senha: string): boolean {
	return /[\s\p{Z}]/u.test(senha);
}
