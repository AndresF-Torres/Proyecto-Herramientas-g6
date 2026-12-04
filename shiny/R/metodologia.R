# Tercera pestaña. Los gráficos describen la muestra filtrada antes de imputar.
formato_aed <- function(x, decimales = 2) {
  formatC(x, format = "f", digits = decimales, big.mark = ".", decimal.mark = ",")
}

metodologia_ui <- function(datos, indicadores) {
  cifras <- datos$resumen
  opciones <- stats::setNames(indicadores$variable, indicadores$detalle)

  tarjeta <- function(valor, etiqueta) {
    shiny::tags$div(class = "lm-met-cifra",
      shiny::tags$strong(valor), shiny::tags$span(etiqueta)
    )
  }

  etapas <- c("Integración de datos", "Filtrado", "Análisis exploratorio",
              "Imputación KNN", "Ponderación de indicadores", "TOPSIS", "Ranking")
  iconos <- c("database", "funnel", "bar-chart", "diagram-3", "sliders",
              "bullseye", "list-ol")

  bslib::nav_panel(
    "Datos y metodología", value = "metodologia",
    shiny::tags$main(class = "lm-shell lm-metodologia",
      shiny::tags$header(class = "lm-met-encabezado",
        shiny::tags$h1("Datos y metodología"),
        shiny::tags$p(class = "lm-muted",
          "Explora los valores observados y el proceso que da origen a la clasificación.")
      ),
      shiny::tags$section(class = "lm-met-cifras", `aria-label` = "Cobertura de los datos",
        tarjeta(cifras[["inicial"]], "Países y territorios iniciales"),
        tarjeta(cifras[["excluidos"]], "Países y territorios excluidos"),
        tarjeta(cifras[["analizados"]], "Países y territorios analizados"),
        tarjeta(paste(cifras[["faltantes.antes"]], "→", cifras[["faltantes.despues"]]),
                "Faltantes antes y después de KNN"),
        tarjeta(cifras[["indicadores"]], "Indicadores"),
        tarjeta(cifras[["vecinos"]], "Vecinos en KNN")
      ),
      shiny::tags$section(class = "lm-panel lm-met-panel", `aria-labelledby` = "lm-met-proceso",
        shiny::tags$h2(id = "lm-met-proceso", class = "lm-section-title", "Proceso metodológico"),
        shiny::tags$ol(class = "lm-met-flujo",
          Map(function(etapa, icono) {
            shiny::tags$li(bsicons::bs_icon(icono), shiny::tags$span(etapa))
          }, etapas, iconos)
        ),
        shiny::tags$div(class = "lm-met-detalles",
          shiny::tags$details(
            shiny::tags$summary("Integración, filtro e imputación"),
            shiny::tags$p(sprintf(paste(
              "La lista de IQAir 2024 define la cobertura inicial. Las fuentes se unen por identificadores",
              "geográficos y se excluyen los países y territorios con %s o más indicadores faltantes."
            ), datos$excluir.desde.na)),
            shiny::tags$p(
              sprintf(paste(
                "KNN estima cada valor faltante mediante el promedio de %s vecinos con datos observados.",
                "La distancia euclidiana se ajusta por el número de indicadores compartidos",
                "tras estandarizarlos. Se exigen al menos %s indicadores comunes y la búsqueda usa",
                "únicamente valores observados."
              ), cifras[["vecinos"]], datos$min.comunes)
            )
          ),
          shiny::tags$details(
            shiny::tags$summary("Ponderación y puntuación TOPSIS"),
            shiny::tags$p(
              "Cada peso se divide entre la suma de los pesos seleccionados. Los criterios con",
              "peso cero se excluyen del cálculo. Se favorecen un PIB per cápita, una esperanza de",
              "vida y una escolaridad mayores, así como menores niveles de PM2.5, homicidios,",
              "desempleo, costo de vida y alquiler."
            ),
            shiny::tags$p(
              "TOPSIS normaliza y pondera los criterios para comparar la distancia de cada",
              "alternativa respecto del ideal y del antiideal. Una puntuación más alta indica",
              "mayor cercanía relativa al ideal bajo los pesos elegidos."
            )
          ),
          shiny::tags$details(
            shiny::tags$summary("Ver los valores imputados"),
            metodologia_imputaciones(datos, indicadores)
          )
        )
      ),
      shiny::tags$section(class = "lm-panel lm-met-panel", `aria-labelledby` = "lm-met-aed",
        shiny::tags$h2(id = "lm-met-aed", class = "lm-section-title", "Análisis exploratorio"),
        shiny::tags$p(class = "lm-muted",
          "Se usan los valores observados de los países y territorios retenidos después del filtro.",
          "Cada entidad aporta una observación con el mismo peso."
        ),
        shiny::tags$div(class = "lm-met-distribucion",
          shiny::selectInput("aed_variable", "Indicador de distribución", choices = opciones,
                             selected = "PIB.per.capita")
        ),
        shiny::tags$div(class = "lm-met-graficos",
          shiny::tags$article(
            shiny::tags$h3("Histograma"),
            plotly::plotlyOutput("aed_histograma", height = "250px")
          ),
          shiny::tags$article(
            shiny::tags$h3("Diagrama de caja"),
            plotly::plotlyOutput("aed_caja", height = "250px")
          )
        ),
        shiny::tags$div(class = "lm-met-tabla", tabindex = "0",
          `aria-label` = "Estadísticas descriptivas",
          shiny::tableOutput("aed_descriptivos")
        ),
        shiny::tags$p(class = "lm-muted lm-met-nota",
          "Los puntos fuera de los bigotes señalan valores a más de 1,5 rangos intercuartílicos.",
          "Estos valores siguen formando parte del análisis."
        ),
        shiny::tags$div(class = "lm-met-dispersion",
          shiny::tags$h3("Dispersión y correlación de Spearman"),
          shiny::tags$div(class = "lm-met-selectores",
            shiny::selectInput("aed_eje_x", "Eje horizontal", choices = opciones,
                               selected = "PIB.per.capita"),
            shiny::selectInput("aed_eje_y", "Eje vertical", choices = opciones,
                               selected = "Indice.costo.vida")
          ),
          shiny::uiOutput("aed_correlacion"),
          plotly::plotlyOutput("aed_dispersion", height = "340px"),
          shiny::tags$p(class = "lm-muted lm-met-nota",
            "Cada correlación se calcula con los países y territorios que tienen ambos valores observados.",
            "Spearman mide asociación entre rangos. La asociación por sí sola no demuestra causalidad."
          )
        )
      ),
      shiny::tags$div(class = "lm-met-referencias",
        shiny::tags$section(class = "lm-panel lm-met-panel", `aria-labelledby` = "lm-met-fuentes",
          shiny::tags$h2(id = "lm-met-fuentes", class = "lm-section-title", "Fuentes y bibliografía"),
          metodologia_fuentes()
        ),
        shiny::tags$section(class = "lm-panel lm-met-panel", `aria-labelledby` = "lm-met-limites",
          shiny::tags$h2(id = "lm-met-limites", class = "lm-section-title", "Limitaciones del estudio"),
          shiny::tags$ul(
            shiny::tags$li("La cobertura depende de la lista de IQAir y de la disponibilidad de datos. Las entidades excluidas quedan fuera del ranking."),
            shiny::tags$li("Se priorizan observaciones de 2024. Para algunos indicadores y países se usan observaciones anteriores."),
            shiny::tags$li("KNN produce estimaciones cuya precisión depende de la información compartida y la similitud con los vecinos."),
            shiny::tags$li("Los valores extremos influyen en las soluciones ideal y antiideal. Los indicadores asociados, como el costo de vida y el alquiler, pueden dar más peso conjunto a una misma dimensión."),
            shiny::tags$li("La clasificación es relativa a los indicadores y las preferencias elegidas. El PIB per cápita y los índices de precios no miden la asequibilidad para un presupuesto personal.")
          )
        )
      )
    )
  )
}

metodologia_fuentes <- function() {
  enlace <- function(url, texto) {
    shiny::tags$a(href = url, target = "_blank", rel = "noopener noreferrer", texto)
  }

  shiny::tagList(
    shiny::tags$ul(
      shiny::tags$li("IQAir (2025). Concentración de PM2.5.",
        enlace("https://www.iqair.com/world-air-quality-report", "2024 World Air Quality Report.")),
      shiny::tags$li("Our World in Data (2026). Tasa de homicidios de UNODC.",
        enlace("https://ourworldindata.org/grapher/homicide-rate-unodc", "Homicide rate per 100,000 population.")),
      shiny::tags$li("Banco Mundial. World Development Indicators.",
        enlace("https://data.worldbank.org/indicator/NY.GDP.PCAP.CD", "PIB per cápita (NY.GDP.PCAP.CD)"), ",",
        enlace("https://data.worldbank.org/indicator/SL.UEM.TOTL.ZS", "desempleo (SL.UEM.TOTL.ZS, estimación OIT)"), "y",
        enlace("https://data.worldbank.org/indicator/SP.DYN.LE00.IN", "esperanza de vida (SP.DYN.LE00.IN).")),
      shiny::tags$li("PNUD (2025). Años promedio de escolaridad, con procesamiento de Our World in Data.",
        enlace("https://hdr.undp.org/content/human-development-report-2025", "Human Development Report 2025.")),
      shiny::tags$li("Numbeo (2024). Índices de costo de vida y alquiler.",
        enlace("https://www.numbeo.com/cost-of-living/rankings_by_country_result.jsp?title=2024", "Cost of Living Index by Country 2024."))
    ),
    shiny::tags$details(class = "lm-met-bibliografia",
      shiny::tags$summary("Referencias adicionales del informe"),
      shiny::tags$ul(
        shiny::tags$li("Madanchian, M. y Taherdoost, H. (2023). A comprehensive guide to the TOPSIS method for multi-criteria decision making. Sustainable Social Development, 1(1), artículo 2220."),
        shiny::tags$li("OpenAI (2026). ChatGPT (GPT-6) [modelo de lenguaje grande]. Asistencia técnica de programación documentada por el grupo.")
      )
    )
  )
}

metodologia_imputaciones <- function(datos, indicadores) {
  marcas <- which(datos$marcas, arr.ind = TRUE)
  if (!nrow(marcas)) {
    return(shiny::tags$p("La base de análisis contiene únicamente valores observados."))
  }

  filas <- lapply(seq_len(nrow(marcas)), function(i) {
    fila <- marcas[i, "row"]
    columna <- marcas[i, "col"]
    variable <- colnames(datos$marcas)[columna]
    indicador <- indicadores[match(variable, indicadores$variable), ]
    pais <- datos$paises$Nombre[match(datos$imputados$Pais[[fila]], datos$paises$Pais)]

    shiny::tags$tr(shiny::tags$td(pais), shiny::tags$td(indicador$detalle),
                   shiny::tags$td(paste(formato_aed(datos$imputados[[variable]][fila]),
                                        indicador$unidad)))
  })

  shiny::tagList(
    shiny::tags$p(class = "lm-muted", "Estas estimaciones entran al cálculo TOPSIS."),
    shiny::tags$div(class = "lm-met-tabla", tabindex = "0", `aria-label` = "Valores imputados",
      shiny::tags$table(class = "table table-sm",
        shiny::tags$thead(shiny::tags$tr(shiny::tags$th(scope = "col", "País o territorio"),
                                       shiny::tags$th(scope = "col", "Indicador"),
                                       shiny::tags$th(scope = "col", "Valor imputado"))),
        shiny::tags$tbody(filas)
      )
    )
  )
}

# Conservar las unidades originales y usar el mismo estilo en los tres gráficos.
estilo_aed <- function(figura, titulo_x, titulo_y = "", ejes_y = list(),
                       margen = list(l = 64, r = 18, b = 54, t = 16)) {
  eje <- list(gridcolor = "#34445B", zerolinecolor = "#41536D",
              ticks = "outside", automargin = TRUE)
  figura <- plotly::layout(figura,
    paper_bgcolor = "transparent", plot_bgcolor = "transparent",
    font = list(family = "system-ui, sans-serif", color = "#DCE7F5", size = 12),
    hoverlabel = list(bgcolor = "#0B1728", bordercolor = "#41536D",
                      font = list(color = "#F2F7FD")),
    xaxis = utils::modifyList(eje, list(title = list(text = titulo_x, standoff = 12))),
    yaxis = utils::modifyList(eje,
      utils::modifyList(list(title = list(text = titulo_y, standoff = 12)), ejes_y)),
    margin = margen, separators = ",.", showlegend = FALSE, dragmode = "zoom"
  )
  plotly::config(figura, displayModeBar = FALSE, responsive = TRUE, locale = "es")
}

metodologia_server <- function(input, output, session, datos, indicadores) {
  observados <- datos$observados
  nombres <- datos$paises$Nombre[match(observados$Pais, datos$paises$Pais)]

  nombre_eje <- function(variable) {
    indicador <- indicadores[match(variable, indicadores$variable), ]
    paste0(indicador$detalle, " (", indicador$unidad, ")")
  }

  seleccion_distribucion <- shiny::reactive({
    variable <- input$aed_variable
    shiny::req(variable %in% indicadores$variable)
    disponibles <- !is.na(observados[[variable]])
    shiny::validate(shiny::need(any(disponibles), "Este indicador no tiene valores observados."))
    list(valores = observados[[variable]][disponibles], nombres = nombres[disponibles],
         faltantes = sum(!disponibles), eje = nombre_eje(variable))
  })

  output$aed_descriptivos <- shiny::renderTable({
    seleccion <- seleccion_distribucion()
    valores <- seleccion$valores
    cuartiles <- stats::quantile(valores, c(0.25, 0.75), names = FALSE)

    data.frame(
      Observados = length(valores),
      Faltantes = paste0(seleccion$faltantes, " (", formato_aed(
        100 * seleccion$faltantes / nrow(observados), 1), " %)"),
      Media = formato_aed(mean(valores)),
      Mediana = formato_aed(stats::median(valores)),
      Mínimo = formato_aed(min(valores)),
      Q1 = formato_aed(cuartiles[1]),
      Q3 = formato_aed(cuartiles[2]),
      Máximo = formato_aed(max(valores)),
      check.names = FALSE
    )
  }, align = "r", striped = TRUE, width = "100%")

  output$aed_histograma <- plotly::renderPlotly({
    seleccion <- seleccion_distribucion()
    valores <- seleccion$valores
    extremos <- range(valores)
    if (diff(extremos) == 0) extremos <- extremos + c(-0.5, 0.5)
    cortes <- seq(extremos[1], extremos[2], length.out = 19)
    intervalos <- graphics::hist(valores, breaks = cortes, plot = FALSE, right = FALSE)
    tooltip <- paste0(formato_aed(head(intervalos$breaks, -1)), " – ",
                      formato_aed(tail(intervalos$breaks, -1)), "<br>",
                      intervalos$counts, " países y territorios")

    figura <- plotly::add_bars(plotly::plot_ly(), x = intervalos$mids, y = intervalos$counts,
      width = diff(intervalos$breaks), marker = list(color = "#2DD4BF",
        line = list(color = "#174654", width = 1)), text = tooltip, textposition = "none",
      hovertemplate = "%{text}<extra></extra>")
    estilo_aed(figura, seleccion$eje, "Países y territorios", list(rangemode = "tozero", dtick = 5))
  })

  output$aed_caja <- plotly::renderPlotly({
    seleccion <- seleccion_distribucion()
    valores <- seleccion$valores
    cuartiles <- stats::quantile(valores, c(0.25, 0.5, 0.75), names = FALSE)
    cercas <- cuartiles[c(1, 3)] + c(-1.5, 1.5) * (cuartiles[3] - cuartiles[1])
    tipicos <- valores >= cercas[1] & valores <= cercas[2]
    tooltip <- paste0("Q1 · ", formato_aed(cuartiles[1]), "<br>Mediana · ",
                      formato_aed(cuartiles[2]), "<br>Q3 · ", formato_aed(cuartiles[3]))

    figura <- plotly::plot_ly(type = "box", orientation = "h", y = "Muestra",
      q1 = cuartiles[1], median = cuartiles[2], q3 = cuartiles[3],
      lowerfence = min(valores[tipicos]), upperfence = max(valores[tipicos]),
      boxpoints = FALSE, fillcolor = "rgba(45,212,191,0.22)",
      line = list(color = "#5EEAD4", width = 2), text = tooltip,
      hovertemplate = "%{text}<extra></extra>")

    if (any(!tipicos)) {
      figura <- plotly::add_trace(figura, inherit = FALSE, type = "scatter", mode = "markers",
        x = valores[!tipicos], y = rep("Muestra", sum(!tipicos)),
        text = paste0(seleccion$nombres[!tipicos], "<br>",
                      formato_aed(valores[!tipicos])),
        marker = list(color = "#F4BC6A", size = 8),
        hovertemplate = "%{text}<extra></extra>")
    }

    estilo_aed(figura, seleccion$eje, ejes_y = list(showticklabels = FALSE, showgrid = FALSE),
               margen = list(l = 22, r = 18, b = 54, t = 16))
  })

  seleccion_pares <- shiny::reactive({
    x <- input$aed_eje_x
    y <- input$aed_eje_y
    shiny::req(x %in% indicadores$variable, y %in% indicadores$variable)
    shiny::validate(shiny::need(x != y, "Selecciona dos indicadores distintos."))
    pares <- stats::complete.cases(observados[, c(x, y)])
    shiny::validate(shiny::need(any(pares), "No hay observaciones compartidas para estos indicadores."))
    list(x = observados[[x]][pares], y = observados[[y]][pares], nombres = nombres[pares],
         eje_x = nombre_eje(x), eje_y = nombre_eje(y))
  })

  output$aed_correlacion <- shiny::renderUI({
    # La dispersión muestra la validación cuando ambos ejes son iguales.
    shiny::req(input$aed_eje_x != input$aed_eje_y)
    pares <- seleccion_pares()
    n <- length(pares$x)
    calculable <- n >= 3 && diff(range(pares$x)) > 0 && diff(range(pares$y)) > 0
    rho <- if (calculable) formato_aed(stats::cor(pares$x, pares$y, method = "spearman"), 3) else "sin estimación"

    shiny::tags$div(class = "lm-met-spearman",
      shiny::tags$strong(paste("Spearman ρ =", rho)),
      shiny::tags$span(paste(n, "pares observados"))
    )
  })

  output$aed_dispersion <- plotly::renderPlotly({
    pares <- seleccion_pares()
    tooltip <- paste0(pares$nombres, "<br>", pares$eje_x, " · ", formato_aed(pares$x),
                      "<br>", pares$eje_y, " · ", formato_aed(pares$y))
    figura <- plotly::plot_ly(type = "scatter", mode = "markers", x = pares$x, y = pares$y,
      text = tooltip, hovertemplate = "%{text}<extra></extra>",
      marker = list(color = "#2DD4BF", opacity = 0.8, size = 8,
                    line = list(color = "#0B1728", width = 1)))
    estilo_aed(figura, pares$eje_x, pares$eje_y)
  })
}
