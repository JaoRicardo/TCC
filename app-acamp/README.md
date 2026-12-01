# App São Miguel Arcanjo

Versão de celular (Android) da **área do participante** do sistema de inscrições do
Acampamento São Miguel Arcanjo. Usa a mesma API do site (`backend/`, CakePHP); o
painel da organização continua só no site.

O que dá para fazer pelo app:

- ver os acampamentos e eventos e a página de cada um (cronograma, valores, documentos);
- criar conta, entrar e criar a própria senha quando a organização gerou uma provisória;
- se inscrever como campista, servo ou participante;
- acompanhar **Minhas inscrições** e confirmar a inscrição do casal;
- responder o formulário (com rascunho no aparelho), enviando foto ou PDF;
- conferir e corrigir o próprio cadastro e trocar a senha (**Perfil**).

## Rodar na apresentação

Tudo roda no PC: o MySQL, o backend e o emulador Android.

1. **MySQL**: o serviço `MySQL80` tem início manual. Num terminal aberto como
   administrador: `net start MySQL80`.
2. **Backend**, a partir de `backend/`:

   ```sh
   composer servidor
   ```

   A API fica em `http://127.0.0.1:8765`. A porta 8765 também é usada pelo
   Anki: feche o Anki antes.
3. **Emulador**: abra o AVD `Medium_Phone_API_36.1` (Android Studio › Device
   Manager, ou `emulator -avd Medium_Phone_API_36.1`). Dentro do emulador,
   `10.0.2.2` é o próprio PC, e o app já aponta para `http://10.0.2.2:8765`.
4. **Instalar o app**, a partir de `app-acamp/`:

   ```sh
   flutter build apk --release --target-platform android-x64
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```

   O `adb` fica em `%LOCALAPPDATA%\Android\Sdk\platform-tools\`. Use o APK
   *release* (~20 MB): o de depuração (~170 MB) não cabe no emulador
   (`INSUFFICIENT_STORAGE`). Reinstalar mantém o login.
5. **Antes de começar**, abra o Chrome uma vez no emulador e passe pela tela
   de boas-vindas. Os documentos das atividades abrem no Chrome; sem isso, a
   primeira vez cai nessa tela no meio da apresentação.

Para entrar, crie uma conta pelo próprio app (**Criar conta**) ou use uma conta
de participante já cadastrada pelo site.

### Desenvolvimento

```sh
flutter run                                           # no emulador, com recarga rápida
flutter run --dart-define=SERVIDOR=http://<ip>:8765   # outro endereço da API (ex.: celular de verdade na mesma rede)
flutter analyze                                       # lints e tipos
flutter test                                          # testes das regras (test/regras)
```

## Como o código está organizado

Pacotes poucos e comuns: `http` (API), `provider` (estado), `shared_preferences`
(login e rascunhos guardados no aparelho), `go_router` (telas), `image_picker` e
`file_picker` (arquivos do formulário), `url_launcher` (documentos).

| Pasta / arquivo | O que tem |
| --- | --- |
| `lib/main.dart` | Abre o app, a abertura azul e a janela do casal por cima de tudo |
| `lib/config.dart` | Endereço da API |
| `lib/api/cliente_api.dart` | Fala com a API: põe o token, renova o login quando ele vence (1 hora) |
| `lib/sessao.dart` | Quem está logado (entrar, criar conta, sair) |
| `lib/rotas.dart` | As telas e seus endereços; `regras/navegacao.dart` decide para onde mandar |
| `lib/telas/` | Uma tela por arquivo (Início, atividade, Minhas inscrições, formulário, perfil...) |
| `lib/componentes/` | Peças reaproveitadas (botões, campos, cartões, janelas) |
| `lib/servicos/` | Os pedidos à API de cada assunto |
| `lib/modelos/` | Os dados como vêm da API (atividade, inscrição, formulário, usuário) |
| `lib/regras/` | As regras mostradas nas telas, sem Flutter, testadas em `test/regras/` |
| `lib/tema.dart` | Cores e fontes do site (Cormorant Garamond e Source Sans 3, em `assets/fontes`) |

As regras de `lib/regras/` repetem as do site (`front-acamp/src/lib/*.ts`); o
servidor é sempre quem decide de verdade.

## Ícone e abertura

O ícone e a abertura nativa saem do logo `assets/imagens/logo-asas.png`, em
dourado sobre o azul `#1B2F5E`. Para refazer:

```sh
powershell -ExecutionPolicy Bypass -File ferramentas/gerar_imagens_icone.ps1   # assets/icone/*.png
dart run flutter_launcher_icons                                                # flutter_launcher_icons.yaml
dart run flutter_native_splash:create                                          # flutter_native_splash.yaml
```

## Problemas conhecidos

- O servidor de desenvolvimento do PHP às vezes corta o fim de uma resposta
  através da rede do emulador. O app repete a consulta uma vez quando a
  resposta chega incompleta.
- Parar o `composer servidor` pode deixar o `php` rodando na porta 8765. Confira
  com `Get-NetTCPConnection -LocalPort 8765` e encerre o processo.
