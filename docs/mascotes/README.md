# Seis mascotes para o Doom Ticket

![Picote destaca o canhoto, Trinco abre e Breu flutua. Lume bate as asas, Pausa junta as barras e Vira dá meia-volta.](movimentos.gif)

Minha escolha é o **Picote**. Ele tem a cor e os recortes do bilhete do ícone. O canhoto funciona como uma orelha. Dá para perceber que ele ouviu alguma coisa só de levantar um pouquinho essa ponta.

## Um gesto para cada personagem

| SVG animado | Quando apareceria | Ação |
| --- | --- | --- |
| [Picote](svg/picote.svg) | Ao rasgar um bilhete | Olha para o pontilhado e dá um pulo quando o canhoto se solta. |
| [Trinco](svg/trinco.svg) | Ao liberar o acesso | A haste do cadeado salta e ele pisca um olho. |
| [Breu](svg/breu.svg) | Na fila de análise | O fantasma de papel flutua e espia a fila. |
| [Lume](svg/lume.svg) | Ao receber um bilhete | A mariposa atraída pela luz da tela abre as asas em forma de bilhete e pousa na carteira. |
| [Pausa](svg/pausa.svg) | Quando o tempo acaba | Uma barra cutuca a outra e as duas ficam em posição de pausa. |
| [Vira](svg/vira.svg) | Ao começar um novo dia | Os olhos caem como areia. A ampulheta vira e eles voltam ao lugar. |

## Como eu animaria o Picote no app

- **Ao ganhar tempo**, o canhoto se levanta antes do salto, como se ele tivesse ouvido o crédito cair.
- **Ao rasgar**, os olhos seguem o dedo ou o ponteiro. Se a pessoa soltar cedo, ele volta a olhar para a frente. O canhoto só voa depois da confirmação do uso, junto com o movimento que o bilhete já faz. A área do gesto continua livre.
- **No resumo de tempo bônus**, os três furos acendem em lilás, um de cada vez, acompanhando a contagem do saldo.
- **Em dia de descanso**, ele recolhe os pés e fecha os olhos. O descanso faz parte da rotina.

Os movimentos se repetem a cada quatro segundos para facilitar a comparação. No produto, eu usaria uma reação curta por acontecimento. O usuário poderia continuar sem aguardar o fim da animação.

## Arquivos

Os estudos de [pixel art](pixel.png) e [formas arredondadas](curvas.png) foram gerados com o imagegen integrado. Os [prompts](prompts.md) registram as duas direções. Os seis SVGs foram desenhados em uma grade de 32 × 32 com uma cor por personagem, olhos vazados e fundo transparente. Cada arquivo abre sozinho no navegador. As partes móveis têm identificadores próprios. Com a preferência de reduzir movimento ativada, o SVG mostra a pose de repouso.

O GIF é uma prévia dos SVGs. Estes estudos são independentes das telas do app.
