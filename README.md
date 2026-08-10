# Controle de Contas

Aplicativo Flutter Web/PWA para cadastrar contas domésticas, acompanhar
vencimentos e registrar pagamentos. Os dados ficam no próprio dispositivo por
meio de `shared_preferences`, sem necessidade de cadastro ou conexão contínua.

## Funcionalidades

- Cadastro, edição e exclusão de contas.
- Situações paga, pendente, próxima e vencida.
- Filtros para contas pendentes e vencidas.
- Resumo e lembretes dos próximos sete dias.
- Funcionamento offline após a instalação da PWA.

## Executar localmente

Use uma versão estável e recente do Flutter:

```sh
flutter pub get
flutter run -d chrome
```

Antes de enviar alterações:

```sh
flutter analyze
flutter test
flutter build web --release --base-href /Aplicativo---financas/
```

## Publicação

Todo push para `master` executa análise, testes e build. Se todas as etapas
passarem, o workflow `.github/workflows/deploy.yml` publica o resultado no
GitHub Pages:

https://leonardomigliacc.github.io/Aplicativo---financas/

O repositório deve usar **GitHub Actions** como fonte em **Settings → Pages**.

## Armazenamento e privacidade

Os dados são locais ao navegador/dispositivo. Limpar os dados do site ou
desinstalar a PWA pode apagar os cadastros. Ainda não há sincronização entre
dispositivos, autenticação, backup em nuvem ou notificações push.
