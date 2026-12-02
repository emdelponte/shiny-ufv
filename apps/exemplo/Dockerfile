# Imagem de um app Shiny para a hospedagem Docker da DTI/UFV.
# Copie este arquivo para apps/<nome-do-app>/ e ajuste só o que estiver marcado.

FROM rocker/r-ver:4.5

# Bibliotecas de sistema. As abaixo cobrem a maioria dos pacotes.
# AJUSTE se o app usar pacotes geoespaciais (sf, terra): acrescente
# libgdal-dev libgeos-dev libproj-dev libudunits2-dev
RUN apt-get update && apt-get install -y --no-install-recommends \
        libcurl4-openssl-dev libssl-dev libxml2-dev \
    && rm -rf /var/lib/apt/lists/*

# Pacotes R: listados em packages.txt (um por linha). O rocker usa os
# binários do Posit Package Manager, então a instalação é rápida.
COPY packages.txt /tmp/packages.txt
RUN install2.r --error --skipinstalled --ncpus -1 shiny \
        $(grep -v -E '^[[:space:]]*(#|$)' /tmp/packages.txt) \
    && rm -rf /tmp/downloaded_packages /tmp/packages.txt

# Roda como usuário comum, não como root.
RUN useradd --create-home shiny
WORKDIR /app
COPY --chown=shiny:shiny . /app
USER shiny

# Porta informada à DTI. O proxy deles publica o app em 80/443.
EXPOSE 3838
CMD ["R", "--no-echo", "-e", "shiny::runApp('/app', host = '0.0.0.0', port = 3838, launch.browser = FALSE)"]
