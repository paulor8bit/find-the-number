# 🎯 Jogo de Adivinhação

Um jogo de terminal em Ruby: descubra o número secreto antes que suas tentativas acabem!

```
╔═╗╔╦╗╦╦  ╦╦╔╗╔╦ ╦╔═╗
╠═╣ ║║║╚╗╔╝║║║║╠═╣║╣
╩ ╩═╩╝╩ ╚╝ ╩╝╚╝╩ ╩╚═╝
```

## Como rodar

```bash
ruby main.rb
```

Requer Ruby 3.0+ e nenhuma gem. Para desativar as cores, use `NO_COLOR=1 ruby main.rb`.

## Recursos

- **Interface colorida** com gradientes, ícones e animação de fogos ao vencer
- **5 dificuldades** — de Fácil (1–10) a Insano (1–1000), cada uma com seu multiplicador de pontos
- **Termômetro**: ❄ Congelando → ☁ Frio → ☀ Morno → ♨ Quente → 🔥 FERVENDO, além de "esquentando/esfriando"
- **Barra de faixa** mostrando onde o número ainda pode estar e onde caíram seus chutes
- **Dicas** (`d`): par/ímpar, múltiplos, soma dos dígitos... cada uma custa 12% dos pontos
- **Pontuação** por eficiência, com bônus de sequência de vitórias e pontos em dobro ao acertar de primeira
- **Hall da Fama**: os 10 melhores resultados ficam salvos em `recordes.json`
- Chutes repetidos, inválidos ou fora da faixa **não gastam tentativas**

## Versão web (celular)

Abra `web/index.html` em qualquer navegador — feita para jogar no celular, com teclado numérico na tela.
Os recordes da versão web ficam salvos no próprio navegador.
