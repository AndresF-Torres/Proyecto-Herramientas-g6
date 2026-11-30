# Desde la raíz del repositorio: Rscript shiny/pruebas/verificar_aplicacion.R
verificar_aplicacion <- function() {
  stopifnot(file.exists("shiny/app.R"))
  directorio <- getwd()
  on.exit(setwd(directorio), add = TRUE)
  setwd("shiny")

  codigo <- new.env()
  source("app.R", local = codigo, encoding = "UTF-8")
  maqueta <- htmltools::renderTags(codigo$ui)
  stopifnot(
    grepl("Explora el mundo", maqueta$html),
    grepl("Compara países", maqueta$html),
    grepl("Datos y metodología", maqueta$html)
  )

  # El cliente normalmente confirma en bloque los valores enviados por el
  # servidor. Aquí la sesión de prueba simula esa confirmación.
  simulacion <- shiny::MockShinySession$new()
  mensajes_entrada <- list()
  simulacion$sendInputMessage <- function(inputId, message) {
    mensajes_entrada[[inputId]] <<- message
  }
  shiny::testServer(codigo$server, session = simulacion, {
    asignar_controles <- function(pesos) {
      valores <- as.list(setNames(pesos, codigo$ids_pesos()))
      do.call(session$setInputs, valores)
    }
    leer_perfil_enviado <- function() {
      vapply(codigo$ids_pesos(), function(id) {
        as.numeric(mensajes_entrada[[id]]$value)
      }, numeric(1), USE.NAMES = FALSE)
    }

    session$setInputs(perfil = "Equilibrado")
    asignar_controles(codigo$perfiles$Equilibrado)
    stopifnot(
      identical(head(ranking()$Codigo, 3), c("LUX", "NOR", "IRL")),
      grepl("0,7878", output$podio$html),
      grepl("12,5 %", output$detalle_PM25, fixed = TRUE),
      grepl("Natural Earth", output$mapa, fixed = TRUE)
    )

    lideres <- c(Bienestar = "ISL", "Economía" = "BMU", Costos = "PAK")
    for (nombre in names(lideres)) {
      session$setInputs(perfil = nombre)
      valores <- codigo$perfiles[[nombre]]
      stopifnot(
        identical(leer_perfil_enviado(), unname(valores)),
        identical(ranking()$Codigo[1], lideres[[nombre]])
      )
      asignar_controles(valores)
      stopifnot(identical(ranking()$Codigo[1], lideres[[nombre]]))
    }

    personalizados <- codigo$perfiles$Costos
    personalizados["PM25"] <- 7
    asignar_controles(personalizados)
    stopifnot(
      identical(mensajes_entrada$perfil$value, "Personalizado"),
      identical(ranking(), codigo$calcular.ranking(personalizados)),
      grepl("25,9 %", output$detalle_PM25, fixed = TRUE)
    )

    asignar_controles(personalizados * 0)
    stopifnot(
      nrow(ranking()) == 0,
      is.null(output$podio),
      grepl("Sube al menos una ponderación", output$aviso_mapa$html),
      grepl("0,0 %", output$detalle_PM25, fixed = TRUE)
    )
    session$setInputs(restablecer = 1)
    stopifnot(
      identical(mensajes_entrada$perfil$value, "Equilibrado"),
      identical(leer_perfil_enviado(), unname(codigo$perfiles$Equilibrado))
    )
    asignar_controles(codigo$perfiles$Equilibrado)
    stopifnot(identical(ranking()$Codigo[1], "LUX"))

    session$setInputs(
      comp_paises = c("CRI", "BMU", "MAC"),
      aed_variable = "PM25", aed_eje_x = "PIB.per.capita", aed_eje_y = "Indice.costo.vida"
    )
    stopifnot(
      grepl("Costa Rica", output$comp_posiciones$html),
      grepl("Bermudas", output$comp_valores$html),
      grepl("0,854", output$aed_correlacion$html, fixed = TRUE),
      nchar(output$aed_histograma) > 100,
      nchar(output$aed_caja) > 100,
      nchar(output$aed_dispersion) > 100,
      grepl("123", output$aed_descriptivos)
    )
  })
  message("OK — aplicación integrada, perfiles, pesos normalizados, reinicio, mapa y pestañas.")
}
verificar_aplicacion()
