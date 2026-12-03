<script lang="ts">
	// Aviso de Privacidade (LGPD), público. O texto vem do servidor.
	import CabecalhoSite from '$lib/components/CabecalhoSite.svelte';
	import TextoPrivacidade from '$lib/components/TextoPrivacidade.svelte';
</script>

<svelte:head>
	<title>Aviso de Privacidade | Acampamento São Miguel</title>
	<link rel="preconnect" href="https://fonts.googleapis.com" />
	<link
		href="https://fonts.googleapis.com/css2?family=Cormorant+Garamond:wght@500;600;700&family=Source+Sans+3:wght@400;500;600;700&display=swap"
		rel="stylesheet"
	/>
</svelte:head>

<div class="pagina">
	<CabecalhoSite />

	<main class="folha">
		<a href="/dashboard" class="voltar">← Acampamentos e Eventos</a>
		<article class="cartao">
			<h1>Aviso de Privacidade</h1>
			<p class="intro">Como o sistema do acampamento usa e protege os seus dados, conforme a LGPD (Lei nº 13.709/2018).</p>
			<TextoPrivacidade />
		</article>
	</main>
</div>

<style>
	.pagina {
		min-height: 100vh;
		background: #f7f2e7;
		font-family: 'Source Sans 3', system-ui, sans-serif;
		color: #1e2233;
	}

	.folha {
		display: flex;
		flex-direction: column;
		gap: 16px;
		max-width: 760px;
		margin: 0 auto;
		padding: 16px 16px 48px;
	}

	.voltar {
		align-self: flex-start;
		min-height: 44px;
		display: flex;
		align-items: center;
		font-size: 16px;
		font-weight: 600;
		color: #1b2f5e;
		text-decoration: none;
	}

	.cartao {
		display: flex;
		flex-direction: column;
		gap: 18px;
		padding: clamp(22px, 5vw, 40px);
		background: #fffdf8;
		border: 1px solid #e3d8bc;
		border-radius: 16px;
	}

	h1 {
		margin: 0;
		font: 600 40px/1.1 'Cormorant Garamond', serif;
		color: #1b2f5e;
	}

	.intro {
		margin: 0;
		font-size: 18px;
		line-height: 1.5;
		color: #4f5468;
	}
</style>
