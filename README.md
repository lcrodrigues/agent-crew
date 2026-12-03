# Agent Crew

Mostra, no canto inferior direito da tela do Mac, um personagem para cada agente do Claude Code trabalhando num projeto. O ícone do projeto vai no peito (ou a inicial, se não houver ícone).

## Instalar

Precisa de um Mac (de preferência com chip Apple), das ferramentas do Xcode (`xcode-select --install`) e do Claude Code, no app desktop ou no terminal. Nada mais do setup de quem usa (SDD, conectores, Jira) é necessário.

```bash
git clone https://github.com/lcrodrigues/agent-crew.git
cd agent-crew
./install.sh
```

O `install.sh` compila, instala `~/Applications/Agent Crew.app` (abre no login), cria `~/.agent-crew/config.json` e adiciona os hooks ao `~/.claude/settings.json`, sem mexer nos hooks que já existem (guarda um backup em `settings.json.bak-agent-crew`). Rodar de novo atualiza o app e não duplica nada. Os bonecos aparecem a partir da próxima mensagem mandada ao Claude Code.

Para remover: `./uninstall.sh` (mantém ícones e configuração) ou `./uninstall.sh --purge` (apaga `~/.agent-crew` também).

## O que é um projeto

O `install.sh` procura na pasta pessoal as pastas que guardam vários projetos (repositórios git, ou pastas de cliente com repositórios dentro) e as adiciona à configuração, mostrando no fim o que encontrou, por exemplo `~/work/clientes: 12 projetos`. Rodar de novo só acrescenta pastas novas; o que você editou à mão continua lá. A detecção também roda sozinha com `python3 tools/detect-roots.py`.

A regra fica em `~/.agent-crew/config.json`:

```json
{
  "roots": ["~/Projects", "~/code", "~/dev", "~/Developer", "~/src", "~/repos"],
  "gitFallback": true
}
```

- Dentro de uma pasta de `roots`, o projeto é a primeira pasta abaixo dela: tudo em `~/Projects/Acme/...` é "Acme", inclusive worktrees guardados ali dentro.
- Fora delas, com `gitFallback`, o projeto é o nome do repositório git. Num worktree guardado em outro lugar, vale o nome do repositório principal.
- Sessões fora de qualquer projeto (por exemplo, abertas na própria pasta-raiz) não mostram boneco.

## Ícones e cores

Na primeira vez que um projeto aparece, o app procura o ícone dele no repositório: o AppIcon do iOS, o `ic_launcher` do Android, o `icon.png` do Expo, depois favicon e logo. Ele guarda uma cópia em `~/.agent-crew/icons/<Projeto>.png`. Para trocar, é só colocar outro PNG com o mesmo nome; o app nunca sobrescreve um ícone que já está lá. Se não achar nenhum, ele não procura de novo (para tentar outra vez, apague `~/.agent-crew/icons/.searched/<Projeto>`).

## Como funciona

- `Sources/hook`: `crew-hook`, chamado pelos hooks do Claude Code (`~/.claude/settings.json`). Grava um arquivo por sessão em `~/.agent-crew/sessions` quando o turno começa e apaga quando o turno termina.
- `Sources/app`: o app da barra de menus (⚒). Lê esses arquivos duas vezes por segundo e desenha os personagens numa janela transparente.

O menu ⚒ tem "Estilo dos bonecos": pixel art (padrão) ou vetorial. O estilo vale também para o escritório, que tem as duas versões com a mesma planta (`Sources/app/Office.swift` e `Sources/app/OfficeVector.swift`). Os vetoriais têm traço liso, contorno escuro, cara fechada e animação a 24 quadros por segundo; o código deles está em `Sources/app/VectorCast.swift` e `Sources/app/VectorTest.swift`.

O menu ⚒ tem também "Edição": Escritório (padrão) ou Casino Edition. No cassino, os bonecos viram seis jogadores (senhora e vovô nos caça-níqueis, magnata na roleta, herdeira no blackjack, texano nos dados e jogador de pôquer), e a janela vira um salão com letreiro em neon, lustres, carpete, bar, caixa e os jogos parados nos lugares vazios. Funciona nos dois estilos; o código está em `Sources/app/Casino.swift` e `Sources/app/CasinoHall.swift`. A terceira edição, "Cytryn only", mostra todo agente como o Cytryn de patinete, e a janela vira uma rua da cidade com prédios e calçada, onde cada Cytryn anda devagar para um lado, vira e volta, e para quando espera resposta; arrastado, ele continua o vaivém a partir de onde foi solto (`Sources/app/Scooter.swift` e `Sources/app/Street.swift`).

O personagem (robô, mago, ferreiro, cozinheiro, idoso no caça-níquel, Penélope no tear, pintor, mineiro, Cytryn de patinete) é sorteado a cada turno. A cor da camisa é o fundo do ícone do projeto; sem ícone, vem de `~/.agent-crew/colors.json`. Enquanto o agente espera uma resposta ou permissão, ou quando o turno termina com uma pergunta (na caixa de próximo passo ou nas últimas linhas da mensagem), o boneco para de trabalhar e mostra um balão "?".

O menu ⚒ tem "Mostrar numa janela": com a opção marcada, os bonecos ficam dentro de uma janela comum e só andam ali dentro; fechar a janela desmarca a opção.

A janela é um escritório em pixel art visto um pouco de cima, com uma parede alta no fundo e bancadas de trabalho em pé (compridas de cima para baixo), espalhadas e sem dono: só as necessárias, no mínimo 6. Cada agente que começa a trabalhar ocupa uma bancada livre e fica nela enquanto a sessão existir. Na parede ficam o logo da Singular, janelas, um quadro branco e um relógio com a hora certa; móveis de escritório encostados nela com espaços irregulares (arquivos, cantinho do café, estante, impressora, cabideiro, plantas) e, nos espaços livres do chão, um cantinho com sofá e tapete, caixas, abajur e lixeiras. As bancadas têm itens de escritório. O boneco, menor que no modo solto, fica de pé do lado esquerdo da bancada, com o cenário dele apoiado no tampo; o projeto se reconhece pela camisa. Arrastado, ele fica onde você deixou até o próximo turno. Em janela grande ou tela cheia, o escritório dá zoom para preencher o espaço.

Passar o mouse mostra projeto, branch, tempo e atividade. Clicar abre a sessão no Claude desktop (`claude://code/continue?session=local_…`) ou traz o terminal dela para a frente.

Sessões interrompidas com Esc não disparam o hook `Stop`: o boneco some no próximo turno, quando o processo morre, ou após 20 minutos sem atividade.

## Atualizar só o app

```bash
./build.sh --login
```

Recompila e reinstala `~/Applications/Agent Crew.app`, `~/.agent-crew/bin/crew-hook` e o LaunchAgent `co.singularapps.agent-crew`, sem mexer nos hooks nem na configuração.

## Testar o desenho

```bash
./build/agent-crew --render /tmp/crew.png 3          # pixel art
./build/agent-crew --render-cast /tmp/cast.png 0.5    # os oito vetoriais
./build/agent-crew --render-casino /tmp/casino.png 0.5  # os jogadores de cassino nos dois estilos
./build/agent-crew --render-scooter /tmp/cytryn.png 0.3 # o Cytryn de patinete
./build/agent-crew --find-icon ~/Projects/Globex       # testa a busca de ícone numa pasta
```
