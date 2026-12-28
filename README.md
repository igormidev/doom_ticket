<img src="Apple/Assets.xcassets/AppIcon.appiconset/Mac-128@1x.png" width="80" alt="Doom Ticket">

# Doom Ticket

Conclua uma tarefa para ganhar tempo de tela. Escolha um bilhete na carteira e deslize pelo pontilhado para rasgá-lo. O relógio continua correndo mesmo quando você sai do app.

Aplicativos nativos para **iPhone e Mac** em português do Brasil e inglês. Uma conta sincroniza tarefas, bilhetes, fila de análises e histórico pelo Serverpod.

<p>
  <img src="docs/screens/signin.png" alt="Entrar ou criar uma conta" width="23%">
  <img src="docs/screens/wallet.png" alt="Carteira de bilhetes" width="23%">
  <img src="docs/screens/tear.png" alt="Gesto de rasgar o bilhete" width="23%">
  <img src="docs/screens/insights.png" alt="Histórico de uso" width="23%">
</p>

Capturas do simulador com dados de teste. Veja também o [guia narrado](docs/screens/guide.png), a [seleção de tarefas](docs/screens/tasks.png) e a [configuração da recompensa](docs/screens/reward.png).

## Primeiros passos

1. Escolha **Criar conta** no [iPhone](docs/ios.md) ou no [Mac](docs/mac.md). Use o olho para conferir a senha durante a digitação. Entre no outro dispositivo com o mesmo e-mail e senha. O e-mail serve como identificador. Não há código de confirmação, verificação da caixa postal ou recuperação por e-mail. Guarde a senha em um gerenciador.
2. Autorize o Tempo de Uso no iPhone e a Acessibilidade no Mac. Escolha os aplicativos que deseja pausar em cada dispositivo. Para proteger sites mesmo com o app do Mac fechado, siga as [instruções da extensão para Helium e Chrome](docs/mac.md#proteção-adicional-no-helium-e-chrome).
3. Em **Tarefas**, toque em **+**. Escolha o tipo de tarefa e preencha os dados. Para ganhar por tempo, defina primeiro o intervalo e depois a recompensa. A sugestão inicial é ganhar 20 segundos a cada minuto. Ajuste o limite diário e toque em **Criar tarefa** no fim do formulário.
4. Use **Bilhetes** para iniciar o tempo no dispositivo atual. Visite **Análises** para comparar o total recebido e utilizado por dia ou por tarefa. Use o botão de sincronização quando quiser atualizar o saldo.

| Tarefa | Como ganhar |
| --- | --- |
| Local | No iPhone, marque o lugar no Apple Maps. Confirme a chegada ou conte o tempo de permanência até sair ou parar a visita. |
| Foto | Tire uma foto no iPhone ou no Mac. Abra a fila no Mac e inicie a análise em ordem de chegada. |
| Vídeo | Use a webcam do Mac. Ao parar, a CLI avalia uma sequência de até 12 imagens. O app não cria um arquivo de vídeo. |
| Uso de aplicativos | Selecione os apps em cada aparelho. Ganhe ao atingir uma meta ou em proporção ao uso. |
| API | Dê a um agente de confiança um identificador para [listar as tarefas e registrar uma conclusão ou duração](docs/api.md#agent-api). |

## Editar e excluir tarefas

Abra a tarefa e toque em **Editar tarefa** para mudar o nome, a descrição ou a pergunta de uma análise por IA. A nova pergunta vale para os próximos envios. Fotos já enviadas mantêm os critérios originais.

Se a academia mudar de endereço, busque o novo local ou mova o pino no mapa e ajuste o raio. Encerre uma visita em andamento antes de mover o pino. As mudanças valem na hora e preservam o histórico, os bilhetes, o progresso diário e o prazo de qualquer aumento agendado.

Em **Editar recompensa**, você pode ajustar o intervalo, a recompensa e o limite diário. O limite muda na hora. Em tarefas por tempo, só os aumentos na proporção entre tempo ganho e tempo de atividade levam 24 horas. Para uma tarefa de 20 segundos por minuto, ganhar 40 segundos a cada dois minutos mantém a taxa e vale na hora. Ganhar 15 segundos a cada 30 segundos aumenta a taxa e exige a espera. Em tarefas de valor fixo, a espera só vale ao aumentar a recompensa. Você pode cancelar o aumento antes de o prazo terminar.

**Excluir tarefa** pede confirmação e remove a tarefa, o progresso e as análises da tarefa em todos os dispositivos sincronizados. Os bilhetes que você já ganhou continuam disponíveis.

## Contas e privacidade

O servidor usa o provedor de e-mail do Serverpod e sessões revogáveis. Cada dispositivo guarda seu token no Keychain. **Sair** encerra a sessão atual. **Excluir conta** remove os dados do servidor e invalida as sessões dos dois clientes. Os UUIDs de automação autorizam ações por conta própria. Mantenha-os privados.

Em **Ajustes** no Mac, escolha [Codex](https://developers.openai.com/codex/cli/) ou [Claude Code](https://code.claude.com/docs/en/cli-reference), modelo e esforço. O Codex oferece também a opção de modo rápido. A configuração fica separada por conta do Doom Ticket. O login da CLI é o do perfil local do macOS. Usuários de um mesmo perfil compartilham essa sessão. O app verifica o login por assinatura e recusa os modos de chave de API. O provedor recebe o critério e as imagens da tarefa. Os limites e condições do seu plano se aplicam.

O iPhone precisa ter visto o Mac conectado nas últimas 24 horas para criar tarefas de IA ou enviar evidências. Fotos são comprimidas, enviadas ao servidor e apagadas após aprovação ou recusa. Se a análise falhar, a foto continua na fila para nova tentativa. O Mac exibe o caminho do log local. Em tarefas de vídeo, apenas a duração, o estado da análise e o resultado chegam ao servidor.

Os bloqueios individuais dependem das permissões e das APIs de cada sistema. A extensão só mantém as regras do navegador nos perfis em que continua instalada e ativa. O Mac precisa executar o app para medir uso e bloquear aplicativos. No iPhone, o sistema controla a entrega dos eventos e o retorno ao app escolhido. Consulte as [limitações do Tempo de Uso](docs/ios.md#blocking-and-expiration) antes de testar.

## Desenvolvimento

Abra [DoomTicket.xcodeproj](DoomTicket.xcodeproj) no Xcode. Use o esquema `Phone` para iOS 18+ ou `Desktop` para macOS 15+. O projeto foi compilado com Xcode 27.3. O SDK deve incluir a resposta de bloqueio do iOS 26.5. Para regenerar o projeto depois de editar [project.yml](project.yml), execute `xcodegen generate`.

```sh
xcodebuild -project DoomTicket.xcodeproj -scheme Desktop -configuration Release \
  -destination 'platform=macOS' build
xcodebuild -project DoomTicket.xcodeproj -scheme Phone \
  -destination 'generic/platform=iOS Simulator' build
```

O esquema Desktop usa assinatura ad hoc local. Para distribuição do iPhone, confira a [lista de verificação de assinatura e testes](docs/release.md). Em um fork, substitua o time, os identificadores do app e o grupo compartilhado nos arquivos de configuração e no código.

Os clientes deste repositório apontam para `https://doomticket.serverpod.space/v1/`. Para usar sua própria infraestrutura, configure o [servidor Dart e PostgreSQL](backend/backend_server/README.md), altere `API.base` em [Protocol.swift](Apple/Shared/Protocol.swift) e ajuste as URLs dos testes de integração. A [referência HTTP](docs/api.md) descreve as operações e seus limites.

## Verificação

Veja os [resultados da versão 1.0](docs/verification.md) e os testes pendentes em dispositivo físico.

Os [testes de integração no iPhone](docs/ios.md#signed-device-tests) verificam o App Group, o Keychain e as sessões no servidor. No modo de aparelho físico, o script substitui temporariamente o app instalado. Use um dispositivo de teste e tenha uma versão assinada para reinstalar.

Os testes locais de análise, tempo, seleção de domínios e câmera usam dados sintéticos. Os scripts em [Mac](docs/mac.md#verificação-local) incluem também um teste da extensão em um perfil descartável.

```sh
Apple/Mac/Tests/run.sh
Apple/Mac/Tests/capture.sh
Tests/iOS/run.sh
swiftc -parse-as-library Apple/Shared/Protocol.swift Apple/Reviews/Reviewer.swift \
  Tests/ReviewerLogin.swift -o /tmp/doom-reviewer-login
/tmp/doom-reviewer-login
```

Os testes de interface abaixo acessam o servidor configurado, criam contas temporárias e as excluem ao terminar. Use um simulador separado, inicializado e sem sessão pessoal. O segundo comando monta a carteira em um alvo de teste isolado, sem autorização de Tempo de Uso. Ele testa o Apple Maps e usa coordenadas simuladas para verificar o crédito por localização. O teste restaura a localização anterior do simulador ao terminar.

```sh
xcodebuild -project DoomTicket.xcodeproj -scheme Phone \
  -destination "id=$SIMULATOR_UDID" -parallel-testing-enabled NO test
Tests/Wallet/run.sh "$SIMULATOR_UDID"
```

O teste opcional `Tests/cloud-review.sh` envia [duas imagens de teste](docs/fixtures.md) ao servidor e consome duas análises da assinatura do Codex no Mac. Ele verifica a fila, os resultados e a revogação das sessões. Para testar o servidor sem consumir análises, siga o [guia do backend](backend/backend_server/README.md).

## Licença

O código original usa a [licença MIT](LICENSE). A narração foi gerada com ElevenLabs. As capturas do iOS, as imagens de teste e os recursos de terceiros continuam sujeitos aos termos dos respectivos fornecedores.
