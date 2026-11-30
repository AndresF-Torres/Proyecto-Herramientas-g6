# Desde la raíz del repositorio: Rscript shiny/pruebas/verificar_mapa.R.
verificar.mapa <- function() {
  directorio <- getwd()
  on.exit(setwd(directorio), add = TRUE)
  if (file.exists(file.path("shiny", "R", "mapa.R"))) setwd("shiny")

  source("R/datos.R", local = TRUE)
  source("R/mapa.R", local = TRUE)

  cartografia <- cargar_cartografia(datos$paises)
  imputaciones <- data.frame(Pais = datos$imputados$Pais, datos$marcas, check.names = FALSE)

  stopifnot(
    nrow(cartografia$anclas) == 123L,
    !anyDuplicated(cartografia$anclas$Codigo),
    all(is.finite(cartografia$anclas$lng)),
    all(is.finite(cartografia$anclas$lat)),
    all(datos$paises$Codigo %in% cartografia$mapa$Codigo),
    all(file.exists(file.path("www", "flags", paste0(tolower(datos$paises$ISO2), ".svg"))))
  )

  # Verifica que los territorios pequeños clave estén asociados a su propia
  # geometría y a un punto dentro de la región geográfica correspondiente.
  verificar_ancla <- function(codigo, lng, lat) {
    ancla <- cartografia$anclas[cartografia$anclas$Codigo == codigo, ]
    stopifnot(nrow(ancla) == 1L, abs(ancla$lng - lng) < 0.2, abs(ancla$lat - lat) < 0.2)
  }
  verificar_ancla("LUX", 6.08, 49.73)
  verificar_ancla("BMU", -64.76, 32.30)
  verificar_ancla("MAC", 113.56, 22.13)

  # El fondo existe antes de la primera actualización y no usa teselas remotas.
  mapa <- crear_mapa(cartografia)
  metodos_base <- vapply(mapa$x$calls, function(llamada) llamada$method, character(1))
  stopifnot("addPolygons" %in% metodos_base, !"addTiles" %in% metodos_base)

  construir_podio <- function(ranking) {
    top <- head(ranking, 3)
    top$Puesto <- seq_len(nrow(top))
    top[indicadores$variable] <- datos$imputados[
      match(top$Pais, datos$imputados$Pais), indicadores$variable
    ]
    top
  }

  # Se interceptan los mensajes que leafletProxy transmite a Leaflet en Shiny.
  enviadas <- list()
  sesion <- list(sendCustomMessage = function(nombre, mensaje) {
    stopifnot(nombre == "leaflet-calls")
    enviadas[[length(enviadas) + 1L]] <<- mensaje$calls[[1]]
  })
  proxy <- leaflet::leafletProxy("mapa", sesion, deferUntilFlush = FALSE)
  for (perfil in names(escenarios)) {
    enviadas <- list()
    top <- construir_podio(escenarios[[perfil]])
    invisible(actualizar_mapa(proxy, top, cartografia, indicadores, imputaciones))

    stopifnot(identical(vapply(enviadas, function(llamada) llamada$method, character(1)),
      c(rep("clearGroup", 3), "addPolygons", "addCircleMarkers", "addMarkers")
    ))
    marcadores <- enviadas[[6]]$args
    stopifnot(
      identical(marcadores[[4]], top$Codigo),
      all(lengths(marcadores[1:2]) == 3L),
      all(grepl("Puntuación TOPSIS", marcadores[[7]], fixed = TRUE))
    )
    message(perfil, " · ", paste(top$Nombre, collapse = ", "))
  }

  enviadas <- list()
  nulos <- setNames(rep(0, nrow(indicadores)), indicadores$variable)
  invisible(actualizar_mapa(proxy, construir_podio(calcular.ranking(nulos)), cartografia,
                             indicadores, imputaciones))
  stopifnot(identical(vapply(enviadas, function(llamada) llamada$method, character(1)),
                      rep("clearGroup", 3)))
  message("Cartografía verificada para 123 destinos. Capas retiradas con pesos nulos.")
}

verificar.mapa()
