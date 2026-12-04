ids_pesos <- function() paste0("peso_", indicadores$variable)
medallas <- c("Oro", "Plata", "Bronce")
clases_medallas <- c("oro", "plata", "bronce")

formato_puntaje <- function(valor) {
  formatC(valor, format = "f", digits = 4, decimal.mark = ",")
}

exploracion_ui <- function() {
  controles <- lapply(seq_len(nrow(indicadores)), function(i) {
    variable <- indicadores$variable[i]
    id <- ids_pesos()[i]
    div(
      class = "lm-weight",
      div(
        class = "lm-weight-heading",
        tags$label(
          `for` = id, bsicons::bs_icon(indicadores$icono[i]), indicadores$etiqueta[i]
        ),
        textOutput(paste0("detalle_", variable), inline = TRUE)
      ),
      sliderInput(
        id, label = NULL, min = 0, max = 10, step = 1,
        value = unname(perfiles$Equilibrado[variable]), ticks = FALSE
      )
    )
  })

  tags$main(
    class = "lm-shell lm-explore",
    div(
      class = "lm-intro",
      div(
        tags$h1("Encuentra tu lugar ", tags$span("en el mundo")),
        tags$p("Cada persona valora cosas distintas. Ajusta tus prioridades y descubre tus tres mejores destinos.")
      ),
      div(
        class = "lm-coverage",
        bsicons::bs_icon("globe2"),
        tags$span(tags$strong(nrow(datos$paises)), " países y territorios")
      )
    ),
    div(
      class = "lm-explore-grid",
      tags$aside(
        class = "lm-panel lm-preferences", `aria-labelledby` = "titulo-preferencias",
        div(
          class = "lm-panel-title",
          bsicons::bs_icon("sliders"),
          tags$h2(id = "titulo-preferencias", "Tus prioridades")
        ),
        div(
          class = "lm-profiles",
          radioButtons(
            "perfil", "Perfil de ponderación", choices = c(names(perfiles), "Personalizado"),
            selected = "Equilibrado", inline = TRUE
          )
        ),
        div(
          class = "lm-weight-scale",
          tags$small("0 · Sin importancia"), tags$small("10 · Máxima")
        ),
        controles,
        actionButton(
          "restablecer", "Restablecer ponderaciones",
          icon = icon("rotate-left"), class = "lm-reset"
        )
      ),
      tags$section(
        class = "lm-results", `aria-label` = "Resultados",
        div(
          class = "lm-panel lm-map-panel",
          div(
            class = "lm-map-header lm-panel-title",
            bsicons::bs_icon("geo-alt"),
            tags$h2("Mapa de recomendaciones")
          ),
          div(
            class = "lm-map-frame",
            leaflet::leafletOutput("mapa", height = "100%"),
            div(class = "lm-map-notice", role = "status", uiOutput("aviso_mapa"))
          ),
          div(
            class = "lm-map-footer",
            div(
              class = "lm-medals",
              lapply(seq_along(medallas), function(i) {
                tags$span(
                  class = paste("lm-medal", clases_medallas[i]),
                  tags$i(`aria-hidden` = "true"), medallas[i]
                )
              })
            ),
            tags$span("Selecciona un marcador para ver sus indicadores.")
          )
        ),
        tags$section(
          class = "lm-podium", `aria-labelledby` = "titulo-podio",
          div(
            class = "lm-podium-heading",
            tags$h2(id = "titulo-podio", "Tus tres mejores destinos"),
            tags$span(class = "lm-muted", "Cambio frente al perfil equilibrado")
          ),
          uiOutput("podio"),
          tags$p(
            class = "lm-score-caption",
            "La puntuación TOPSIS expresa cercanía relativa al perfil ideal según tus prioridades."
          )
        )
      )
    )
  )
}

servidor_exploracion <- function(input, output, session, cartografia) {
  # Los deslizadores contienen valores enteros. TOPSIS recibe los pesos
  # normalizados y las columnas con peso cero quedan fuera del cálculo.
  pesos_controles <- reactive({
    valores <- lapply(ids_pesos(), function(id) input[[id]])
    req(all(lengths(valores) == 1L))
    setNames(as.numeric(unlist(valores)), indicadores$variable)
  })

  # Cuando se aplica un perfil, los deslizadores se actualizan en un lote.
  # Se espera su confirmación antes de interpretar un cambio como manual.
  perfil_activo <- reactiveVal("Equilibrado")
  pesos_enviados <- reactiveVal(NULL)

  aplicar_perfil <- function(nombre) {
    objetivo <- perfiles[[nombre]][indicadores$variable]
    perfil_activo(nombre)
    pesos_enviados(objetivo)
    for (i in seq_along(objetivo)) {
      id <- ids_pesos()[i]
      freezeReactiveValue(input, id)
      updateSliderInput(session, id, value = unname(objetivo[i]))
    }
  }

  observeEvent(input$perfil, {
    if (identical(input$perfil, "Personalizado")) {
      perfil_activo("Personalizado")
    } else if (!identical(input$perfil, perfil_activo())) {
      aplicar_perfil(input$perfil)
    }
  }, ignoreInit = TRUE)

  observeEvent(input$restablecer, {
    aplicar_perfil("Equilibrado")
    updateRadioButtons(session, "perfil", selected = "Equilibrado")
  })

  observe({
    actuales <- pesos_controles()
    objetivo <- pesos_enviados()
    if (!is.null(objetivo)) {
      if (isTRUE(all.equal(actuales, objetivo))) pesos_enviados(NULL)
      return(invisible(NULL))
    }
    nombre <- perfil_activo()
    if (nombre != "Personalizado" &&
        !isTRUE(all.equal(actuales, perfiles[[nombre]][names(actuales)]))) {
      perfil_activo("Personalizado")
      updateRadioButtons(session, "perfil", selected = "Personalizado")
    }
  })

  # Mientras el navegador sincroniza los controles, se usa el perfil completo.
  # Así el mapa no llega a mostrar un ranking con pesos de dos perfiles mezclados.
  pesos <- reactive({
    objetivo <- pesos_enviados()
    if (is.null(objetivo)) pesos_controles() else objetivo
  })
  normalizados <- reactive(normalizar.pesos(pesos()))
  ranking <- reactive(calcular.ranking(pesos()))

  for (variable in indicadores$variable) {
    local({
      criterio <- variable
      output[[paste0("detalle_", criterio)]] <- renderText({
        porcentaje <- if (sum(pesos()) > 0) normalizados()[criterio] * 100 else 0
        paste0(
          pesos()[criterio], "/10 · ",
          formatC(porcentaje, format = "f", digits = 1, decimal.mark = ","), " %"
        )
      })
    })
  }

  top <- reactive({
    primeras <- head(ranking(), 3)
    primeras$Puesto <- seq_len(nrow(primeras))
    valores <- datos$imputados[
      match(primeras$Pais, datos$imputados$Pais), indicadores$variable, drop = FALSE
    ]
    cbind(primeras, valores)
  })
  imputaciones <- data.frame(Pais = datos$imputados$Pais, datos$marcas, check.names = FALSE)

  output$mapa <- leaflet::renderLeaflet(crear_mapa(cartografia))
  observe({
    # leafletProxy cambia solo las capas del podio y conserva la vista.
    actualizar_mapa(
      leaflet::leafletProxy("mapa", session = session),
      top(), cartografia, indicadores, imputaciones
    )
  })

  output$aviso_mapa <- renderUI({
    if (sum(pesos()) == 0) {
      div(
        class = "lm-empty-map",
        bsicons::bs_icon("sliders"),
        tags$strong("Elige lo que más te importa"),
        tags$span("Sube al menos una ponderación para ver recomendaciones.")
      )
    }
  })

  output$podio <- renderUI({
    destinos <- top()
    if (!nrow(destinos)) return(NULL)

    div(
      class = "lm-podium-grid",
      lapply(seq_len(nrow(destinos)), function(i) {
        destino <- destinos[i, ]
        cambio <- destino$Cambio
        clase_cambio <- if (cambio > 0) "sube" else if (cambio < 0) "baja" else "igual"
        texto_cambio <- if (cambio > 0) {
          paste0("+", cambio, " ", if (cambio == 1) "puesto" else "puestos")
        } else if (cambio < 0) {
          paste0("−", abs(cambio), " ", if (cambio == -1) "puesto" else "puestos")
        } else {
          "Sin cambio"
        }

        tags$article(
          class = paste("lm-destination", clases_medallas[i]),
          div(
            class = "lm-destination-main",
            tags$span(class = "lm-position", paste0(destino$Ranking, "º")),
            bandera_pais(destino$ISO2),
            tags$h3(destino$Nombre)
          ),
          div(
            class = "lm-destination-details",
            tags$span(class = "lm-score", formato_puntaje(destino$Puntaje.TOPSIS), tags$small("TOPSIS")),
            tags$span(class = paste("lm-shift", clase_cambio), texto_cambio)
          )
        )
      })
    )
  })
  ranking
}
