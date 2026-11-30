# Los códigos ISO identifican las selecciones. La interfaz usa nombres en español.
interfaz_comparacion <- function() {
  paises <- datos$paises[order(datos$paises$Nombre), ]
  iniciales <- unique(c("CRI", head(escenarios$Equilibrado$Codigo, 3)))

  shiny::tags$main(
    class = "lm-shell lm-comparacion",
    shiny::tags$section(
      class = "lm-panel lm-comp-seleccion",
      shiny::tags$div(
        shiny::tags$h1(class = "lm-section-title", "Compara países"),
        shiny::tags$p(class = "lm-muted", "Explora dos o tres destinos con tus preferencias actuales.")
      ),
      shiny::tags$div(
        class = "lm-comp-filtros",
        shiny::selectizeInput(
          "comp_paises", "Países o territorios",
          choices = stats::setNames(paises$Codigo, paises$Nombre),
          selected = head(iniciales, 3), multiple = TRUE,
          options = list(
            maxItems = 3, placeholder = "Busca por nombre",
            plugins = list(list(name = "remove_button", options = list(title = "Quitar país")))
          )
        ),
        shiny::actionButton(
          "comp_recomendados", "Costa Rica y recomendaciones",
          icon = shiny::icon("location-crosshairs"),
          class = "lm-comp-atajo"
        )
      )
    ),
    shiny::uiOutput("comp_posiciones"),
    shiny::tags$section(
      class = "lm-panel",
      shiny::tags$h2(class = "lm-section-title", "Indicadores en sus unidades originales"),
      shiny::uiOutput("comp_valores"),
      shiny::tags$p(class = "lm-muted lm-comp-nota",
                    shiny::tags$strong("†"), " Valor estimado mediante imputación KNN.")
    ),
    shiny::tags$div(
      class = "lm-comp-graficos",
      shiny::tags$section(
        class = "lm-panel",
        shiny::tags$h2(class = "lm-section-title", "Perfil de indicadores"),
        shiny::tags$p(
          class = "lm-muted",
          paste0("Cada indicador se lleva a una escala de 0 a 1 con su mínimo y máximo entre los ",
                 nrow(paises), " países y territorios."),
          "La escala se invierte para los criterios que se minimizan. Un valor mayor siempre es más favorable. TOPSIS usa su propia normalización."
        ),
        plotly::plotlyOutput("comp_perfil", height = "360px")
      ),
      shiny::tags$section(
        class = "lm-panel",
        shiny::tags$h2(class = "lm-section-title", "Posición por escenario"),
        shiny::tags$p(class = "lm-muted",
                      "Las líneas muestran cuánto cambia la posición de cada destino al cambiar de escenario. Los primeros lugares están arriba."),
        plotly::plotlyOutput("comp_escenarios", height = "360px")
      )
    ),
    shiny::tags$section(
      class = "lm-panel",
      shiny::tags$h2(class = "lm-section-title", "Fortalezas y debilidades relativas"),
      shiny::tags$p(class = "lm-muted",
                    "Los dos indicadores más favorables y los dos menos favorables de cada destino en la escala del gráfico."),
      shiny::uiOutput("comp_fortalezas")
    ),
    shiny::tags$section(
      class = "lm-panel",
      shiny::tags$h2(class = "lm-section-title", "Ranking completo"),
      shiny::tags$p(class = "lm-muted",
                    "La columna Cambio indica cuántas posiciones gana (+) o pierde (−) cada país frente al escenario equilibrado."),
      DT::DTOutput("comp_ranking")
    )
  )
}

# La transformación min–max se calcula con todos los países, aunque se
# muestren dos o tres. Se calcula una vez por sesión y se mantiene fija.
normalizar_para_comparar <- function() {
  valores <- datos$imputados[, indicadores$variable, drop = FALSE]
  normalizados <- lapply(seq_len(nrow(indicadores)), function(i) {
    columna <- valores[[i]]
    extremos <- range(columna)
    amplitud <- diff(extremos)
    if (amplitud == 0) {
      return(rep(0.5, length(columna)))
    }

    if (indicadores$direccion[i] == "-") {
      return((extremos[2] - columna) / amplitud)
    }
    (columna - extremos[1]) / amplitud
  })

  stats::setNames(as.data.frame(normalizados), indicadores$variable)
}

servidor_comparacion <- function(input, output, session, ranking) {
  colores <- c("#5EEAD4", "#FBBF7A", "#A5B4FC")
  normalizados <- normalizar_para_comparar()
  paises <- datos$paises
  formato <- function(x, decimales = 2) {
    formatC(x, format = "f", digits = decimales, big.mark = ".", decimal.mark = ",")
  }
  eje <- list(
    color = "#cbd5e1", gridcolor = "#33475d", zerolinecolor = "#566c85",
    title = "", automargin = TRUE
  )
  estilo_grafico <- function(grafico, margen) {
    grafico <- plotly::layout(
      grafico,
      paper_bgcolor = "transparent", plot_bgcolor = "transparent",
      font = list(color = "#e2e8f0", family = "system-ui, sans-serif", size = 13),
      hoverlabel = list(bgcolor = "#263850", font = list(color = "#f8fafc")),
      legend = list(orientation = "h", x = 0, y = 1.10),
      separators = ",.",
      margin = margen
    )
    plotly::config(grafico, displayModeBar = FALSE, displaylogo = FALSE)
  }

  # Las fichas y la tabla general son los únicos resultados que usan ranking().
  seleccion <- shiny::reactive({
    codigos <- intersect(head(input$comp_paises, 3), paises$Codigo)
    shiny::validate(shiny::need(length(codigos) >= 2, "Selecciona al menos dos países o territorios."))
    match(codigos, paises$Codigo)
  })

  shiny::observeEvent(input$comp_recomendados, {
    actual <- ranking()
    if (!nrow(actual)) {
      shiny::showNotification("Asigna importancia a un indicador para obtener recomendaciones.", type = "message")
      return()
    }
    destinos <- unique(c("CRI", head(actual$Codigo, 3)))
    shiny::updateSelectizeInput(session, "comp_paises", selected = head(destinos, 3))
  })

  output$comp_posiciones <- shiny::renderUI({
    filas <- seleccion()
    actual <- ranking()
    posiciones <- match(paises$Codigo[filas], actual$Codigo)

    shiny::tags$div(
      class = "lm-comp-fichas",
      lapply(seq_along(filas), function(i) {
        pais <- paises[filas[i], ]
        posicion <- posiciones[i]
        shiny::tags$article(
          class = "lm-panel lm-comp-ficha", style = paste0("--lm-comp-acento:", colores[i]),
          shiny::tags$div(
            class = "lm-comp-pais",
            bandera_pais(pais$ISO2),
            shiny::tags$h3(pais$Nombre)
          ),
          if (is.na(posicion)) {
            shiny::tags$p(class = "lm-comp-nota lm-muted", "Asigna importancia a un indicador para ver su posición.")
          } else {
            shiny::tags$div(
              class = "lm-comp-cifras",
              shiny::tags$div(shiny::tags$strong(paste0("#", actual$Ranking[posicion])), shiny::tags$span("Posición actual")),
              shiny::tags$div(shiny::tags$strong(formato(actual$Puntaje.TOPSIS[posicion], 4)), shiny::tags$span("Puntuación TOPSIS"))
            )
          }
        )
      })
    )
  })

  output$comp_valores <- shiny::renderUI({
    filas <- seleccion()
    shiny::tags$div(
      class = "lm-comp-tabla-wrap", tabindex = "0", role = "region",
      "aria-label" = "Tabla de indicadores por país",
      shiny::tags$table(
        class = "lm-comp-tabla",
        shiny::tags$thead(
          shiny::tags$tr(
            shiny::tags$th(scope = "col", "Indicador"),
            shiny::tags$th(scope = "col", "Unidad"),
            lapply(paises$Nombre[filas], function(nombre) shiny::tags$th(scope = "col", nombre))
          )
        ),
        shiny::tags$tbody(
          lapply(seq_len(nrow(indicadores)), function(i) {
            variable <- indicadores$variable[i]
            shiny::tags$tr(
              shiny::tags$th(scope = "row", indicadores$detalle[i]),
              shiny::tags$td(class = "lm-muted", indicadores$unidad[i]),
              lapply(filas, function(fila) {
                marca <- datos$marcas[fila, variable]
                shiny::tags$td(
                  class = "lm-comp-numero", formato(datos$imputados[[variable]][fila]),
                  if (marca) shiny::tags$sup(title = "Valor imputado", "†")
                )
              })
            )
          })
        )
      )
    )
  })

  output$comp_perfil <- plotly::renderPlotly({
    filas <- seleccion()
    etiquetas <- indicadores$etiqueta
    grafico <- plotly::plot_ly()

    for (i in seq_along(filas)) {
      valores <- as.numeric(normalizados[filas[i], ])
      nombre <- paises$Nombre[filas[i]]
      texto <- paste0(nombre, " · ", etiquetas, "<br>", formato(valores))
      grafico <- plotly::add_bars(
        grafico, x = valores, y = etiquetas, name = nombre,
        orientation = "h", marker = list(color = colores[i]),
        text = texto, hovertemplate = "%{text}<extra></extra>", textposition = "none"
      )
    }

    grafico <- plotly::layout(
      grafico, barmode = "group",
      xaxis = utils::modifyList(eje, list(range = c(0, 1.02), dtick = 0.25, tickformat = ".2f")),
      yaxis = utils::modifyList(eje, list(categoryorder = "array", categoryarray = rev(etiquetas)))
    )
    estilo_grafico(grafico, list(l = 110, r = 13, b = 32, t = 52))
  })

  output$comp_escenarios <- plotly::renderPlotly({
    filas <- seleccion()
    grafico <- plotly::plot_ly()
    for (i in seq_along(filas)) {
      codigo <- paises$Codigo[filas[i]]
      posicion <- vapply(escenarios, function(escenario) {
        as.numeric(escenario$Ranking[match(codigo, escenario$Codigo)])
      }, numeric(1))
      nombre <- paises$Nombre[filas[i]]
      grafico <- plotly::add_trace(
        grafico, x = names(escenarios), y = posicion, name = nombre,
        type = "scatter", mode = "lines+markers",
        line = list(color = colores[i], width = 3),
        marker = list(color = colores[i], size = 9),
        hovertemplate = paste0(nombre, "<br>%{x} · Puesto %{y:.0f}<extra></extra>")
      )
    }

    n <- nrow(paises)
    marcas <- unique(c(1, seq(20, n, by = 20), n))
    grafico <- plotly::layout(
      grafico,
      xaxis = utils::modifyList(eje, list(type = "category", categoryorder = "array", categoryarray = names(escenarios))),
      yaxis = utils::modifyList(eje, list(range = c(n + 5, -3), tickvals = marcas, title = "Posición"))
    )
    estilo_grafico(grafico, list(l = 55, r = 28, b = 32, t = 52))
  })

  output$comp_fortalezas <- shiny::renderUI({
    filas <- seleccion()
    mostrar_indicadores <- function(fila, mejores) {
      orden <- order(as.numeric(normalizados[fila, ]), decreasing = mejores)
      shiny::tags$ul(lapply(head(orden, 2), function(i) {
        shiny::tags$li(
          indicadores$etiqueta[i],
          shiny::tags$span(class = "lm-muted", formato(normalizados[fila, i]))
        )
      }))
    }

    shiny::tags$div(
      class = "lm-comp-fichas",
      lapply(seq_along(filas), function(i) {
        fila <- filas[i]
        shiny::tags$article(
          class = "lm-comp-lectura", style = paste0("--lm-comp-acento:", colores[i]),
          shiny::tags$h3(paises$Nombre[fila]),
          shiny::tags$h4("Fortalezas"),
          mostrar_indicadores(fila, mejores = TRUE),
          shiny::tags$h4("Debilidades"),
          mostrar_indicadores(fila, mejores = FALSE)
        )
      })
    )
  })

  output$comp_ranking <- DT::renderDT({
    actual <- ranking()
    shiny::validate(shiny::need(nrow(actual) > 0, "Asigna importancia a un indicador para calcular el ranking."))

    tabla <- data.frame(
      "Posición" = actual$Ranking, "País o territorio" = actual$Nombre,
      "Puntuación TOPSIS" = actual$Puntaje.TOPSIS, "Cambio" = actual$Cambio,
      check.names = FALSE
    )
    widget <- DT::datatable(
      tabla, rownames = FALSE, selection = "none", class = "stripe hover",
      options = list(
        pageLength = 10, lengthMenu = c(10, 25, 50, nrow(paises)), stateSave = TRUE,
        scrollX = TRUE, order = list(list(0, "asc")),
        language = list(
          search = "Buscar", lengthMenu = "Mostrar _MENU_ destinos",
          info = "_START_–_END_ de _TOTAL_ destinos", infoEmpty = "0 destinos",
          infoFiltered = "(de _MAX_ en total)", zeroRecords = "No hay destinos que coincidan.",
          paginate = list(previous = "Anterior", "next" = "Siguiente")
        ),
        columnDefs = list(
          list(className = "dt-right", targets = c(0, 2, 3)),
          list(
            targets = 3,
            render = DT::JS("function(value, type) { return type === 'display' && value > 0 ? '+' + value : value; }")
          )
        )
      )
    )
    DT::formatRound(widget, "Puntuación TOPSIS", digits = 4, dec.mark = ",")
  })
}
