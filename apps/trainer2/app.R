library(shiny)
library(shinyMobile)
library(ggplot2)
library(DT)
library(httr)
library(jsonlite)
library(dplyr)
library(openxlsx)


# Helper operator
`%||%` <- function(x, y) if (is.null(x)) y else x

# Coeficiente de concordância de Lin (mesmo cálculo de epiR::epi.ccc,
# com variâncias de divisor n). Implementado aqui para não carregar o
# epiR, que traz sf/GDAL e pesa na memória e no tamanho da imagem.
lin_ccc <- function(x, y) {
  ok <- is.finite(x) & is.finite(y)
  x <- x[ok]; y <- y[ok]
  mx <- mean(x); my <- mean(y)
  sx2 <- mean((x - mx)^2); sy2 <- mean((y - my)^2)
  sxy <- mean((x - mx) * (y - my))
  2 * sxy / (sx2 + sy2 + (mx - my)^2)
}

ui <- f7Page(
  title = "TraineR2 Mobile",
  # Tema claro com cor verde esmaecida
  options = list(theme = "md", dark = FALSE, filled = TRUE, color = "#7caf7c"),
  f7TabLayout(
    navbar = f7Navbar(
      title = "TraineR2 for mobile",
      leftPanel = FALSE
    ),
    # Custom CSS for pure white look and responsive layout
    tags$head(
      tags$link(rel = "manifest", href = "manifest.json"),
      tags$meta(name = "theme-color", content = "#7caf7c"),
      tags$meta(name = "apple-mobile-web-app-capable", content = "yes"),
      tags$meta(name = "apple-mobile-web-app-status-bar-style", content = "default"),
      tags$link(rel = "apple-touch-icon", href = "icon-192.png"),
      tags$style(HTML("
        /* Fundo branco em tudo */
        .page, .page-content, .tabs, .tab, .block, .card, .view, .framework7-root {
          background: white !important;
          background-color: white !important;
        }
        .navbar-bg, .toolbar-inner, .toolbar { background-color: #7caf7c !important; }
        .navbar-title, .navbar-inner .title, .navbar .title, .title {
          color: white !important;
          font-weight: 600 !important;
          text-transform: none !important;
        }
        /* Ícones e texto da barra inferior em branco para contraste */
        .toolbar a { color: rgba(255, 255, 255, 0.7) !important; }
        .toolbar a.tab-link-active { color: white !important; }
        .f7-slider { width: 100% !important; margin: 0 !important; }
        .item-content { padding-left: 0 !important; padding-right: 0 !important; }
        .block { margin-top: 10px !important; margin-bottom: 10px !important; }

        #mode-selector .item-radio input:checked ~ .item-inner {
          background-color: rgba(124, 175, 124, 0.1) !important;
        }
        /* Remover sombras e aplicar melhoria de legibilidade do usuário */
        .range-knob-label, .range-knob, .range-knob-label::before, .range-knob-label::after {
          box-shadow: none !important;
          -webkit-box-shadow: none !important;
        }
        .range-knob-label {
          font-size: 22px !important;
          line-height: 0.8 !important;
          font-weight: 500 !important;
          padding: 5px 4px !important;
          min-width: 30px !important;
          transform: translateY(-2px) !important;
        }

        /* KPI Style */
        .kpi-container { text-align: center; padding: 10px 0; background: white; }
        .kpi-value { font-size: 54px; font-weight: 900; color: #7caf7c; line-height: 1; }
        .kpi-label { font-size: 14px; color: #aaa; text-transform: uppercase; letter-spacing: 1px; }

        #displayedImage { background: white !important; }
        #displayedImage img {
          max-height: 50vh;
          width: auto;
          max-width: 100%;
          object-fit: contain;
          margin: 0 auto;
          display: block;
        }

        /* Splash Screen Animations */
        @keyframes pulse-soft {
          0% { transform: scale(1); opacity: 1; }
          50% { transform: scale(1.02); opacity: 0.9; }
          100% { transform: scale(1); opacity: 1; }
        }
        .splash-logo {
          width: 290px;
          height: 290px;
          margin: 40px auto;
          display: block;
          animation: pulse-soft 2s infinite ease-in-out;
          background: transparent !important;
          background-color: transparent !important;
          border: none !important;
          box-shadow: none !important;
        }
        .splash-container {
          text-align: center;
          padding: 60px 20px;
          background: white !important;
          background-color: white !important;
        }

        #mode-selector .block-title { margin-top: 15px !important; }

        /* Inline Radio Robust Layout */
        #mode-selector .list { margin: 10px 0 !important; }
        #mode-selector ul {
          display: flex !important;
          flex-wrap: wrap !important;
          background: none !important;
          border: none !important;
          justify-content: space-between;
        }
        #mode-selector li {
          width: 48% !important;
          border: 1px solid #7caf7c !important;
          border-radius: 8px !important;
          margin-bottom: 5px !important;
        }
        #mode-selector .item-content { padding: 0 !important; min-height: 40px !important; }
        #mode-selector .item-inner { padding: 0 10px !important; margin: 0 !important; }
        #mode-selector .item-title { font-size: 13px !important; }
      ")),
      # JavaScript Bridge to force tab switching in Framework7
      tags$script(HTML("
        Shiny.addCustomMessageHandler('switchTab', function(message) {
          console.log('Switching to tab:', message.target);
          if (typeof app !== 'undefined') {
            app.tab.show('#tab-' + message.target);
          } else {
            // Fallback: try to click the tab link directly
            $('a[href=\"#tab-' + message.target + '\"]').click();
          }
        });

        Shiny.addCustomMessageHandler('evalJS', function(code) {
          eval(code);
        });

        // Immediate client-side switch for the Start button
        $(document).on('click', '#start', function() {
          console.log('Start button clicked - immediate JS transition');
          // Show F7 preloader
          if (typeof app !== 'undefined') {
            app.preloader.show('#7caf7c');
            app.tab.show('#tab-Training');
          } else {
            $('a[href=\"#tab-Training\"]').click();
          }
        });
      "))
    ),
    f7Tabs(
      animated = TRUE,
      id = "tabs",

      # TAB 0: HOME / SELECTION
      f7Tab(
        title = "Home",
        tabName = "Home",
        icon = f7Icon("house_fill"),
        active = TRUE,
        uiOutput("home_content")
      ),

      # TAB 1: TRAINING
      f7Tab(
        title = "Training",
        tabName = "Training",
        icon = f7Icon("play_circle"),
        div(
          style = "text-align: center; background: white; padding: 15px 10px 5px 10px;",
          span(
            style = "font-size: 14px; font-weight: 600; color: #7caf7c; display: block; margin-bottom: 5px;",
            textOutput("imageIndexDisplay", inline = TRUE)
          ),
          uiOutput("displayedImage")
        ),
        div(
          style = "text-align: center; background: white;",
          uiOutput("feedback_ui")
        ),
        f7Block(
          f7Slider("estimate", "Severity %", min = 0, max = 100, value = 0, step = 1, color = "teal"),
          uiOutput("action_button_ui")
        )
      ),

      # TAB 2: RESULTS
      f7Tab(
        title = "Results",
        tabName = "Results",
        icon = f7Icon("graph_square"),
        div(
          class = "kpi-container",
          div(class = "kpi-label", "Global Accuracy"),
          uiOutput("kpi_accuracy")
        ),
        f7Block(
          plotOutput("scatterplot", height = "300px")
        ),
        f7Block(
          f7DownloadButton("downloadData", "Download Results (.xlsx)", color = "teal")
        )
      ),
      f7Tab(
        title = "Info",
        tabName = "Info",
        icon = f7Icon("info_circle"),
        f7Block(
          f7BlockTitle("About TraineR2", size = "large"),
          p("TraineR2 is an R Shiny app designed to train users in the assessment of disease severity expressed as the percent area in actual images of organs (leaf or fruit) affected by lesions. It is intended for educational purposes."),
          p("If you want to contribute images (at least 40 images per disease) to this project, please contact Emerson Del Ponte - delponte@ufv.br"),
          f7BlockTitle("Image Sources", size = "medium"),
          tags$ul(
            tags$li("Apple Glomerella leaf spot (Moreira et al. 2018)"),
            tags$li("Citrus canker (Bock et al. 2009)"),
            tags$li("Citrus variegated chlorosis (Jesus et al. unpublished)"),
            tags$li("Coffee leaf rust (Romero-Benavides et al. unpublished)"),
            tags$li("Coffee brown-eye spot (Figueiredo et al. unpublished)"),
            tags$li("Eucalyptus Calonectria blight (Queiroz et al. 2023)"),
            tags$li("Gerbera Botrytis leaf blight (De Melo et al. 2020)"),
            tags$li("Grapevine anthracnose (Almança et al. unpublished)"),
            tags$li("Grapevine downy mildew (Almança et al. unpublished"),
            tags$li("Maize Gibberella stalk rot (Paiva et al. unpublished)"),
            tags$li("Potato scab (Cazón et al. unpublished)"),
            tags$li("Pecan scab (Hilton et al. 2024)"),
            tags$li("Soybean rust (Franceschi et al. 2020)"),
            tags$li("Peanut leaf spot (Cazón et al. unpublished)"),
            tags$li("Peach leaf rust (Dolinski et al. 2017)"),
            tags$li("Sunflower head rot (Rothmann et al. unpublished)"),
            tags$li("Pecan brown spot (Coronel et al. unpublished)"),
            tags$li("Tomato powdery mildew (Webers et al. unpublished)"),
            tags$li("Wheat tan spot (Tomáz et al. 2026)")
          ),
          br(),
          f7Button(label = "Contact Support", href = "mailto:delponte@ufv.br", color = "teal", fill = TRUE)
        )
      )
    )
  )
)

server <- function(input, output, session) {
  # Reactive values
  actualValue <- reactiveVal(0)
  currentImage <- reactiveVal("")
  imageIndex <- reactiveVal(1)
  startTime <- reactiveVal(Sys.time())
  attempt <- reactiveVal(0)
  source_type <- reactiveVal("github")
  currentSelectedFolder <- reactiveVal("") # Para manter a pasta fixa durante o treino
  disease_choices <- reactiveVal(c("— Select a disease —" = ""))
  fullImageList <- reactiveVal(character(0)) # Fixed list for the session
  showingFeedback <- reactiveVal(FALSE) # New state for training mode
  lastActualValue <- reactiveVal(NULL) # To show in feedback
  lastEstimateValue <- reactiveVal(NULL) # NEW: To show user's last guess
  enteredHome <- reactiveVal(FALSE) # NEW: To control Splash Screen
  currentMode <- reactiveVal("train") # NEW: Locked mode for the session

  repo_url <- "emdelponte/trainer2"
  base_api <- "https://api.github.com/repos"
  base_raw <- "https://raw.githubusercontent.com"

  estimates <- reactiveValues(
    data = data.frame(
      Attempt = integer(),
      Estimate = numeric(),
      Actual = numeric(),
      TimeTaken = numeric(),
      Timestamp = character(),
      stringsAsFactors = FALSE
    )
  )

  # Check Local Fallback
  local_images_path <- if (dir.exists("images")) "images" else if (dir.exists("../images")) "../images" else if (dir.exists("../images_backup")) "../images_backup" else NULL
  if (!is.null(local_images_path)) addResourcePath("trainer_images", local_images_path)

  # Fetch folder list
  observe({
    # Na versão em container as imagens vêm junto com o app (pasta images/).
    # Usá-las direto evita depender da API do GitHub, que limita a 60
    # requisições por hora por IP e travaria o app com vários usuários.
    if (!is.null(local_images_path)) {
      dirs <- list.dirs(local_images_path, full.names = FALSE, recursive = FALSE)
      disease_choices(c("— Select a disease —" = "", dirs))
      source_type("local")
      return()
    }
    tryCatch(
      {
        res <- GET(paste(base_api, repo_url, "contents/images", sep = "/"), timeout(10))
        if (status_code(res) == 200) {
          content <- fromJSON(content(res, as = "text"))
          dirs <- content$name[content$type == "dir"]
          disease_choices(c("— Select a disease —" = "", dirs))
          source_type("github")
        } else {
          stop()
        }
      },
      error = function(e) {
        if (!is.null(local_images_path)) {
          dirs <- list.dirs(local_images_path, full.names = FALSE, recursive = FALSE)
          disease_choices(c("— Select a disease —" = "", dirs))
          source_type("local")
          f7Notif(session = session, text = "Offline Mode active", icon = f7Icon("wifi_slash"), color = "orange")
        }
      }
    )
  })

  # HOME CONTENT LOGIC
  output$home_content <- renderUI({
    if (!enteredHome()) {
      # Splash Screen
      div(
        class = "splash-container",
        img(src = "icon-512.png", class = "splash-logo"),
        f7BlockTitle("", size = "large"),
        p("Ready to sharpen your disease assessment skills?"),
        br(),
        f7Button("enter_app", "Enter App", fill = TRUE, color = "teal", size = "large")
      )
    } else {
      # Regular Home Controls
      tagList(
        f7BlockTitle("Session Setup"),
        f7Block(
          p("Select a disease folder, quantity and mode to begin."),
          uiOutput("folder_ui"),
          uiOutput("quantity_ui"),
          div(
            id = "mode-selector",
            f7Radio("app_mode", "Practice Mode (with or without feedback):",
              choices = c("Training (instant feedback)" = "train", "Evaluation" = "evaluation"),
              selected = "train"
            )
          ),
          br(),
          f7Button("start", "Start Session", fill = TRUE, color = "teal", size = "large")
        )
      )
    }
  })

  observeEvent(input$enter_app, {
    enteredHome(TRUE)
  })

  output$folder_ui <- renderUI({
    f7Select("folder", "", choices = disease_choices())
  })

  output$quantity_ui <- renderUI({
    req(nzchar(input$folder))
    imgs <- imageFiles()
    total <- length(imgs)
    req(total > 0)
    f7Slider("num_images", paste0("Number of images (Total: ", total, ")"),
      min = 1, max = total, value = min(total, 20), step = 1, color = "teal"
    )
  })

  # Reactive to fetch current folder image list
  imageFiles <- reactive({
    req(nzchar(input$folder))
    if (source_type() == "github") {
      tryCatch(
        {
          res <- GET(paste(base_api, repo_url, "contents/images", URLencode(input$folder), sep = "/"), timeout(10))
          if (status_code(res) != 200) stop("GitHub API Error")
          content <- fromJSON(content(res, as = "text"))
          return(content$name[grepl("\\.(jpg|png)$", content$name, ignore.case = TRUE)])
        },
        error = function(e) {
          # Fallback to local without recursion
          source_type("local")
          path <- file.path(local_images_path, input$folder)
          if (dir.exists(path)) {
            return(list.files(path, pattern = "\\.(jpg|png)$", ignore.case = TRUE))
          }
          return(character(0))
        }
      )
    }
    if (!is.null(local_images_path)) {
      path <- file.path(local_images_path, input$folder)
      if (dir.exists(path)) {
        return(list.files(path, pattern = "\\.(jpg|png)$", ignore.case = TRUE))
      }
    }
    return(character(0))
  })
  # Helper for image path
  getImagePath <- function(folder, img_name, type) {
    if (type == "github") {
      url <- paste(base_raw, repo_url, "main/images", URLencode(folder), URLencode(img_name), sep = "/")
      cat("[Log] Gerando URL GitHub:", url, "\n")
      return(url)
    } else {
      url <- paste0("trainer_images/", folder, "/", img_name)
      cat("[Log] Gerando Path Local:", url, "\n")
      return(url)
    }
  }

  observeEvent(input$start, {
    req(nzchar(input$folder))
    cat("[Log] Start Session - UI Switch initiated\n")

    # IMMEDIATE UI Feedback from server side as well
    session$sendCustomMessage("switchTab", list(target = "Training"))
    updateF7Tabs(id = "tabs", selected = "Training", session = session)

    # Heavy data lifting (GitHub Fetch)
    imgs <- imageFiles()
    if (length(imgs) == 0) {
      cat("[Log] Error: Folder empty or unreachable\n")
      f7Notif(text = "Error: folder unreachable", color = "red", session = session)
      session$sendCustomMessage("evalJS", "if(typeof app !== 'undefined') app.preloader.hide();")
      return()
    }

    # Process session data
    n_sel <- input$num_images %||% length(imgs)
    imgs_subset <- sample(imgs, size = min(n_sel, length(imgs)))

    fullImageList(imgs_subset)
    imageIndex(1)
    currentSelectedFolder(input$folder)

    img_name <- imgs_subset[1]
    currentImage(getImagePath(input$folder, img_name, source_type()))

    # Global States
    estimates$data <- data.frame(Attempt = integer(), Estimate = numeric(), Actual = numeric(), TimeTaken = numeric(), Timestamp = character())
    actualValue(as.numeric(gsub("\\.(jpg|png)$", "", img_name)) %||% 0)
    startTime(Sys.time())
    attempt(0)
    showingFeedback(FALSE)
    currentMode(input$app_mode %||% "train")

    # Close preloader after everything is ready
    session$sendCustomMessage("evalJS", "if(typeof app !== 'undefined') app.preloader.hide();")
    cat("[Log] Session Started - Mode:", currentMode(), "\n")
  })

  # Logic for submission
  observeEvent(input$submit, {
    req(currentImage() != "")
    est_val <- as.numeric(input$estimate)
    cat("[Log] Submit Mode:", input$app_mode, " - Estimate:", est_val, " - Actual:", actualValue(), "\n")
    timeTaken <- as.numeric(Sys.time() - startTime(), units = "secs")
    attempt(attempt() + 1)

    new_data <- data.frame(
      Attempt = attempt(),
      Estimate = est_val,
      Actual = actualValue(),
      TimeTaken = round(timeTaken, 2),
      Timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S")
    )

    estimates$data <- rbind(estimates$data, new_data)

    if (currentMode() == "train") {
      # Enter feedback state
      lastActualValue(actualValue())
      lastEstimateValue(est_val)
      showingFeedback(TRUE)
    } else {
      # Immediate next (Evaluation mode)
      cat("[Log] Evaluation Mode: Skipping feedback, processing next.\n")
      processNextImage()
    }
  })

  # Logic for Next button (Training mode only)
  observeEvent(input$next_img, {
    showingFeedback(FALSE)
    processNextImage()
  })

  # Common helper for image transition
  processNextImage <- function() {
    imgs <- fullImageList()
    if (imageIndex() < length(imgs)) {
      new_idx <- imageIndex() + 1
      imageIndex(new_idx)
      img_name <- imgs[new_idx]
      currentImage(getImagePath(currentSelectedFolder(), img_name, source_type()))
      actualValue(as.numeric(gsub("\\.(jpg|png)$", "", img_name)) %||% 0)
      updateF7Slider("estimate", value = 0)
      showingFeedback(FALSE) # FORCE RESET FEEDBACK ON TRANSITION
      startTime(Sys.time())
    } else {
      showingFeedback(FALSE)
      f7Dialog(session = session, title = "Session Ended", text = "All images assessed. Check Results tab.")
      currentImage("")
    }
  }

  output$action_button_ui <- renderUI({
    # Only show "Next Image" if in training mode AND currently showing feedback
    if (currentMode() == "train" && showingFeedback()) {
      f7Button("next_img", "Next Image", fill = TRUE, color = "blue", size = "large")
    } else {
      f7Button("submit", "Submit Estimate", fill = TRUE, color = "green", size = "large")
    }
  })

  output$feedback_ui <- renderUI({
    # More explicit check
    if (currentMode() != "train") {
      cat("[Log] Feedback Requested in Evaluation mode. Blocking.\n")
      return(NULL)
    }
    if (!showingFeedback()) {
      return(NULL)
    }

    cat("[Log] Rendering feedback UI.\n")
    tagList(
      f7Badge(paste0("Actual: ", lastActualValue(), "%"), color = "orange"),
      " ",
      f7Badge(paste0("Yours: ", lastEstimateValue(), "%"), color = "blue")
    )
  })

  output$displayedImage <- renderUI({
    if (currentImage() == "") {
      return(f7Badge("Select a disease and START", color = "blue"))
    }
    tags$img(
      src = currentImage(),
      style = "width: 100%; max-width: 450px;"
    )
  })

  output$imageIndexDisplay <- renderText({
    req(nzchar(currentSelectedFolder()))
    paste0(currentSelectedFolder(), " - Image ", imageIndex(), " of ", length(fullImageList()))
  })

  output$scatterplot <- renderPlot({
    df <- as.data.frame(estimates$data)
    req(nrow(df) > 0)
    ggplot(df, aes(x = Actual, y = Estimate)) +
      geom_point(color = "#7caf7c", size = 4, alpha = 0.7) +
      geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "#ddd") +
      theme_minimal(base_size = 14) +
      labs(x = "Actual Severity (%)", y = "Your Estimate (%)") +
      xlim(0, 100) +
      ylim(0, 100) +
      theme(
        panel.grid.minor = element_blank(),
        axis.title = element_text(color = "#aaa", size = 10)
      )
  })

  output$kpi_accuracy <- renderUI({
    df <- as.data.frame(estimates$data)
    if (nrow(df) < 2) {
      return(div(class = "kpi-value", "0%"))
    }

    tryCatch(
      {
        rho <- lin_ccc(df$Estimate, df$Actual)
        if (!is.finite(rho)) stop("CCC indefinido")
        val <- round(rho * 100, 1)
        val <- max(0, val)
        cat("[Log] KPI Calculado:", val, "\n")
        div(class = "kpi-value", paste0(val, "%"))
      },
      error = function(e) {
        div(class = "kpi-value", "--%")
      }
    )
  })

  # Download handler for XLSX
  output$downloadData <- downloadHandler(
    filename = function() {
      paste0("trainer_results_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".xlsx")
    },
    content = function(file) {
      write.xlsx(as.data.frame(estimates$data), file)
    }
  )

  # JS Bridge for eval
  observeEvent(input$evalJS, {
    session$sendCustomMessage("evalJS", input$evalJS)
  })
}

shinyApp(ui, server)
