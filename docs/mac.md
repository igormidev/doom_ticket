# Doom Ticket no Mac

<img src="screens/mac-guide.png" width="600" alt="Prévia da orientação narrada com a chave do Doom Ticket nos Ajustes de Acessibilidade">

## Janela e navegação

O app abre na área útil da tela. Arraste uma borda para redimensionar a janela. Um clique duplo no título da página alterna o tamanho. Em **Ajustes → Navegação**, escolha **Barra lateral** ou **Abas no topo**. O Mac lembra a escolha. Em janelas estreitas, a barra superior usa apenas os símbolos.

## Hábitos e bilhetes

Amplie a janela para ver mais colunas nas grades de Hábitos e [Bilhetes](screens/mac-wallet-24.png). O histórico de sete dias aparece depois do primeiro registro. Clique no hábito e escolha um dia para consultar até 30 dias de atividade. Pressione Esc para voltar à grade. Em **Editar hábito**, defina a meta diária em registros ou tempo de prática. Quando atingir a meta, abra **Metas batidas** para continuar registrando até o limite. Abaixo do pontilhado de cada hábito ficam o tipo de registro e a recompensa.

## Tarefas em análise

Crie a tarefa com descrição, critério de validação e recompensa. Para concluir pelo Mac, envie texto, imagem ou ambos. Se ganhar por minuto, informe o tempo e comprove a duração no texto ou na imagem. O Mac também analisa provas enviadas pelo iPhone quando o aplicativo está aberto e a IA está conectada. Abra **Fila** para consultar a decisão e o motivo de uma recusa. O bilhete só entra na carteira após a aprovação. Veja as [regras da agenda](planner.md).

## Fila de análises

Na aba **Fila**, clique em uma imagem para ampliá-la. Use **Rodar todos** para processar as pendências em ordem de chegada. Para um lote menor, clique em **Selecionar**, marque os itens e use **Rodar seleção**. As fotos marcadas ficam com borda dourada. É possível selecionar em mais de uma página.

<img src="screens/mac-queue-28.png" width="760" alt="Dois itens selecionados em uma fila de teste com fotos simuladas e histórico à direita">

Cada resultado gera um aviso. O histórico mostra os mais recentes no topo e fica abaixo da grade em janelas estreitas. Use **Tentar de novo** após corrigir um erro técnico. A aprovação e a recusa descartam a foto. A configuração do provedor continua em **Ajustes**.

Um [agente conectado](planner.md#fila-de-provas) também pode consultar a fila, analisar fotos de hábitos e provas de tarefas e registrar uma decisão. O Mac pode assumir uma pendência enquanto o agente examina a prova. Uma aprovação só libera a recompensa uma vez. Vídeos continuam no Mac.

Para agendar a consulta, use uma conversa que consiga executar `reviews_list` pelo MCP instalado. Confirme a primeira execução no próprio agendador. Uma conversa remota pode não ter acesso ao mesmo Mac. Nunca cole a chave do agente no pedido.

## Configuração

1. Instale o Doom Ticket em Aplicativos, abra o app e entre na conta.
2. O app verifica a Acessibilidade ao abrir e ao voltar ao primeiro plano. Se o macOS confirmar o acesso, você entra direto na carteira. Se o guia aparecer, a chave ilustrada é apenas um exemplo. Use **Abrir Ajustes** e ative o Doom Ticket em **Privacidade e Segurança → Acessibilidade**. Se ele não estiver na lista, clique em **+** e selecione o app em Aplicativos. O guia fecha quando o macOS confirma o acesso.
3. Em **Ajustes → Bloquear neste Mac**, digite um domínio, como `youtube.com`, ou cole uma URL. Com o [Guard](#doom-ticket-guard), o Helium verifica o domínio e seus subdomínios. O YouTube Music tem uma exceção explícita. O app descarta o caminho e os parâmetros da URL. Para bloquear aplicativos, selecione os arquivos `.app`.
4. Se quiser abrir o Doom Ticket ao iniciar a sessão, ative essa opção. O [macOS gerencia o item de início](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp).
5. Confira a lista antes de ativar **Proteger esta lista por 24 horas**. A confirmação suspende alterações da lista pelo app. Os bilhetes continuam disponíveis. O contador avança durante o repouso. A data de fim fica nas preferências deste usuário do Mac e continua valendo depois de reiniciar ou sair da conta.

A narração em português e inglês fica no Mac. Você pode pausar, silenciar ou repetir o áudio. **Ajuda e privacidade** explica como adicionar o app à lista e quais dados são sincronizados. O menu de conta permite trocar de usuário antes de conceder o acesso.

Para conectar o [MCP do Doom Ticket](../README.md#instalação-no-codex), abra **Conta** no guia de permissões ou **Ajustes → Integração → Agente pessoal · MCP** no app. **Conectar MCP neste Mac** liga o agente à conta atual. A conexão funciona sem conceder Acessibilidade ao Doom Ticket. O acesso do MCP continua após sair. Para revogá-lo, use **Trocar chave** nos Ajustes.

A lista de bloqueios pertence ao dispositivo. As tarefas, os hábitos, os bilhetes e os registros enviados ao servidor pertencem à conta. Apagar a conta ou sair dela preserva as restrições locais.

## A chave está ligada e o guia continua aberto

Uma chave ligada pode estar associada a outro executável. Isso acontece, por exemplo, quando a autorização foi concedida a uma compilação ad hoc e depois você instalou uma versão assinada. O app verifica o acesso da cópia em execução antes de mostrar o guia, tocar a narração ou abrir os Ajustes. Se o macOS continuar negando acesso, confira a cópia e renove apenas a entrada do Doom Ticket.

1. Clique em **A chave já está ligada?** e confira o caminho. **Mostrar no Finder** revela a cópia em execução. Se abriu um backup, encerre-o com ⌘Q e abra `/Applications/Doom Ticket.app`.
2. Em **Privacidade e Segurança → Acessibilidade**, selecione a linha **Doom Ticket** e clique em **−**. Isso remove a permissão antiga e preserva o app e seus dados.
3. Clique em **+**, selecione o Doom Ticket em Aplicativos e ative a chave. Volte ao app. Se o macOS pedir, encerre e abra o app de novo.

## Atualizações locais no Mac

Use **Doom Ticket Debug** para testes locais. Ele usa assinatura ad hoc, identificador separado e outra entrada no Chaves. Para a versão de uso diário, mantenha o identificador, a equipe e a identidade de assinatura Apple Development da instalação anterior.

Encerre o app com ⌘Q antes de atualizar. O [instalador](../scripts/install-mac.sh) confere a assinatura e exige que cada cópia satisfaça o requisito de assinatura da outra. Se a validação falhar, ele preserva a instalação atual. Antes de substituir uma versão compatível, salva um ZIP em `build/`. O script não altera as permissões do macOS.

Para assinar uma compilação local, defina `IDENTITY_SHA1` com a impressão digital da identidade Apple Development instalada e `DEVELOPMENT_TEAM` com o identificador da equipe correspondente. Execute na raiz do projeto.

```sh
xcodebuild -project DoomTicket.xcodeproj -scheme Desktop -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build/mac CODE_SIGN_IDENTITY="$IDENTITY_SHA1" \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" CODE_SIGN_STYLE=Manual build
scripts/install-mac.sh "build/mac/Build/Products/Release/Doom Ticket.app"
```

## Doom Ticket Guard

O Guard funciona em dois processos independentes do Doom Ticket. O serviço de rede aplica as regras no Mac inteiro, inclusive para outros usuários. O agente de sessão troca as abas bloqueadas do Helium pela carteira local. Dispensa extensão, modo de desenvolvedor, proxy e certificado de interceptação HTTPS.

### Usar um bilhete no Helium

1. Na aba bloqueada, clique em um bilhete. Ele aparece ampliado no centro da página. Para trocar a escolha sem gastar, clique em **Voltar** ou pressione Esc.
2. Clique em **Rasgar**. O Guard consulta o saldo e solicita o uso do bilhete ao Serverpod. Após a confirmação, o bilhete se rasga automaticamente. A aba que você usou volta à página inicial do site se estiver visível. As demais abas bloqueadas mostram o tempo restante e oferecem **Visitar site**.
3. Quando o tempo acabar, a carteira volta a aparecer. Para continuar, escolha outro bilhete. O **Tempo bônus** fica disponível a partir de 1 minuto.

Na aba **Bilhetes** do app do Mac, selecione o cartão e clique em **Rasgar** da mesma forma. No iPhone, aguarde o bilhete girar e deslize da esquerda para a direita pelo pontilhado.

<p>
  <img src="screens/guard-wallet-31.png" width="49%" alt="Carteira de teste com os cinco metais e o tempo bônus">
  <img src="screens/guard-tear-31.png" width="49%" alt="Bilhete de bronze de cinco minutos em destaque com Voltar e Rasgar">
</p>

Capturas da página local com domínio e bilhetes de teste.

### Tempo na barra de menus

Enquanto um bilhete estiver ativo no Mac, o agente do Guard mostra o tempo restante na barra de menus, mesmo com o aplicativo fechado. O contador mostra `3:20` para três minutos e vinte segundos e apenas `9` quando faltam nove segundos. Ele desaparece ao vencer. Sem o agente, o próprio app mantém o contador enquanto estiver em execução, inclusive com a janela minimizada.

A cor acompanha a duração mais próxima. No empate, vale a maior. Assim, `7:30` ainda aparece em prata e `7:29` já aparece em bronze. O vermelho sinaliza a reta final.

| Tempo restante | Cor do contador |
| --- | --- |
| A partir de 22 min 30 s | Azul |
| De 12 min 30 s a 22 min 29 s | Ouro |
| De 7 min 30 s a 12 min 29 s | Prata |
| De 4 min a 7 min 29 s | Bronze |
| Menos de 4 min | Vermelho |

<p>
  <img src="screens/menu-1800-31.png" height="24" alt="Azul aos 30 minutos">
  <img src="screens/menu-900-31.png" height="24" alt="Ouro aos 15 minutos">
  <img src="screens/menu-450-31.png" height="24" alt="Prata aos 7 minutos e 30 segundos">
  <img src="screens/menu-449-31.png" height="24" alt="Bronze aos 7 minutos e 29 segundos">
  <img src="screens/menu-9-31.png" height="24" alt="Vermelho aos 9 segundos">
</p>

### Instalação e atualização

1. Instale a versão Release assinada do [aplicativo](#atualizações-locais-no-mac). Salve trabalhos abertos nas abas que pretende restringir. Uma navegação pode descartar formulários.
2. No Terminal, na raiz deste projeto, execute os comandos abaixo como o usuário do Mac que deve controlar as regras. Use a mesma equipe de assinatura do aplicativo. O instalador pede autorização administrativa.
3. Abra o Doom Ticket e o Helium. Entre na conta do Doom Ticket e sincronize o saldo. Em **Ajustes → Bloquear neste Mac**, adicione os sites, clique em **Conectar Helium** se a opção aparecer e permita a Automação pelo Doom Ticket Guard. O estado **Helium conectado** confirma a comunicação com o navegador. Para rever a autorização, abra **Ajustes do Sistema → Privacidade e Segurança → Automação**.
4. Se usava a extensão antiga, remova-a do navegador para evitar que ela aplique uma segunda lista. O Guard não lê a pasta da extensão.

```sh
CODE_SIGN_IDENTITY="$IDENTITY_SHA1" scripts/build-guard.sh
scripts/install-guard.sh
```

Ao atualizar para o build 32, atualize **o app e o Guard**. Na primeira sincronização, o app conecta a conta ao agente na sessão deste usuário do macOS. O agente guarda a credencial no Keychain local e pode consultar a API mesmo que você encerre o app com ⌘Q ou mova apenas o aplicativo para a lixeira. É preciso ter conexão com o servidor para liberar um novo bilhete. Se sair da conta ou a sessão expirar, reinstale o app se necessário, entre de novo e sincronize a carteira.

Para usar apenas o bloqueio de rede, execute `scripts/install-guard.sh --network-only`. Nesse modo o navegador pode mostrar seu próprio erro de conexão. O agente é necessário para mostrar a carteira na aba, interromper abas abertas e manter o contador depois de sair do app.

### YouTube sem bloquear o Music

Cadastre **youtube.com** uma vez. A regra inclui links curtos de `youtu.be`, incorporações em `youtube-nocookie.com` e versões como `www.youtube.com` e `m.youtube.com`. O domínio `music.youtube.com` e os seus subdomínios têm prioridade sobre a regra geral. O app também os exclui do tempo atribuído ao destino YouTube. Um bilhete já iniciado continua vencendo pelo relógio. Endereços de distribuição compartilhada, como `googlevideo.com`, seguem livres. Se bloquear o próprio aplicativo Helium, a restrição ao aplicativo também impede o uso do Music.

### Funcionamento e limites

O [SelfControl](https://github.com/SelfControlApp/selfcontrol/blob/master/Daemon/SCDaemonBlockMethods.m) inspirou a separação entre serviço e interface. O [Cold Turkey](https://getcoldturkey.com/support/user-guide/) inspirou o compromisso com uma lista protegida. O Guard usa regras de nomes exatos no arquivo `/private/etc/hosts`. Inclui o nome cadastrado e as variantes comuns `www`, `m` e `mobile`. O agente do Helium também compara sufixos com fronteira de domínio e confere o identificador da aba antes de navegar.

- Com a carteira visível e sem tempo ativo, o agente consulta o saldo periodicamente. Ao clicar em **Rasgar**, ele verifica o saldo de novo antes de pedir o resgate. Se a seleção estiver desatualizada, confira o saldo e escolha novamente.
- O prazo é absoluto, com contagem monotônica durante a execução. Ao vencer, o serviço restaura as regras mesmo com a interface fechada. O agente verifica também abas em segundo plano. O tempo de reação depende da carga do Mac, do navegador e de permissões. Um domínio disponível em cache pode exibir conteúdo antes da troca de aba.
- Para medir uso e pausar aplicativos do Mac, mantenha o Doom Ticket aberto com Acessibilidade.
- As regras do arquivo `hosts` não encerram conexões abertas nem cobrem todos os subdomínios, caches, proxies ou resolvedores próprios. Uma incorporação ou um vídeo já carregado em outro navegador pode continuar. A proteção também não impede alterações deliberadas por um administrador.
- O serviço de sistema e o agente ficam em `/Library/Application Support/Doom Ticket Guard`. A comunicação por XPC verifica a assinatura e o usuário. A credencial passa do app para o agente. O serviço de rede e o navegador não a recebem.
- O agente verifica as abas do Helium localmente. Ao usar um bilhete, envia à API o domínio configurado e o identificador do bilhete. O caminho e os parâmetros da URL ficam fora do pedido. A página em `127.0.0.1` usa um endereço temporário por domínio e só pede o resgate após o clique em **Rasgar**.

### Desinstalação e recuperação

Para parar os dois processos, remover os registros de início e apagar somente as linhas de rede marcadas pelo Guard, execute na raiz do projeto, como o usuário que instalou o serviço.

```sh
scripts/install-guard.sh --uninstall
```

A desinstalação do Guard remove a sessão local do agente e preserva os demais registros de rede, as preferências do app e o progresso da conta. Se o navegador estiver com erro em cache, recarregue a aba.

## Tempo de uso e privacidade

O SDK marca [DeviceActivityCenter](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter) como indisponível em macOS nativo. O cliente Mac acompanha o [aplicativo em primeiro plano](https://developer.apple.com/documentation/appkit/nsworkspace/frontmostapplication) enquanto o Doom Ticket está aberto. Ele mede intervalos entre amostras consecutivas, desconsidera pausas maiores que três segundos, relógio regressivo e períodos após 90 segundos sem interação. Leitura passiva e vídeos longos podem ficar subestimados.

A contagem diária considera o fuso da conta e separa os intervalos na meia-noite. O cliente sincroniza os totais pendentes de hoje e ontem por tarefa. Um registro já confirmado só volta a ser enviado se o total aumentar. Não há reconstrução de períodos com o app encerrado. Durante um bilhete, a análise por destino envia segundos acumulados dos apps e domínios escolhidos. Um domínio correspondente tem prioridade sobre o identificador do próprio navegador para evitar duplicação.

A câmera é pedida ao abrir um hábito com comprovação visual. Revise a foto antes de enviá-la. O servidor a remove após uma decisão da IA. Para vídeo no Mac, o app mantém até 12 amostras JPEG ordenadas em memória e inicia a revisão ao parar. O provedor recebe imagens e o critério do hábito. A CLI pode usar arquivos temporários durante a análise. Não há gravação de áudio nem arquivo de filme.

## Verificação local

Execute os testes Swift a partir da raiz do repositório em um Mac com Xcode.

```sh
Apple/Mac/Tests/run.sh
Apple/Guard/Tests/run.sh
DOOM_TICKET_TEST_MENU=1 DOOM_TICKET_TEST_HOVER=1 Apple/Mac/Tests/run.sh
Apple/Mac/Tests/capture.sh
DOOM_TICKET_TEST_HOVER=1 Tests/ReviewQueue/run.sh
Tests/ReviewQueue/run.sh --cloud
```

Com espaço disponível na barra de menus, `DOOM_TICKET_TEST_MENU=1` confere os dígitos e as cores do contador em modo claro e escuro e verifica a remoção ao vencer. O teste da janela verifica a área útil na abertura, o tamanho após trocar de aba e o duplo clique para maximizar e restaurar. O teste de navegação usa preferências temporárias e verifica 270 cliques nas seis abas nos três formatos. A opção `DOOM_TICKET_TEST_HOVER=1` testa também o destaque em uma janela de teste posicionada sob o ponteiro. O script `capture.sh` usa dados sintéticos sem ligar a câmera. O teste da fila roda localmente por padrão. Com `--cloud`, ele usa uma conta descartável no servidor publicado, com anexos sintéticos e decisões simuladas.

Na verificação visual, percorra as seis abas em cada modo sem clicar. A [linha sob o ponteiro](screens/mac-sidebar-hover-23.png) deve clarear por inteiro, mantendo a página selecionada em dourado. Retire o ponteiro e confira se o destaque desaparece. Em cada linha, clique nas margens esquerda e direita, perto do topo e da base. Confira se o título da página corresponde à linha clicada.

A suíte do Guard testa a prioridade do Music, o vencimento sem interface, a persistência, a proteção da lista e mensagens XPC. Usa arquivos temporários e respostas simuladas de Automação. Para também registrar e gastar um bilhete em conta descartável, use `DOOM_GUARD_CLOUD=1 Apple/Guard/Tests/run.sh`.

Com Node.js e Playwright instalados, confira a carteira com o servidor local real e um perfil temporário sem extensões. O segundo teste abre uma janela descartável, aplica os nomes gerados pelo Guard ao resolvedor daquele processo e acessa a página pública do Music. Para medir também a reprodução, defina `DOOM_TEST_PODCAST` com o ID de um episódio público disponível no Music.

```sh
CHROMIUM_EXECUTABLE='/Applications/Helium.app/Contents/MacOS/Helium' node Apple/Mac/Tests/browser.cjs
node Apple/Guard/Tests/HeliumNetwork.cjs
```

Para conferir a instalação completa no Mac, execute `Apple/Guard/Tests/installed.sh` após instalar a Release e o Guard. Se compilou em outro diretório, passe o caminho do `.app` de origem como argumento. O teste compara os executáveis e a carteira com as cópias instaladas, valida as assinaturas e confere os dois processos do sistema. Ele não altera permissões nem gasta bilhetes.

Encerre só o Doom Ticket com ⌘Q. Na janela já aberta do Helium, acesse o YouTube sem tempo ativo. A própria aba deve navegar para `127.0.0.1` e mostrar **Site bloqueado** com a carteira. A barra de endereço e as outras abas devem continuar acessíveis. Se só aparecer um erro de conexão ou a página offline do YouTube, confira a Automação em **Conectar Helium**. Teste o Music em outra aba. Repita em uma janela privada.

Em uma conta descartável, sincronize um bilhete curto e encerre o aplicativo. Na carteira do Helium, selecione o bilhete e volte sem gastar. Selecione de novo e clique em **Rasgar**. Confira se o app permaneceu fechado, se o contador apareceu na barra de menus e se apenas a aba usada para o resgate voltou ao site. Ao vencer, o contador deve desaparecer, a aba deve voltar à carteira e o Music deve permanecer acessível. Reabra o Helium e confira novamente.
