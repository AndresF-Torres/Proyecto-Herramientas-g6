# Los datos ya integrados e imputados se leen una vez al iniciar la aplicación.
datos <- readRDS(file.path("data", "proyecto.rds"))
source(file.path("..", "cod", "Funcion_topsis.R"), local = TRUE)

# La columna se llama PM25 en la base integrada. El informe la renombra a
# PM.25 en una sección: la función original usa los nombres que se le pasan.
indicadores <- data.frame(
  variable = c(
    "PM25", "Tasa.homicidios", "PIB.per.capita", "Desempleo",
    "Esperanza.de.vida", "Anios.escolaridad", "Indice.costo.vida", "Indice.alquiler"
  ),
  etiqueta = c(
    "Calidad del aire", "Seguridad", "Economía (PIB per cápita)", "Empleo",
    "Esperanza de vida", "Educación", "Costo de vida", "Alquiler"
  ),
  detalle = c(
    "Concentración de PM2.5", "Tasa de homicidios", "PIB per cápita",
    "Tasa de desempleo", "Esperanza de vida al nacer", "Años promedio de escolaridad",
    "Índice de costo de vida", "Índice de alquiler"
  ),
  unidad = c("µg/m³", "por 100.000 habitantes", "US$ corrientes", "% de la fuerza laboral",
             "años", "años", "puntos de índice", "puntos de índice"),
  direccion = c("-", "-", "+", "-", "+", "+", "-", "-"),
  icono = c("wind", "shield-check", "graph-up-arrow", "briefcase",
            "heart-pulse", "mortarboard", "basket2", "house-door")
)
perfiles <- datos$perfiles
direcciones <- setNames(indicadores$direccion, indicadores$variable)

normalizar.pesos <- function(pesos) {
  if (is.null(names(pesos)) || !setequal(names(pesos), indicadores$variable) ||
      length(pesos) != nrow(indicadores) || !is.numeric(pesos) ||
      any(!is.finite(pesos) | pesos < 0 | pesos > 10)) {
    stop("Cada indicador debe tener un peso numérico entre 0 y 10.")
  }
  pesos <- pesos[indicadores$variable]
  total <- sum(pesos)
  if (total > 0) pesos / total else pesos
}

clasificar.preferencias <- function(pesos) {
  pesos <- normalizar.pesos(pesos)
  # El informe omite los criterios sin peso en lugar de enviarlos a TOPSIS.
  pesos <- pesos[pesos > 0]
  if (!length(pesos)) {
    ranking <- data.frame(Pais = character(), Puntaje.TOPSIS = numeric(), Ranking = integer())
  } else {
    ranking <- calcular.ranking.topsis(datos$imputados, pesos, direcciones)
  }
  filas <- match(ranking$Pais, datos$paises$Pais)
  cbind(ranking, datos$paises[filas, c("Codigo", "Nombre", "ISO2"), drop = FALSE],
        row.names = NULL)
}

escenarios <- lapply(perfiles, clasificar.preferencias)
ranking.equilibrado <- setNames(escenarios$Equilibrado$Ranking, escenarios$Equilibrado$Pais)

agregar.cambio <- function(ranking) {
  # Si el número de posición disminuye, el país sube en la clasificación.
  ranking$Cambio <- unname(ranking.equilibrado[ranking$Pais]) - ranking$Ranking
  ranking
}
escenarios <- lapply(escenarios, agregar.cambio)

calcular.ranking <- function(pesos) {
  agregar.cambio(clasificar.preferencias(pesos))
}
