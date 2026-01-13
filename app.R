# ============================================================
# GPP Response Curve Shiny App
# FLUXNET Shuttle (primary) + AmeriFlux BASE (fallback)
# ============================================================

if (!require("pacman")) install.packages("pacman")
pacman::p_load("shiny", "ggplot2", "tidyverse", "lubridate", "readr", "amerifluxr") # these are the libraries

options(timeout = 5000)

# ============================================================
# Helper functions
# ============================================================

response_function <- function(x, coef_1, coef_2, coef_3, coef_4) {
  frac <- (coef_2 - x) / (coef_2 - coef_1)
  ifelse(
    frac > 0,
    exp(coef_3 / coef_4 * (1 - frac^coef_4)) * (frac^coef_3),
    0
  )
}

# ---- Find fluxnet-shuttle CLI ----
find_fluxnet_shuttle <- function() {
  shuttle <- Sys.which("fluxnet-shuttle")
  if (shuttle == "") {
    stop("fluxnet-shuttle not found on PATH")
  }
  shuttle
}

# ---- Run fluxnet-shuttle listall ----
fluxnet_listall <- function(out_dir) {
  
  shuttle <- find_fluxnet_shuttle()
  
  oldwd <- getwd()
  setwd(out_dir)
  on.exit(setwd(oldwd), add = TRUE)
  
  out <- system2(
    shuttle,
    args = c("listall"),
    stdout = TRUE,
    stderr = TRUE
  )
  
  snaps <- list.files(
    out_dir,
    pattern = "fluxnet_shuttle_snapshot_.*\\.csv$",
    full.names = TRUE
  )
  
  if (length(snaps) == 0) {
    stop(
      "fluxnet-shuttle listall failed. Output:\n",
      paste(out, collapse = "\n")
    )
  }
  
  snaps[order(file.info(snaps)$mtime, decreasing = TRUE)][1]
}

# ---- Download ONEFlux daily data ----
fluxnet_download_site <- function(snapshot_file, site_id, out_dir) {
  shuttle <- find_fluxnet_shuttle()
  
  #snapshot_file = "/var/folders/q0/fbwcnyxj3_q3bk3b497qmmkh0000gq/T//RtmpFJ5ytR/fluxnet_shuttle_snapshot_20260107T132850.csv" ######
  #site_id = "CA-Ca1" ##############
  # Run download
  out <- system2(
    shuttle,
    args = c(
      "download",
      "-f", snapshot_file,
      "-s", site_id,
      "-q",
      "-o", out_dir
    ),
    stdout = TRUE,
    stderr = TRUE
  )
  
  # Find downloaded ZIP(s)
  zips <- list.files(
    out_dir,
    pattern = paste0(site_id, ".*FLUXNET.*\\.zip$"),
    full.names = TRUE,
    recursive = TRUE
  )
  
  if (length(zips) == 0) {
    stop(
      "No FLUXNET zip file found. Output:\n",
      paste(out, collapse = "\n")
    )
  }
  
  # Unzip all found archives
  for (z in zips) {
    unzip(z, exdir = out_dir)
  }
  
  # Now search for DAILY FULLSET CSV
  csv <- list.files(
    out_dir,
    pattern = paste0(site_id, ".*FLUXNET_FLUXMET.*DD.*\\.csv$"),
    full.names = TRUE,
    recursive = TRUE
  )
  
  if (length(csv) == 0) {
    stop("FLUXNET CSV not found after unzipping")
  }
  
  csv[1]
}

# ---- Read FLUXNET daily CSV ----
read_fluxnet_daily <- function(csv_file) {
  #csv_file = "/var/folders/q0/fbwcnyxj3_q3bk3b497qmmkh0000gq/T//RtmpFJ5ytR/AMF_CA-Ca1_FLUXNET_FLUXMET_DD_1997-2010_v1.3_r1.csv"
  read_csv(csv_file, show_col_types = FALSE, na = "-9999") %>%
    transmute(
      date = as.Date(TIMESTAMP, format = "%Y%m%d"),
      GPP = GPP_NT_VUT_REF,
      TA  = TA_F_MDS,
      TS  = TS_F_MDS_1,
      SWC = SWC_F_MDS_1
    ) %>%
    mutate(SWC = SWC/100) %>%
    filter(!is.na(GPP))
}

# ---- AmeriFlux BASE fallback ----
load_ameriflux_base <- function(site_id, user_id, user_email) {
  
  file_path <- amf_download_base(
    user_id = user_id,
    #user_id = "jlamping",
    user_email = user_email,
    #user_email = "jlamping@uoregon.edu",
    site_id = site_id,
    #site_id = "US-Me6",
    data_product = "BASE-BADM",
    data_policy = "CCBY4.0",
    agree_policy = TRUE,
    intended_use = "model",
    intended_use_text = "LANDIS Calibration",
    out_dir = tempdir(),
    verbose = FALSE
  )
  
  base_raw <- amf_read_base(file_path, unzip = TRUE, parse_timestamp = TRUE)
  
  base_raw %>%
    mutate(
      GPP = rowMeans(select(., contains("GPP")), na.rm = TRUE),
      TA  = rowMeans(select(., contains("TA_1")), na.rm = TRUE),
      TS  = rowMeans(select(., contains("TS_1")), na.rm = TRUE),
      SWC = rowMeans(select(., contains("SWC_1")), na.rm = TRUE) / 100,
      date = as.Date(TIMESTAMP_START)
    ) %>% 
    #group_by(date) %>%
    group_by(YEAR, MONTH, DAY, HOUR) %>%
    summarise(
      GPP = mean(GPP, na.rm = TRUE),
      TA  = mean(TA, na.rm = TRUE),
      TS  = mean(TS, na.rm = TRUE),
      SWC = mean(SWC, na.rm = TRUE),
      .groups = "drop"
    ) %>%
    drop_na() %>%
    filter(GPP >= 0)
    #filter(!is.na(GPP))
}

# ============================================================
# UI
# ============================================================

ui <- fluidPage(
  
  titlePanel("GPP Response Curve Fitter (FLUXNET Shuttle + AmeriFlux)"),
  
  sidebarLayout(
    sidebarPanel(
      h4("If this is your first time running this app, please refer to setup instructions below:"),
      actionButton(
        "about_btn",
        "About & Setup",
        icon = icon("info-circle")
      ),
      tags$hr(),
      
      selectInput(
        "curve_type",
        "Environmental Variable:",
        choices = c("Temperature", "Moisture", "Air Temperature")
      ),
      
      textInput("site_id", "Flux Site ID:", value = "US-WCr"),
      textInput("user_id", "AmeriFlux User ID (fallback only):", value = "jlamping"),
      textInput("user_email", "AmeriFlux Email (fallback only):", value = "jlamping@uoregon.edu"),
      
      actionButton("load_data", "Download and Process Data"),
      tags$hr(),
      
      h4("Fitting curve over data:"),
      numericInput("coef_1", "Coefficient 1: point where max GPP is reached", value = 10),
      numericInput("coef_2", "Coefficient 2: max value where GPP reaches 0", value = 30),
      numericInput("coef_3", "Coefficient 3: right side curve shape", value = 2),
      numericInput("coef_4", "Coefficient 4: left side curve shape", value = 1),
      
      actionButton("fit_button", "Fit and Plot Curve"),
      downloadButton("download_plot", "Download Plot"),
      downloadButton("download_data", "Download Processed Data")
    ),
    
    mainPanel(
      plotOutput("curve_plot"),
      tableOutput("coef_table"),
      verbatimTextOutput("status")
    )
  )
)

# ============================================================
# Server
# ============================================================

server <- function(input, output, session) {
  
  site_data <- reactiveVal(NULL)
  plot_obj  <- reactiveVal(NULL)
  snapshot_file <- reactiveVal(NULL)
  data_source <- reactiveVal("")
  
  observeEvent(input$about_btn, {
    showModal(
      modalDialog(
        title = "GPP Response Curve Fitter – About & Local Setup",
        size = "l",
        easyClose = TRUE,
        footer = modalButton("Close"),
        
        tags$p(
          "This application fits empirical response curves describing the ",
          "relationship between Gross Primary Productivity (GPP) and key ",
          "environmental drivers using FLUXNET and AmeriFlux tower data."
        ),
        tags$h4("Finding Flux Tower Site IDs"),
        tags$p(
          "Use the AmeriFlux site search to look up valid tower IDs and metadata:"
        ),
        tags$p(
          tags$a(
            href = "https://ameriflux.lbl.gov/sites/site-search/",
            "AmeriFlux Site Search",
            target = "_blank"
          )
        ),
        tags$h4("What the app does"),
        tags$ul(
          tags$li("Downloads FLUXNET ONEFlux daily data via fluxnet-shuttle (when available)"),
          tags$li("Falls back to AmeriFlux BASE-BADM data if FLUXNET is unavailable"),
          tags$li("Normalizes daily GPP and fits user-defined response curves"),
          tags$li("Supports soil temperature, soil moisture, and air temperature")
        ),
        
        tags$h4("Local setup – macOS / Linux (Terminal)"),
        tags$p("You will need Python (v13.12) installed on your machine:"),
        tags$pre(
          '# make sure you have homebrew for mac
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew install python@3.12
brew install git'
        ),
        tags$p("Set virtual environment and install shuttle"),
        tags$pre(
'python3.12 -m venv PATH/TO/APPLICATION/.venvs
source PATH/TO/APPLICATION/.venvs/bin/activate
python -m pip install pandas numpy
python -m pip install git+https://github.com/fluxnet/shuttle.git

fluxnet-shuttle --version'
        ),
        
        tags$h4("Local setup – Windows (Cammand Prompt, not Powershell)"),
        tags$p("You will need Python (v13.12) installed on your machine:"),
        tags$pre('winget install -e --id Python.Python.3.12 --scope machine
# restart powershell to be able to use python

winget install -e --id Git.Git --scope machine'),
        tags$p("Set virtual environment and install shuttle"),
        tags$pre(
          'python -m venv PATH\\TO\\APPLICATION\\.venvs
PATH\\TO\\APPLICATION\\.venvs\\bin\\activate.bat

#ensure you have git installed
pip install pandas numpy
pip install git+https://github.com/fluxnet/shuttle.git

fluxnet-shuttle --version'
        ),
        
        tags$p(
          tags$strong("Note: "),
          "Python 3.11–3.12 is recommended. Python ≥3.13 is currently not ",
          "compatible with fluxnet-shuttle."
        ),
        tags$h4("Installing amerifluxr"),
        tags$p("The amerifluxr package is no longer hosted on CRAN, so you will need to download and install the latest release from github using devtools"),
        tags$p("For windows users you will need RTools installed to compile devtools packages:"),
        tags$a(
          href = "https://cran.r-project.org/bin/windows/Rtools/",
          "Download the latest RTools for Windows",
          target = "_blank"
        ),
        tags$h4(),
        tags$p("R code: run before you start the app"),
        tags$pre(
          'if(!require(devtools)){install.packages("devtools")}
devtools::install_github("chuhousen/amerifluxr")'
        ),
        
        tags$p(
          "If FLUXNET Shuttle cannot be executed, the app will automatically ",
          "use AmeriFlux BASE-BADM data instead."
        ),
        tags$p("When you open RStudio ensure you are in the virtual environment that was created above. If not rerun the below code in the Rstudio terminal"),
        tags$pre('
# Mac
/Users/%Username%/venvs/fluxnet/bin/activate
# Windows
C:\\%Username%\\venvs\\fluxnet\\Scripts\\activate')
      )
    )
  })
  
  observeEvent(input$load_data, {
    
    withProgress(message = "Loading site data...", value = 0, {
      
      out_dir <- tempdir()
      
      df <- tryCatch({
        
        incProgress(0.2, "Attempting FLUXNET Shuttle")
        
        if (is.null(snapshot_file())) {
          snapshot_file(fluxnet_listall(out_dir))
        }
        
        csv <- fluxnet_download_site(
          #"/var/folders/q0/fbwcnyxj3_q3bk3b497qmmkh0000gq/T//RtmpFJ5ytR/AMF_CA-Ca1_FLUXNET_FLUXMET_DD_1997-2010_v1.3_r1.csv",
          snapshot_file(),
          #"CA-Ca1",
          input$site_id,
          out_dir
        )
        
        data_source("FLUXNET-ONEFlux")
        read_fluxnet_daily(csv)
        
      }, error = function(e) {
        
        incProgress(0.5, "FLUXNET unavailable, using AmeriFlux BASE")
        
        data_source("AmeriFlux BASE-BADM")
        
        load_ameriflux_base(
          input$site_id,
          #site_id = "CA-Ca1",
          input$user_id,
          #user_id = "jlamping",
          input$user_email
          #user_email = "jlamping@uoregon.edu"
        )
      })
      
      incProgress(0.7, "Normalizing GPP")
      
      gpp_min <- min(df$GPP, na.rm = TRUE)
      gpp_max <- max(df$GPP, na.rm = TRUE)
      
      df <- df %>%
        mutate(
          rel_gpp = (GPP - gpp_min) / (gpp_max - gpp_min),
          ENV_VAR = case_when(
            input$curve_type == "Moisture" ~ SWC,
            input$curve_type == "Air Temperature" ~ TA,
            TRUE ~ TS
          )
        ) %>%
        filter(!is.na(ENV_VAR), !is.na(rel_gpp))
      
      site_data(df)
      
      output$status <- renderText({
        paste("Data source:", data_source())
      })
      
      incProgress(1, "Done")
    })
  })
  
  observeEvent(input$fit_button, {
    
    df <- site_data()
    if (is.null(df)) return()
    
    x_range <- if (input$curve_type == "Moisture") {
      seq(-0.1, 0.6, length.out = 500)
    } else {
      seq(-5, 60, length.out = 500)
    }
    
    fit_curve <- tibble(
      x = x_range,
      y = response_function(
        x_range,
        input$coef_1,
        input$coef_2,
        input$coef_3,
        input$coef_4
      )
    )
    
    p <- ggplot(df, aes(x = ENV_VAR, y = rel_gpp)) +
      geom_point(alpha = 0.4, color = "forestgreen") +
      geom_line(
        data = fit_curve,
        aes(x = x, y = y),
        color = "red",
        linewidth = 1.2
      ) +
      labs(
        title = paste(
          input$curve_type,
          "GPP Response –",
          input$site_id,
          "(",
          data_source(),
          ")"
        ),
        x = input$curve_type,
        y = "Relative GPP (0–1)"
      ) +
      theme_minimal()
    
    plot_obj(p)
    
    output$curve_plot <- renderPlot(p)
    
    output$coef_table <- renderTable({
      tibble(
        Coefficient = c("coef_1", "coef_2", "coef_3", "coef_4"),
        Value = c(input$coef_1, input$coef_2, input$coef_3, input$coef_4)
      )
    })
  })
  
  output$download_data <- downloadHandler(
    filename = function() {
      paste0(
        "GPP_processed_",
        input$site_id,
        "_",
        Sys.Date(),
        ".csv"
      )
    },
    content = function(file) {
      df <- site_data()
      if (is.null(df)) {
        stop("No data available to download.")
      }
      readr::write_csv(df, file)
    }
  )
  
  output$download_plot <- downloadHandler(
    filename = function() {
      paste0("GPP_Response_", input$site_id, ".png")
    },
    content = function(file) {
      ggsave(file, plot = plot_obj(), width = 8, height = 6, dpi = 300)
    }
  )
}

# ============================================================
# Run app
# ============================================================

shinyApp(ui = ui, server = server)