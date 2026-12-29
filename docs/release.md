# Verificação para distribuição no iPhone

## Assinatura

O app usa o grupo `group.com.igormirandasouza.doomticket`. O time contratado para o app precisa ter o mesmo grupo nos seis perfis e os identificadores explícitos abaixo. Em um fork, substitua o prefixo e o grupo pelos seus.

| Alvo | Identificador | Family Controls |
| --- | --- | --- |
| Phone | `com.igormirandasouza.doomticket` | Sim |
| Monitor | `com.igormirandasouza.doomticket.Monitor` | Sim |
| Shield | `com.igormirandasouza.doomticket.Shield` | Sim |
| Action | `com.igormirandasouza.doomticket.Action` | Sim |
| Report | `com.igormirandasouza.doomticket.Report` | Sim |
| TimerWidget | `com.igormirandasouza.doomticket.Timer` | Não |

1. Confira se a equipe selecionada corresponde ao registro do app no App Store Connect e se existe uma identidade válida de desenvolvimento com chave privada. Para assinatura automática, conecte a conta em **Xcode → Settings → Accounts**. Para assinatura manual, instale os certificados com suas chaves privadas e selecione um perfil específico por alvo.
2. Para testar em aparelho registrado, selecione o dispositivo no esquema Phone e confira os perfis de desenvolvimento dos seis alvos em **Signing & Capabilities**.
3. Para o TestFlight, o titular deve [solicitar a permissão de distribuição de Family Controls](https://developer.apple.com/contact/request/family-controls-distribution) se a equipe ainda não tiver acesso. A [orientação da Apple de abril de 2026](https://developer.apple.com/forums/thread/821964?answerId=885672022#885672022) informa que a aprovação vale para a equipe inteira. O Doom Ticket usa autorização individual para o próprio usuário gerenciar o tempo de tela.
4. Confira o [suporte a App Store Connect](https://developer.apple.com/forums/thread/721563) em cada identificador com Family Controls. Ative a capacidade de distribuição nos cinco alvos indicados e gere novamente os perfis afetados. Ao exportar manualmente, use uma identidade Apple Distribution e seis perfis do tipo App Store Connect. Confira o grupo compartilhado e as permissões no app e nas cinco extensões do IPA.
5. Para cada novo build, incremente `CURRENT_PROJECT_VERSION` em `project.yml` e execute `xcodegen generate`. Exemplo com assinatura automática

```sh
xcodebuild -project DoomTicket.xcodeproj -scheme Phone -configuration Release \
  -destination 'generic/platform=iOS' -allowProvisioningUpdates \
  -archivePath "$PWD/build/DoomTicket.xcarchive" archive
```

No Organizer, valide o arquivo, confira time e identificadores e escolha **Distribute App → App Store Connect**. Após o processamento, verifique o build no TestFlight e instale no aparelho de teste. Uma compilação com `CODE_SIGNING_ALLOWED=NO` só verifica a compilação e o empacotamento.

## Roteiro no aparelho

Os itens marcados correspondem aos [resultados da versão 1.0](verification.md). Para repetir o roteiro, use uma conta de teste, dados sem informações pessoais e um aplicativo que possa ficar bloqueado durante a verificação. Registre versão do iOS, build e horário de cada tentativa. Evite incluir UUIDs de integração, dados de localização ou credenciais nas capturas.

- [x] Criar conta no Mac e entrar no iPhone. Repetir no sentido inverso. Sair em um dispositivo e confirmar que o outro continua conectado.
- [x] Atualizar o app pelo TestFlight e conferir a sessão anterior.
- [x] Conferir o resumo na primeira abertura do dia, o mesmo saldo de Tempo bônus no Mac e no iPhone e a indicação de uso mínimo. Atualizar a lista de hábitos e verificar que o crédito não duplica.
- [x] Abrir o seletor de ícones em um hábito por foto, buscar “academia”, selecionar um halter e fechar o rascunho sem salvar.
- [x] Em português e em inglês, conferir a narração e as setas da primeira etapa, repetir e silenciar. Recusar o acesso e verificar o aviso de recuperação.
- [x] Mostrar e ocultar a senha durante a digitação. Conferir a troca de conta e o isolamento das seleções do Tempo de Uso.
- [x] Com o Tempo de Uso autorizado, conferir a escolha de apps e a demonstração do bilhete nos dois idiomas. Rever o guia e abrir a carteira.
- [ ] Conceder o Tempo de Uso, revogar o acesso nos Ajustes e voltar ao app.
- [x] Confirmar que a seleção vazia preserva o bilhete. Abrir um app bloqueado sem saldo e usar o botão para voltar à carteira. Em conta com saldo, selecionar um bilhete, cancelar, rasgar e confirmar a baixa em uma segunda sessão.
- [x] Verificar que um bilhete de 45 segundos libera o app escolhido e que o bloqueio retorna com o Doom Ticket em segundo plano.
- [x] Conferir no histórico do iPhone o relatório de uso do app liberado e o débito único. Agendar e cancelar uma mudança de recompensa.
- [ ] Induzir uma falha ao iniciar o monitor e confirmar que o bilhete é preservado.
- [x] Conferir na Dynamic Island a contagem compacta e expandida, trocar de app e medir o retorno do bloqueio após um bilhete de 75 segundos.
- [x] Conferir no iPhone os cinco bilhetes por conclusão, o seletor personalizado, as marcas de 0 a 10 e o diálogo ao tocar na quantidade.
- [ ] Conferir a tela bloqueada, desbloquear o aparelho, sair do Doom Ticket e medir o retorno da proteção em 3, 5, 10, 15 e 30 minutos.
- [ ] Verificar se um logout durante a contagem reaplica o bloqueio. Reentrar e conferir o prazo restante. Verificar a persistência das seleções e a separação dos contadores por conta.
- [ ] Usar a câmera do aparelho e verificar compressão, envio, erro de rede, fila e remoção da imagem após decisão. Conferir aprovação, recusa fundamentada e nova tentativa depois de falha da CLI no Mac.
- [ ] Conferir localização precisa desligada e ligada, check-in, permanência em segundo plano, saída automática e parada manual. Verificar se não houve duplicação de crédito.
- [ ] Acumular uso nos dois dispositivos e comparar as contagens de hoje e ontem após atualizar duas vezes. Conferir relatórios com e sem permissão, limites diários, exclusão confirmada, redução imediata e aumento da taxa após 24 horas.
- [x] Excluir a conta temporária e verificar a revogação das sessões. Conferir no servidor que os UUIDs da lista e dos dois tipos de tarefa deixam de funcionar.
