# Apps Shiny – hospedagem Docker da DTI/UFV

Cada pasta em `apps/` é um app e vira uma imagem própria em
`ghcr.io/<usuario>/<pasta>`. O GitHub Actions constrói e publica as imagens
sozinho, sem precisar de Docker no seu computador.

```
apps/
  trainer2/         TraineR2 (HTML + JS, servido por nginx)
    www/            página, ícones, service worker
    nginx.conf
    Dockerfile      baixa as imagens de treino no build
docker-compose.yaml arquivo para a DTI
.github/workflows/build.yml
```

## Dois tipos de app

- **Shiny (R):** `app.R` + `packages.txt` + Dockerfile baseado em `rocker/r-ver`.
  Cada container roda um processo R (~130 MB ou mais de memória).
- **Estático (HTML + JS):** pasta `www/` + `nginx.conf` + Dockerfile com nginx.
  Usa ~5 MB de memória; todo o cálculo roda no navegador. Exemplo: `trainer2`.

## Adicionar um app

1. Crie `apps/<nome>/` (nome em minúsculas, sem espaços nem acentos).
2. Coloque ali o código do app e os dados que ele lê.
3. Copie `Dockerfile` e `.dockerignore` de um app do mesmo tipo.
4. Liste em `packages.txt` os pacotes que o app usa.
5. Faça commit e push na branch `main`. O Actions constrói só esse app.

## Primeira publicação (uma vez por app)

Depois do primeiro build, em **github.com → seu perfil → Packages → <app> →
Package settings**, mude a visibilidade para **Public**, para que a DTI
consiga baixar a imagem. A alternativa é pedir à DTI o registry privado.

Para reconstruir manualmente: aba **Actions → Construir e publicar imagens →
Run workflow**.

## O que enviar à DTI

- `docker-compose.yaml`
- Endereço da imagem: `ghcr.io/<usuario>/<app>:latest`
- Porta do container: **3838**
- Domínio desejado para cada app

Para atualizar um app publicado: faça push, espere o Actions terminar e use
"atualizar" no painel da DTI (ele baixa a nova `:latest`).

## Memória

A DTI limita cada container a 512 MB. Um app Shiny simples usa cerca de
150–250 MB. Apps que carregam bases de dados grandes na memória podem passar
desse limite.
