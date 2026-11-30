# Desde la raíz del proyecto: Rscript shiny/pruebas/verificar_comparacion.R

verificar_comparacion <- function() {
  if (!file.exists("shiny/R/comparacion.R")) {
    stop("Ejecuta esta prueba desde la raíz del repositorio.")
  }
  directorio <- getwd()
  on.exit(setwd(directorio), add = TRUE)
  setwd("shiny")
  source("R/datos.R", local = TRUE, encoding = "UTF-8")
  source("R/mapa.R", local = TRUE, encoding = "UTF-8")
  source("R/comparacion.R", local = TRUE, encoding = "UTF-8")

  normalizados <- normalizar_para_comparar()
  stopifnot(
    inherits(interfaz_comparacion(), "shiny.tag"),
    identical(dim(normalizados), c(nrow(datos$paises), nrow(indicadores))),
    all(normalizados >= 0 & normalizados <= 1),
    all(vapply(normalizados, min, numeric(1)) == 0),
    all(vapply(normalizados, max, numeric(1)) == 1)
  )
  for (i in seq_len(nrow(indicadores))) {
    sentido <- if (indicadores$direccion[i] == "-") -1 else 1
    stopifnot(identical(order(normalizados[[i]]), order(sentido * datos$imputados[[indicadores$variable[i]]])))
  }

  # Emplea la base y escenarios reales y permite alternar el caso sin pesos.
  servidor <- function(input, output, session) {
    ranking <- shiny::reactive({
      if (isTRUE(input$cero)) {
        return(calcular.ranking(perfiles$Equilibrado * 0))
      }
      escenarios$Equilibrado
    })
    servidor_comparacion(input, output, session, ranking)
  }
  shiny::testServer(servidor, {
    session$setInputs(comp_paises = c("CRI", "LUX", "BMU"))
    stopifnot(
      grepl("Costa Rica", output$comp_posiciones$html),
      grepl("0,7878", output$comp_posiciones$html),
      grepl("flags/cr.svg", output$comp_posiciones$html, fixed = TRUE),
      grepl("PIB per cápita", output$comp_valores$html),
      grepl("†", output$comp_valores$html),
      grepl("Bermudas", output$comp_perfil),
      grepl("Bermudas", output$comp_escenarios),
      grepl("Fortalezas", output$comp_fortalezas$html),
      grepl("Debilidades", output$comp_fortalezas$html),
      grepl("Puntuación TOPSIS", output$comp_ranking)
    )
    session$setInputs(comp_paises = c("CRI", "NOR"))
    stopifnot(grepl("Noruega", output$comp_posiciones$html))
    session$setInputs(cero = TRUE)
    stopifnot(
      grepl("Asigna importancia", output$comp_posiciones$html),
      grepl("Asigna importancia", tryCatch(output$comp_ranking, error = conditionMessage)),
      grepl("PIB per cápita", output$comp_valores$html)
    )
    session$setInputs(comp_paises = "CRI")
    stopifnot(grepl("Selecciona al menos dos", tryCatch(output$comp_posiciones, error = conditionMessage)))
  })
  message("OK — comparación de dos y tres destinos, gráficos, imputaciones, ranking y estados vacíos.")
}

verificar_comparacion()
