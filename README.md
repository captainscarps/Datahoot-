# Quiz ao Vivo

App web estilo Kahoot. O apresentador cadastra as perguntas antes, abre uma sala com QR code e PIN, e os participantes respondem pelo celular. O resultado de cada pergunta só aparece quando o apresentador manda mostrar.

São 3 arquivos:

| Arquivo | O que é |
|---|---|
| `index.html` | O app inteiro: administração, telão e tela do celular |
| `schema.sql` | Banco de dados, regras de segurança e pontuação para o Supabase |
| `README.md` | Este guia |

## Testar agora (modo demonstração)

Abra o `index.html` no navegador, sem configurar nada. Ele roda com os dados salvos no próprio navegador e já traz um quiz de exemplo. Para simular um participante, use o botão **"Abrir como participante ↗"** do telão, que abre outra aba. Nesse modo, o participante precisa estar em outra aba do **mesmo navegador**.

## Colocar no ar com celulares (Supabase)

1. **Crie um projeto** em [supabase.com](https://supabase.com). O plano gratuito serve.
2. **Rode o banco.** No menu, abra **SQL Editor → New query**, cole todo o conteúdo de `schema.sql` e clique em **Run**.
3. **Crie o login do apresentador.** Vá em **Authentication → Users → Add user → Create new user**, informe e-mail e senha e marque *Auto Confirm User*.
4. **Feche o cadastro público.** Em **Authentication → Sign In / Providers**, desligue *Allow new users to sign up*.
   ⚠️ Esse passo é importante: qualquer usuário logado tem acesso de apresentador.
5. **Copie as chaves.** Em **Project Settings → API**, copie a *Project URL* e a chave *anon / publishable*. Cole as duas no topo do `index.html`:
   ```js
   const CONFIG = {
     SUPABASE_URL: 'https://xxxx.supabase.co',
     SUPABASE_ANON_KEY: 'eyJhbGciOi...',
   };
   ```
   A chave anon foi feita para ficar no front-end. Quem protege os dados são as regras do `schema.sql`.
6. **Publique o `index.html`** em qualquer hospedagem estática com HTTPS:
   - **GitHub Pages:** suba o arquivo num repositório e ative em Settings → Pages.
   - **Netlify Drop:** arraste a pasta em app.netlify.com/drop.

O QR code aponta para o mesmo endereço em que o telão está aberto. Por isso, apresente sempre a partir da URL publicada, e não do arquivo local.

## Como usar

1. Entre com o e-mail e a senha do apresentador.
2. Clique em **+ Novo quiz**. Para cada pergunta: enunciado, 2 a 4 alternativas, a correta (o círculo verde) e o tempo.
   - **Colar do Excel:** copie linhas da planilha com as colunas `Pergunta | A | B | C | D | Correta (A-D) | Tempo` e cole de uma vez.
3. Clique em **▶ Apresentar** e projete a tela. Ela mostra o QR code, o PIN e os nomes de quem vai entrando.
4. **Começar** inicia a 1ª pergunta. O telão mostra o cronômetro e o contador de respostas.
5. **Mostrar resultado** exibe o gráfico por alternativa, a resposta certa e o top 5. Cada celular fica verde ou vermelho com os pontos ganhos.
6. **Próxima pergunta**. Depois da última aparece o **Pódio**, com a opção **Exportar ranking (CSV)**.

**Atalhos no telão:** `→`, `PageDown`, `Espaço` ou `Enter` acionam o botão principal (funciona com passador de slides). `F` liga a tela cheia.

## Regras do jogo

- **Pontuação:** acerto vale de 1000 a 500 pontos, conforme a rapidez. Erro ou falta de resposta vale 0.
- **No servidor:** o horário de início, o prazo (com 2 s de tolerância), a correção e a soma de pontos são feitos no banco. O participante não consegue mudar a própria pontuação.
- **Gabarito:** os celulares não têm acesso às perguntas cadastradas. Eles recebem só o enunciado e as alternativas da pergunta atual, e a resposta certa chega apenas quando você aciona o resultado.
- **Uma resposta por pessoa** em cada pergunta. Apelidos não se repetem dentro da sala.
- **Reconexão:** se o celular recarregar a página ou bloquear a tela, a pessoa volta para a mesma sala e mantém os pontos. Além do tempo real, o app confere o estado a cada poucos segundos.
- **Remover participante:** no lobby, toque no nome para tirar alguém da sala.

## Limites e observações

- **Tamanho de evento:** o plano gratuito do Supabase limita as conexões de tempo real simultâneas (confira os números atuais em supabase.com/pricing). Em eventos grandes, teste antes. Se o limite estourar, os celulares continuam funcionando pela checagem periódica, só com alguns segundos de atraso.
- **Pausa do projeto:** projetos gratuitos pausam após um período sem uso. Abra o painel do Supabase alguns dias antes do evento.
- **Placar visível:** o placar (nomes e pontos) é público para quem está na sala, como no Kahoot.
- **Editar durante o jogo:** se você editar um quiz no meio de uma sessão, comece uma sessão nova.
