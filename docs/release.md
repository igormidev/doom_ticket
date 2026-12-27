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

1. Confirme em **Xcode → Settings → Accounts** se a equipe selecionada corresponde ao registro do app no App Store Connect e se existe uma identidade válida de desenvolvimento com chave privada. O login do navegador e o do Xcode são independentes.
2. Para testar em aparelho registrado, selecione o dispositivo no esquema Phone e confira os perfis de desenvolvimento dos seis alvos em **Signing & Capabilities**.
3. Para o TestFlight, o titular da conta deve [solicitar a permissão de distribuição de Family Controls](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement) para o aplicativo e para cada extensão que a utiliza. O [formulário da Apple](https://developer.apple.com/contact/request/family-controls-distribution) solicita a finalidade do app e a confirmação dos termos. O modo de autorização do Doom Ticket é individual, para o próprio usuário gerenciar o tempo de tela.
4. Com a aprovação, confira a permissão de distribuição em cada identificador e atualize os perfis. Incremente `CURRENT_PROJECT_VERSION` em `project.yml` para cada novo upload e execute `xcodegen generate`.

```sh
xcodebuild -project DoomTicket.xcodeproj -scheme Phone -configuration Release \
  -destination 'generic/platform=iOS' -allowProvisioningUpdates \
  -archivePath "$PWD/build/DoomTicket.xcarchive" archive
```

No Organizer, valide o arquivo, confira time e identificadores e escolha **Distribute App → App Store Connect**. Após o processamento, verifique o build no TestFlight e instale no aparelho de teste. Uma compilação com `CODE_SIGNING_ALLOWED=NO` só verifica a compilação e o empacotamento.

## Roteiro no aparelho

Use uma conta de teste, dados sem informações pessoais e um aplicativo que possa ficar bloqueado durante a verificação. Registre versão do iOS, build e horário de cada tentativa. Evite incluir UUIDs de integração, dados de localização ou credenciais nas capturas.

- [ ] Criar conta no Mac e entrar no iPhone. Repetir no sentido inverso. Sair em um dispositivo, confirmar que o outro continua conectado e confirmar separação entre duas contas.
- [ ] Em português e em inglês, avaliar as setas com a narração, repetir e silenciar. Negar e conceder Tempo de Uso. Revogar o acesso nos Ajustes e voltar ao app.
- [ ] Confirmar que a seleção vazia e falhas ao iniciar o monitor preservam o bilhete. Abrir um app bloqueado sem saldo, selecionar um bilhete com saldo, cancelar, rasgar e confirmar a baixa no outro dispositivo.
- [ ] Conferir a tela de bloqueio e, em hardware compatível, a Dynamic Island. Alternar entre apps, bloquear e desbloquear a tela, sair do Doom Ticket e medir o retorno da proteção em 5, 10, 15 e 30 minutos e em uma duração personalizada curta.
- [ ] Verificar se um logout durante a contagem reaplica o bloqueio. Reentrar e conferir o prazo restante. Verificar a persistência das seleções e a separação dos contadores por conta.
- [ ] Usar a câmera do aparelho e verificar compressão, envio, erro de rede, fila e remoção da imagem após decisão. Conferir aprovação, recusa fundamentada e nova tentativa depois de falha da CLI no Mac.
- [ ] Conferir localização precisa desligada e ligada, check-in, permanência em segundo plano, saída automática e parada manual. Verificar se não houve duplicação de crédito.
- [ ] Acumular uso nos dois dispositivos e comparar as contagens de hoje e ontem após atualizar duas vezes. Conferir relatórios com e sem permissão, limites diários e edição da recompensa após 24 horas.
- [ ] Excluir a conta temporária e verificar a revogação das sessões e dos UUIDs de automação.
