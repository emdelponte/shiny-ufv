# TraineR2 – imagem para a hospedagem Docker da DTI/UFV.

FROM rocker/r-ver:4.5

# pak instala os pacotes R e também as bibliotecas de sistema de que
# eles precisam (ex.: sf, puxado pelo epiR), sem precisar listá-las.
ENV PKG_SYSREQS=true
COPY packages.txt /tmp/packages.txt
RUN R -q -e "install.packages('pak', repos = sprintf('https://r-lib.github.io/p/pak/stable/%s/%s/%s', .Platform\$pkgType, R.Version()\$os, R.Version()\$arch))" \
 && R -q -e "pkgs <- trimws(readLines('/tmp/packages.txt')); pkgs <- pkgs[nzchar(pkgs) & !startsWith(pkgs, '#')]; pak::pkg_install(c('shiny', pkgs)); pak::cache_clean()" \
 && rm -rf /tmp/packages.txt /var/lib/apt/lists/*

# Imagens de treino: baixadas do repositório emdelponte/trainer2 no build.
# O ADD de URL refaz o download se o conteúdo do repositório mudar.
ADD https://github.com/emdelponte/trainer2/archive/refs/heads/main.tar.gz /tmp/trainer2.tar.gz
RUN mkdir -p /app/images \
 && tar -xzf /tmp/trainer2.tar.gz -C /app/images --strip-components=2 trainer2-main/images \
 && rm /tmp/trainer2.tar.gz

RUN useradd --create-home shiny
WORKDIR /app
# Código do app. As imagens ficam do root, só para leitura, o que basta.
COPY --chown=shiny:shiny . /app
USER shiny

EXPOSE 3838
CMD ["R", "--no-echo", "-e", "shiny::runApp('/app', host = '0.0.0.0', port = 3838, launch.browser = FALSE)"]
