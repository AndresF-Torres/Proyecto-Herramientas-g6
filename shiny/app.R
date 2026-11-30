# Punto de entrada de LifeMatch. Las bases se cargan una vez al iniciar R.
library(shiny)
library(bslib)

source("R/datos.R", local = TRUE, encoding = "UTF-8")
source("R/mapa.R", local = TRUE, encoding = "UTF-8")
source("R/exploracion.R", local = TRUE, encoding = "UTF-8")
source("R/comparacion.R", local = TRUE, encoding = "UTF-8")
source("R/metodologia.R", local = TRUE, encoding = "UTF-8")

cartografia <- cargar_cartografia(datos$paises)

ui <- page_navbar(
  title = tags$span(
    class = "lm-brand",
    tags$span(class = "lm-brand-icon", bsicons::bs_icon("compass")),
    "LifeMatch"
  ),
  window_title = "LifeMatch — Encuentra tu lugar en el mundo",
  id = "pestana",
  lang = "es",
  fillable = FALSE,
  theme = bs_theme(
    version = 5, bootswatch = "darkly",
    bg = "#0B1728", fg = "#E9EFF8", primary = "#14B8A6",
    base_font = font_collection("system-ui", "Segoe UI", "sans-serif")
  ),
  navbar_options = navbar_options(bg = "#0D1929", theme = "dark", underline = FALSE),
  header = tags$head(
    tags$meta(name = "description", content = "Explora los países que mejor encajan con tus prioridades."),
    tags$link(rel = "stylesheet", href = "estilos.css"),
    tags$link(rel = "stylesheet", href = "mapa.css"),
    tags$link(rel = "stylesheet", href = "comparacion.css"),
    tags$link(rel = "stylesheet", href = "metodologia.css")
  ),
  nav_panel("Explora el mundo", exploracion_ui(), value = "explora"),
  nav_panel("Compara países", interfaz_comparacion(), value = "compara"),
  metodologia_ui(datos, indicadores)
)

server <- function(input, output, session) {
  # El ranking calculado con los pesos actuales se comparte entre pestañas.
  ranking <- servidor_exploracion(input, output, session, cartografia)
  servidor_comparacion(input, output, session, ranking)
  metodologia_server(input, output, session, datos, indicadores)
}

shinyApp(ui = ui, server = server)
