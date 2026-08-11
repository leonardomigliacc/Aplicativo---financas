# Controle de Contas

Aplicativo Flutter Web/PWA para cadastrar contas domésticas, acompanhar
vencimentos e registrar pagamentos em família. Firebase Authentication e Cloud
Firestore mantêm os dados sincronizados entre os dispositivos autorizados.

## Funcionalidades

- Cadastro, edição e exclusão de contas.
- Lista mensal em ordem de vencimento, destacando data, nome e valor.
- Contas recorrentes mensais e parceladas, com planejamento de até 120 meses.
- Situações paga, pendente, próxima e vencida.
- Navegação mensal com totais a pagar, pagos e geral.
- Categorias padronizadas, resumo de gastos por categoria e filtro de contas.
- Filtros para contas pagas, pendentes, próximas e vencidas.
- Lembretes dos próximos sete dias.
- Login por e-mail e senha.
- Criação de família e entrada por código de convite.
- Lista de membros da família, com identificação do administrador e usuário atual.
- Menu separado para contas e dívidas.
- Cadastro, edição e exclusão de dívidas, com total familiar sincronizado.
- Sincronização em tempo real e funcionamento offline.
- Migração automática das contas que estavam salvas localmente.

## Executar localmente

Use uma versão estável e recente do Flutter:

```sh
flutter pub get
flutter run -d chrome
```

O projeto Firebase utilizado é `app-financas-d9aca`. A configuração pública da
aplicação Web está em `lib/firebase_options.dart`. Para configurar plataformas
nativas futuramente, execute `flutterfire configure` novamente.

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

As contas ficam em `families/{familyId}/bills` e as dívidas em
`families/{familyId}/debts` no Cloud Firestore. As regras em
`firestore.rules` permitem acesso somente a usuários autenticados que fazem
parte da família. O código da família funciona como convite e deve ser enviado
somente a pessoas autorizadas.

Ao cadastrar uma recorrência ou parcelamento, cada mês é criado como uma conta
individual sincronizada. Isso permite marcar, editar ou excluir somente uma
ocorrência sem alterar as demais. O valor informado em um parcelamento é o valor
de cada parcela.

A persistência offline usa o cache do Firestore. Em dispositivos compartilhados,
o usuário deve sair da conta ao terminar. Notificações push ainda não foram
implementadas.
