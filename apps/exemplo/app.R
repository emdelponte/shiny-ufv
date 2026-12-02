# App mínimo só para testar o fluxo GitHub Actions -> ghcr.io -> DTI.
library(shiny)
library(bslib)

ui <- page_fluid(
  h2("Teste de deploy - UFV"),
  sliderInput("n", "Número de observações", 10, 500, 100),
  plotOutput("hist")
)

server <- function(input, output, session) {
  output$hist <- renderPlot(hist(rnorm(input$n), main = NULL, col = "grey80"))
}

shinyApp(ui, server)
