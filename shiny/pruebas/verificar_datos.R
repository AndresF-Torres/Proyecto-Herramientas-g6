# Desde la raíz del proyecto: Rscript shiny/pruebas/verificar_datos.R

verificar.datos <- function() {
  if (!file.exists("shiny/R/datos.R")) {
    stop("Ejecuta esta prueba desde la raíz del repositorio.")
  }
  directorio.actual <- getwd()
  on.exit(setwd(directorio.actual), add = TRUE)
  setwd("shiny")
  source("R/datos.R", local = TRUE, encoding = "UTF-8")

  # Las cifras se toman de los datos cargados y se contrastan con el informe.
  stopifnot(
    identical(unname(datos$resumen), c(138L, 15L, 123L, 20L, 0L, 8L, 5L)),
    identical(datos$observados$Pais, datos$imputados$Pais),
    identical(datos$imputados$Pais, datos$paises$Pais),
    sum(datos$marcas) == 20L,
    identical(colSums(datos$marcas), colSums(is.na(datos$observados[indicadores$variable]))),
    sum(rowSums(datos$marcas) > 0L) == 14L,
    !anyNA(datos$imputados),
    !anyNA(datos$paises),
    !anyDuplicated(datos$paises$Codigo),
    all(nchar(datos$paises$Codigo) == 3L),
    all(nchar(datos$paises$ISO2) == 2L),
    identical(
      as.matrix(datos$imputados[indicadores$variable])[!datos$marcas],
      as.matrix(datos$observados[indicadores$variable])[!datos$marcas]
    )
  )

  equilibrado <- escenarios$Equilibrado
  stopifnot(
    identical(head(equilibrado$Codigo, 3L), c("LUX", "NOR", "IRL")),
    identical(round(head(equilibrado$Puntaje.TOPSIS, 3L), 4), c(0.7878, 0.7829, 0.7695)),
    escenarios$Bienestar$Codigo[1] == "ISL",
    escenarios$Economía$Codigo[1] == "BMU",
    escenarios$Costos$Codigo[1] == "PAK",
    all(equilibrado$Cambio == 0L)
  )
  for (nombre in names(perfiles)) {
    pesos <- perfiles[[nombre]]
    stopifnot(abs(sum(normalizar.pesos(pesos)) - 1) < 1e-12,
              identical(calcular.ranking(pesos), escenarios[[nombre]]))
  }
  message("OK — datos, imputaciones, identificadores y cuatro escenarios del informe.")

  ceros <- perfiles$Equilibrado * 0
  stopifnot(identical(normalizar.pesos(ceros), ceros), nrow(calcular.ranking(ceros)) == 0L)
  for (variable in indicadores$variable) {
    pesos <- ceros
    pesos[variable] <- 10
    ranking <- calcular.ranking(pesos)
    referencia <- datos$imputados[[variable]]
    ideal <- if (direcciones[variable] == "+") max(referencia) else min(referencia)
    ganador <- match(ranking$Pais[1], datos$imputados$Pais)
    stopifnot(
      nrow(ranking) == 123L, all(is.finite(ranking$Puntaje.TOPSIS)),
      all(ranking$Puntaje.TOPSIS >= 0 & ranking$Puntaje.TOPSIS <= 1),
      referencia[ganador] == ideal, ranking$Puntaje.TOPSIS[1] == 1
    )
  }
  pesos.mixtos <- setNames(c(0, 3, 10, 2, 0, 7, 1, 0), indicadores$variable)
  ranking.mixto <- calcular.ranking(pesos.mixtos)
  stopifnot(
    identical(calcular.ranking(pesos.mixtos), calcular.ranking(rev(pesos.mixtos))),
    identical(calcular.ranking(pesos.mixtos), calcular.ranking(pesos.mixtos / 2)),
    all(ranking.mixto$Cambio == equilibrado$Ranking[match(ranking.mixto$Pais, equilibrado$Pais)] -
          ranking.mixto$Ranking),
    inherits(try(normalizar.pesos(replace(ceros, 1L, -1)), silent = TRUE), "try-error"),
    inherits(try(normalizar.pesos(replace(ceros, 1L, 11)), silent = TRUE), "try-error"),
    inherits(try(normalizar.pesos(replace(ceros, 1L, NA_real_)), silent = TRUE), "try-error")
  )
  message("OK — pesos cero, un criterio, pesos mixtos, escalado y valores inválidos.")

  # La función original asigna el mismo puesto a los empates y salta el siguiente.
  pesos <- ceros
  pesos["PM25"] <- 10
  ranking.aire <- calcular.ranking(pesos)
  stopifnot(anyDuplicated(ranking.aire$Ranking) > 0L,
            identical(ranking.aire$Ranking, rank(-ranking.aire$Puntaje.TOPSIS, ties.method = "min")))
  indices.originales <- match(ranking.aire$Pais, datos$observados$Pais)
  for (puesto in unique(ranking.aire$Ranking)) {
    # Ante puntuaciones idénticas, el orden original resuelve el orden visual.
    stopifnot(!is.unsorted(indices.originales[ranking.aire$Ranking == puesto]))
  }
  message("OK — empates y orden estable de las alternativas.")
}

verificar.datos()
