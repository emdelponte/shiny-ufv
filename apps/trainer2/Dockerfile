# TraineR2 (versão HTML + JavaScript) – site estático servido por nginx.
# Não há R no container: todo o cálculo roda no navegador de quem usa.

# 1) Baixa as imagens de treino do repositório emdelponte/trainer2
#    e gera images.json com a lista de arquivos de cada doença.
FROM alpine:3.20 AS imagens
RUN apk add --no-cache jq
ADD https://github.com/emdelponte/trainer2/archive/refs/heads/main.tar.gz /tmp/trainer2.tar.gz
RUN mkdir -p /out/images \
 && tar -xzf /tmp/trainer2.tar.gz -C /out/images --strip-components=2 trainer2-main/images \
 && find /out/images -name '.*' -type f -delete \
 && cd /out/images \
 && find . -mindepth 2 -maxdepth 2 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) \
    | sed 's|^\./||' | sort \
    | jq -R 'split("/") | {key: .[0], value: .[1]}' \
    | jq -s 'group_by(.key) | map({key: .[0].key, value: map(.value)}) | from_entries' \
    > /out/images.json

# 2) Servidor web leve, sem root, escutando na porta 3838.
FROM nginxinc/nginx-unprivileged:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY www/ /usr/share/nginx/html/
COPY --from=imagens /out/images /usr/share/nginx/html/images
COPY --from=imagens /out/images.json /usr/share/nginx/html/images.json
EXPOSE 3838
