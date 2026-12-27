# Verificação da versão 1.0, build 1

Relatório de 27 de dezembro de 2026. O [roteiro de distribuição](release.md) lista os casos que precisam de validação em aparelho físico.

| Ambiente | Resultado observado |
| --- | --- |
| Mac, versão Release local | Assinatura ad hoc verificada. Cadastro em português, entrada no guia de Acessibilidade e saída da sessão pelo app instalado. |
| iPhone 18 Pro, simulador iOS 27 | A conta criada pelo app do Mac entrou com e-mail e senha no app Phone e chegou ao guia do Tempo de Uso. A troca de conta funcionou antes de conceder a permissão. Um teste separado criou a conta no iPhone. |
| Carteira no simulador | Em alvo isolado, com o servidor real, cancelar preservou o bilhete. Rasgar iniciou uma única contagem no iPhone. O teste abriu as abas, agendou e cancelou uma mudança de recompensa, criou uma tarefa de API e saiu da conta. O alvo de teste substitui as operações de bloqueio do sistema. |
| Extensões do iPhone | Compilação Release para dispositivo sem assinatura. O pacote contém cinco extensões, seis manifestos de privacidade, seis capturas de orientação e seis narrações. O calendário calculou os prazos de bilhetes no simulador. |
| Serviço Dart | Análise estática sem problemas e 11 testes com PostgreSQL aprovados. A verificação HTTP no Serverpod Cloud fez 54 requisições e confirmou a revogação das credenciais após excluir a conta descartável. |
| Revisão com Codex | A fila recebeu duas [fotos sintéticas](fixtures.md) por uma sessão HTTP que simulou o iPhone. A CLI do Mac aprovou a mesa organizada, gerou um bilhete de 300 segundos e recusou a mesa bagunçada com justificativa. |
| Mac, testes de componentes | Testes de limites, calendário, isolamento de contas, retomada dos contadores, amostragem de vídeo e compressão de imagens passaram com dados sintéticos. |
| Helium | Seis grupos de testes em perfil descartável cobriram domínio e subdomínios, página de bilhetes, expiração em aba aberta, reinício, ausência do app e preservação de formulários. |

## Limites da verificação

O Xcode não tinha conta de desenvolvedor conectada ou perfis de provisionamento. Não houve envio ao TestFlight nem instalação em iPhone físico. Faltam validar no aparelho a autorização do Tempo de Uso, o bloqueio efetivo, os callbacks de expiração, o relatório de uso, a Dynamic Island e o GPS em campo. As telas do guia foram capturadas no simulador.

O app do Mac ficou na etapa de permissão de Acessibilidade durante o teste da conta. Não houve alteração das permissões do sistema nem instalação da extensão no perfil pessoal. A câmera real e a execução do Claude Code não foram verificadas. Os testes do leitor de status da CLI incluíram respostas simuladas do Claude Code e o login real do Codex com ChatGPT.
