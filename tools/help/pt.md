# Ajuda do Stackvane

O Stackvane fica na barra de menus. Ele lista todos os apps e pacotes do seu Mac com origem, versão e fornecedor, procura atualizações e as instala para você.

## A luz da barra de menus
- **Verde**: tudo está atualizado. **Vermelha**: há atualizações. **Ciano**: atualizando. **Vazada**: verificando, ou ainda não verificado.
- Clique na luz para abrir o painel.

## O painel da barra de menus
- Lista tudo o que tem atualização. Digite para buscar.
- **↑ ↓** selecionam um item, **Return** ou **clique duplo** o atualiza, o **clique direito** mostra mais ações e **⌘F** vai para o campo de busca.
- **Esc** limpa a seleção; pressione de novo para fechar o painel.
- Atualizações iniciadas aqui mostram o progresso no próprio painel, sem abrir a janela principal.

## A janela principal
- A barra lateral filtra por grupo ou origem. Os cartões no topo (atualizações, atualizações grandes etc.) podem ser clicados para mostrar seus itens.
- **⌘F**, **↑ ↓**, **Return**, **clique duplo** e **clique direito** funcionam como no painel. **Esc** limpa a seleção e depois a busca.
- **⌘-clique** ou **⇧-clique** seleciona vários itens; **Return** ou o botão no canto superior direito atualiza apenas esses.
- **{{Can't update}}** lista os itens que o Stackvane não consegue atualizar, com o motivo na coluna **{{Status}}**.
- Clique no título de uma coluna (**{{Name}}**, **{{Source}}**, **{{Version}}** ou **{{Status}}**) para ordenar por ela. Clique de novo para inverter a ordem.
- **{{Export List…}}**, no menu **{{Sort and filter}}**, salva a lista exibida como arquivo CSV para o Numbers ou o Excel.

## Atualizar
- As atualizações rodam dentro do Stackvane, com barra de progresso.
- Quando uma atualização precisa da sua senha, o Stackvane pede numa janela própria. Ela só é salva se você escolher **{{Save in Keychain}}**.
- Alguns apps precisam ser encerrados antes de serem atualizados. O Stackvane pergunta antes.
- Clique com o botão direito num item e escolha **{{Skip Version %@}}** para não ser mais avisado dessa versão.
- Escolha **{{Never Show Updates}}** para ocultar todas as atualizações de um item. Desfaça em {{Settings}} › **{{Skipped Versions}}**.
- Clique com o botão direito em uma atualização e escolha **{{What's New}}** para ver o que mudou antes de atualizar. A opção só aparece quando o Stackvane conhece a página.

## Instalar e remover
- Clique em **+** no topo da janela principal (ou pressione **⌘N**) para abrir **{{Install Software}}** e digite um nome ou cole um endereço do GitHub para instalar com o Homebrew.
- Se o Homebrew não tiver o software, use **{{Look for the author's own tap}}**. A origem é mostrada antes da instalação e somente aquele item é confiado.
- Ative **{{Also search the App Store}}** para incluir resultados da App Store. O texto da busca é então enviado à Apple. Apps gratuitos são instalados aqui; os pagos abrem na App Store. É necessária a ferramenta gratuita mas.
- **{{More from the author of Stackvane}}**, na barra lateral, lista outros apps do autor. Se o Mac não tiver o Homebrew, o Stackvane oferece baixar o instalador oficial.
- Para usar o Terminal, ative **{{Use the “stackvane” command in Terminal}}** em {{Settings}} › {{General}} e digite `stackvane help`.
- Clique no ícone de lixo no fim da linha (ou clique com o botão direito em **{{Uninstall…}}**) para desinstalar. O app aparece junto com os arquivos que deixa; os selecionados vão para o Lixo. O que outros apps podem usar não vem selecionado. Os dados do iCloud e seus documentos não são alterados. Itens do Homebrew ainda usados por outros pacotes não podem ser removidos.
- Cada arquivo mostra por que foi associado ao app. Dados que talvez só existam neste Mac, como mensagens, favoritos ou máquinas virtuais, aparecem na lista, mas não são selecionados. Depois de desinstalar, clique em **{{Put Back}}** na mesma janela ou em **{{Update History}}** para restaurar os arquivos até esvaziar o Lixo. Um app removido pelo Homebrew precisa ser instalado de novo.

## De onde vêm as atualizações
- **Gerenciadores de pacotes**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts e extensões do VS Code. Apps do Setapp, pip, Nix e conda são apenas listados e ficam com as próprias ferramentas.
- **Apps baixados da web**: o canal de atualização do próprio app (Sparkle ou Electron), o servidor do fabricante, receitas da comunidade do OpenUpdater (sincronizadas uma vez por dia), regras do Installomator e dados do Homebrew Cask.
- **Apps feitos por você** na pasta escolhida em {{Settings}} › {{Sources}} › {{Self-made apps folder}}: comparados com a pasta do código-fonte e com as versões publicadas no GitHub, Gitee, Codeberg, GitLab e sites parecidos, e recompilados a partir do código.
- Uma origem sem nada instalado fica desligada e liga sozinha quando algo aparece.

## Ajustes
- **{{Style}}**: nove visuais para as janelas do Stackvane. **{{Native}}** (o padrão) segue o modo claro ou escuro e a cor de destaque do Mac, como o Finder.
- **{{General}}**: idioma, abrir ao iniciar sessão e assistente de permissões.
- **{{Update Checks}}**: frequência, verificar ao abrir, notificações, instalação automática de pequenas atualizações de ferramentas de desenvolvimento (desligada por padrão), dependências do Homebrew e sincronização das receitas da comunidade.
- **{{Sources}}**: desligue uma origem para tirá-la da lista, da contagem de atualizações e da luz.
- **{{Update History}}**: o que foi atualizado e quando.

## Permissões
- O assistente de permissões abre na primeira vez que você inicia o Stackvane. Depois, abra em **{{Settings}} › {{General}} › {{Permissions…}}**.
- **{{App Management}}** permite que o Stackvane substitua apps ao atualizar. **{{Automation}}** permite encerrar apps antes de atualizá-los. As **{{Notifications}}** avisam sobre novas atualizações.
- **{{Full Disk Access}}**: {{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- Cada botão abre a página certa dos Ajustes do Sistema. Quando a permissão está ativa, aparece um **{{Enabled}}** verde.

## Dicas
- Se você entrou na CLI do GitHub (`gh`), o Stackvane usa essa conta nas verificações do GitHub, permitindo muito mais verificações por hora.
- Encontrou um problema? Use **{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**.
