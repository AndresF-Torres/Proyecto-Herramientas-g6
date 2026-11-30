# Cartografía local. La posición del ranking se actualiza con leafletProxy,
# mientras que la capa de fondo permanece dibujada durante toda la sesión.
colores_podio <- c("#FFD700", "#C0C0C0", "#CD7F32")

cargar_cartografia <- function(paises) {
  cartografia <- readRDS(file.path("data", "cartografia.rds"))
  idx <- match(cartografia$mapa$Codigo, paises$Codigo)
  visibles <- !is.na(idx)
  cartografia$mapa$Nombre[visibles] <- paises$Nombre[idx[visibles]]

  cartografia$anclas <- cartografia$anclas[match(paises$Codigo, cartografia$anclas$Codigo), ]
  if (anyNA(cartografia$anclas)) {
    faltan <- paises$Nombre[is.na(cartografia$anclas$Codigo)]
    stop("Países sin coordenadas en la cartografía: ", paste(faltan, collapse = ", "))
  }
  cartografia$anclas$Nombre <- paises$Nombre
  cartografia
}

bandera_pais <- function(ISO2) {
  archivo <- paste0(tolower(ISO2), ".svg")
  shiny::tags$img(
    src = paste0("flags/", archivo), alt = "",
    width = 32, height = 24, class = "lm-bandera"
  )
}

crear_mapa <- function(cartografia) {
  # Los meridianos y paralelos dan contexto al hacer zoom sobre el océano.
  rejilla <- rbind(
    do.call(rbind, lapply(seq(-150, 150, 30), function(lng)
      data.frame(linea = paste0("m", lng), lng = lng, lat = seq(-80, 84, 2)))),
    do.call(rbind, lapply(seq(-60, 60, 30), function(lat)
      data.frame(linea = paste0("p", lat), lng = seq(-180, 180, 2), lat = lat)))
  )
  lineas <- lapply(split(rejilla[, c("lng", "lat")], rejilla$linea), function(linea) {
    sf::st_linestring(as.matrix(linea))
  })
  rejilla <- sf::st_sf(geometry = sf::st_sfc(lineas, crs = 4326))

  # La capa seleccionada se dibuja por encima del fondo, los halos debajo de
  # los marcadores y todos los elementos destacados por debajo de los popups.
  mapa <- leaflet::leaflet(options = leaflet::leafletOptions(
    minZoom = 0, maxZoom = 8, zoomSnap = 0.25, zoomDelta = 0.75,
    scrollWheelZoom = FALSE, attributionControl = TRUE
  )) |>
    leaflet::addMapPane("rejilla", zIndex = 300) |>
    leaflet::addMapPane("recomendados", zIndex = 425) |>
    leaflet::addMapPane("halos", zIndex = 435) |>
    leaflet::addPolylines(
      data = rejilla, color = "#55708B", weight = 0.65, opacity = 0.17,
      options = leaflet::pathOptions(pane = "rejilla", interactive = FALSE)
    ) |>
    leaflet::addPolygons(
      data = cartografia$mapa, layerId = ~Unidad, label = ~Nombre,
      labelOptions = leaflet::labelOptions(className = "lm-mapa-etiqueta", textsize = "12px"),
      color = "#52657C", weight = 0.72, opacity = 0.78,
      fillColor = "#26374A", fillOpacity = 1, smoothFactor = 0.65,
      options = leaflet::pathOptions(className = "lm-mapa-tierra"),
      highlightOptions = leaflet::highlightOptions(weight = 1.2, color = "#91A9BF")
    ) |>
    leaflet::addControl(
      html = 'Cartografía · <a href="https://www.naturalearthdata.com/" target="_blank" rel="noopener">Natural Earth</a>',
      position = "bottomright", className = "lm-mapa-fuente"
    ) |>
    leaflet::fitBounds(lng1 = -166, lat1 = -53, lng2 = 171, lat2 = 76)

  # Leaflet puede desplazar la vista para que las fichas cercanas al borde
  # superior se lean completas. JavaScript separa solo marcadores superpuestos.
  codigo <- paste(readLines(file.path("www", "mapa.js"), warn = FALSE, encoding = "UTF-8"),
                 collapse = "\n")
  htmlwidgets::onRender(mapa, codigo)
}

detalle_mapa <- function(fila, indicadores, imputaciones) {
  indicadores_html <- lapply(seq_len(nrow(indicadores)), function(i) {
    variable <- indicadores$variable[i]
    marcado <- !is.null(imputaciones) && isTRUE(imputaciones[fila$Pais == imputaciones$Pais, variable])
    shiny::tags$div(
      shiny::tags$dt(indicadores$detalle[i]),
      shiny::tags$dd(
        formatC(fila[[variable]], digits = 2, format = "f", big.mark = ".", decimal.mark = ","),
        indicadores$unidad[i], if (marcado) shiny::tags$sup("*")
      )
    )
  })
  posicion <- paste("Puesto", fila$Ranking)
  if (fila$Puesto != fila$Ranking) {
    posicion <- paste(posicion, "en el ranking ·", fila$Puesto, "en el podio")
  }
  shiny::tags$div(
    class = "lm-mapa-detalle",
    shiny::tags$div(
      class = "lm-mapa-detalle-encabezado",
      bandera_pais(fila$ISO2),
      shiny::tags$div(shiny::tags$strong(fila$Nombre), shiny::tags$small(posicion))
    ),
    shiny::tags$p(
      class = "lm-mapa-puntaje",
      "Puntuación TOPSIS",
      shiny::tags$b(formatC(fila$Puntaje.TOPSIS, format = "f", digits = 4, decimal.mark = ","))
    ),
    shiny::tags$dl(indicadores_html),
    if (!is.null(imputaciones) &&
        any(imputaciones[fila$Pais == imputaciones$Pais, indicadores$variable])) {
      shiny::tags$small("* Valor imputado por KNN.")
    }
  )
}

actualizar_mapa <- function(proxy, top, cartografia, indicadores, imputaciones = NULL) {
  proxy <- proxy |>
    leaflet::clearGroup("podio-poligonos") |>
    leaflet::clearGroup("podio-halos") |>
    leaflet::clearGroup("podio-marcadores")
  if (!nrow(top)) return(invisible(proxy))

  anclas <- cartografia$anclas[match(top$Codigo, cartografia$anclas$Codigo), ]
  stopifnot(!anyNA(anclas))
  colores <- colores_podio[top$Puesto]
  etiquetas <- lapply(seq_len(nrow(top)), function(i) {
    htmltools::HTML(as.character(shiny::tags$div(
      shiny::tags$strong(top$Nombre[i]), shiny::tags$br(),
      paste0("Puesto ", top$Ranking[i], " · TOPSIS ",
             formatC(top$Puntaje.TOPSIS[i], format = "f", digits = 4, decimal.mark = ","))
    )))
  })
  detalles <- vapply(seq_len(nrow(top)), function(i)
    as.character(detalle_mapa(top[i, ], indicadores, imputaciones)), character(1))
  etiquetas_op <- leaflet::labelOptions(
    className = "lm-mapa-etiqueta lm-mapa-etiqueta-podio", textsize = "12px"
  )
  popup_op <- leaflet::popupOptions(
    className = "lm-mapa-popup", maxWidth = 350, maxHeight = 245,
    autoPanPadding = c(12, 12)
  )

  poligonos <- cartografia$mapa[cartografia$mapa$Codigo %in% top$Codigo, ]
  if (nrow(poligonos)) {
    idx <- match(poligonos$Codigo, top$Codigo)
    proxy <- leaflet::addPolygons(
      proxy, data = poligonos, group = "podio-poligonos", layerId = ~paste0("podio-", Unidad),
      color = colores[idx], fillColor = colores[idx], fillOpacity = 0.6,
      weight = 1.35, opacity = 1, smoothFactor = 0.65,
      label = etiquetas[idx], labelOptions = etiquetas_op,
      popup = detalles[idx], popupOptions = popup_op,
      options = leaflet::pathOptions(pane = "recomendados", className = "lm-mapa-resplandor")
    )
  }

  # Aun cuando el polígono sea diminuto o falte, cada destino tiene un marcador.
  iconos <- leaflet::icons(
    iconUrl = file.path("www", "mapa", paste0(top$Puesto, ".png")),
    iconWidth = 34, iconHeight = 34, iconAnchorX = 17, iconAnchorY = 17,
    popupAnchorX = 1, popupAnchorY = -17,
    className = paste("lm-mapa-marcador", paste0("lm-mapa-marcador-", top$Puesto))
  )
  proxy |>
    leaflet::addCircleMarkers(
      lng = anclas$lng, lat = anclas$lat, group = "podio-halos", radius = 12,
      color = colores, weight = 1.2, opacity = 0.55,
      fillColor = colores, fillOpacity = 0.15,
      options = leaflet::pathOptions(pane = "halos", interactive = FALSE)
    ) |>
    leaflet::addMarkers(
      lng = anclas$lng, lat = anclas$lat, group = "podio-marcadores",
      layerId = top$Codigo, icon = iconos,
      popup = detalles, popupOptions = popup_op,
      label = etiquetas, labelOptions = etiquetas_op,
      options = leaflet::markerOptions(riseOnHover = TRUE, title = top$Nombre, alt = top$Nombre)
    )
}
