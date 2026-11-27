# Datahoot!

App web estilo Kahoot. O apresentador cadastra as perguntas antes, abre uma sala com QR code e PIN, e os participantes respondem pelo celular. O resultado de cada pergunta só aparece quando o apresentador manda mostrar.

| Arquivo | O que é |
|---|---|
| `index.html` | O app inteiro: administração, telão (desktop) e celular |
| `config.js` | URL e chave do Supabase (vazio = modo demonstração) |
| `supabase/migrations/` | Banco de dados, regras de segurança e pontuação |
| `README.md` | Este guia |

## Testar agora (modo demonstração)

Abra o `index.html` no navegador, sem configurar nada. Ele roda com os dados salvos no próprio navegador e já traz um quiz de exemplo. Para simular um participante, use o botão **"Abrir como participante ↗"** do telão, que abre outra aba. Nesse modo, o participante precisa estar em outra aba do **mesmo navegador**.

## Colocar no ar com celulares (Supabase + GitHub Pages)

1. **Rode as migrations.** No **SQL Editor** do Supabase, rode na ordem os arquivos de `supabase/migrations/`:
   1. `20261127000000_datahoot.sql`: tabelas do jogo, pontuação e tempo real.
   2. `20261127200000_usuarios_admin.sql`: lista de acesso e área de usuários.
   3. `20261127230000_modo_anonimo.sql`: opção de modo anônimo.

   Os dois podem ser rodados de novo sem problema. Se a integração GitHub do Supabase estiver ativa, ela aplica as migrations sozinha.
2. **Crie o primeiro administrador.** Vá em **Authentication → Users → Add user**, informe e-mail e senha e marque *Auto Confirm User*. Quem já existia nessa lista quando a segunda migration rodou virou administrador automaticamente. Se você criar o primeiro usuário depois, rode a segunda migration de novo.
3. **Configure o cadastro** em **Authentication → Sign In / Providers**:
   - Ligue *Allow new users to sign up*. A área de usuários do app usa o cadastro do Supabase.
   - Em **Email**, desligue *Confirm email*. Os logins por nome de usuário usam e-mails internos que não recebem mensagens.

   Mesmo com o cadastro aberto, uma conta criada fora do app **não acessa nada**, porque só entra quem está na lista de acesso.
4. **Preencha o `config.js`** com a *Project URL* e a chave *publishable* ou *anon*. Nunca use a chave *secret* ou *service_role*.
5. **Publique.** O GitHub Pages serve a `main` em `https://captainscarps.github.io/Datahoot-/`.

## Modo anônimo

No cadastro do quiz, ligue **Modo anônimo** quando não quiser pedir o nome de ninguém. É útil para enquetes ou temas sensíveis.
- Quem escaneia o QR entra direto, sem digitar nada.
- O telão mostra quantas pessoas estão na sala e, a cada pergunta, quantas escolheram cada alternativa. Não aparecem pontuação, ranking nem pódio.
- No fim aparece um **resumo** com a distribuição de respostas de todas as perguntas, que pode ser exportado em CSV.
- Cada celular vê só se acertou ou errou e, no fim, quantas acertou.

## Usuários (somente administradores)

No menu **Usuários** do app, o administrador pode:
- **Criar usuários** com nome de usuário (ex.: `usuarioGEPLANE`) ou e-mail, senha e perfil. Os perfis são:
  - **Apresentador:** cria e apresenta quizzes.
  - **Administrador:** também gerencia usuários.
- **Trocar a senha** de qualquer usuário da lista.
- **Mudar o perfil** ou **remover o acesso**. Ninguém consegue alterar o próprio perfil nem se remover.

Se a conta já existir no Supabase, o app só libera o acesso e define a senha informada.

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

- **Tamanho de evento:** no plano gratuito do Supabase o Realtime aceita até 200 conexões simultâneas e 100 mensagens por segundo. Na prática, o app funciona bem até cerca de 100 participantes por sala. Acima disso, alguns celulares podem atualizar com até 4 segundos de atraso, usando a checagem periódica. O teto absoluto é de cerca de 199 participantes, porque o telão também conta como conexão. O plano Pro sobe para 500 conexões.
- **Pausa do projeto:** projetos gratuitos pausam após um período sem uso. Abra o painel do Supabase alguns dias antes do evento.
- **Placar visível:** o placar (nomes e pontos) é público para quem está na sala, como no Kahoot.
- **Editar durante o jogo:** se você editar um quiz no meio de uma sessão, comece uma sessão nova.
