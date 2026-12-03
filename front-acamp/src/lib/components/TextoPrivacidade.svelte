<script lang="ts">
	/** O texto do Aviso de Privacidade (página /privacidade e janela do cadastro). */
	import { onMount } from 'svelte';
	import { carregarAvisoPrivacidade, type AvisoPrivacidade } from '$lib/privacidade';

	let { nivel = 2 }: { nivel?: 2 | 3 } = $props();

	let aviso = $state<AvisoPrivacidade | null>(null);
	let falhou = $state(false);

	onMount(async () => {
		aviso = await carregarAvisoPrivacidade();
		falhou = aviso === null;
	});
</script>

{#if aviso}
	<div class="aviso">
		{#each aviso.secoes as secao (secao.titulo)}
			<section>
				<svelte:element this={`h${nivel}`} class="aviso-titulo">{secao.titulo}</svelte:element>
				{#each secao.paragrafos as paragrafo}
					<p>{paragrafo}</p>
				{/each}
			</section>
		{/each}
		<p class="aviso-data">Atualizado em {aviso.atualizado_em.split('-').reverse().join('/')}.</p>
	</div>
{:else if falhou}
	<p role="alert">Não foi possível carregar o Aviso de Privacidade. Tente de novo.</p>
{:else}
	<p role="status">Carregando...</p>
{/if}

<style>
	.aviso {
		display: flex;
		flex-direction: column;
		gap: 18px;
	}

	section {
		display: flex;
		flex-direction: column;
		gap: 6px;
	}

	.aviso-titulo {
		margin: 0;
		font: 600 22px/1.2 'Cormorant Garamond', serif;
		color: #1b2f5e;
	}

	p {
		margin: 0;
		font-size: 17px;
		line-height: 1.5;
		color: #2b3045;
	}

	.aviso-data {
		font-size: 15px;
		color: #4f5468;
	}
</style>
