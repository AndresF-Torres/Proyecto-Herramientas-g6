# Desde la raíz del repositorio: Rscript shiny/scripts/preparar_datos.R
# Regenera la edición del informe usando las tablas archivadas del repositorio.
# Las fuentes en línea pueden revisar series históricas y alterar ese resultado.

if (!file.exists("cod/.RData") || !dir.exists("shiny/data")) {
  stop("Ejecuta el script desde la raíz del repositorio que contiene cod/ y shiny/.")
}

configuracion <- yaml::read_yaml("config/parametros.yml")
archivados <- new.env(parent = emptyenv())
load("cod/.RData", envir = archivados)

# Se usa el código original de integración. Al cargar sus scripts de limpieza
# que consultan la web, se recupera la tabla ya preparada de la entrega.
tablas.en.linea <- c(
  "limpiar_data/preparar.desempleo.R" = "df.desempleo",
  "limpiar_data/preparar.pib.per.capita.R" = "df.pib",
  "limpiar_data/preparar.tasa.homicidios.R" = "df.seguridad"
)
integracion <- new.env(parent = globalenv())
integracion$source <- function(archivo) {
  if (archivo %in% names(tablas.en.linea)) {
    tabla <- tablas.en.linea[[archivo]]
    assign(tabla, get(tabla, envir = archivados, inherits = FALSE), envir = integracion)
  } else {
    sys.source(archivo, envir = integracion)
  }
}

directorio.actual <- getwd()
tryCatch({
  setwd("cod")
  sys.source("crea.df.completo.R", envir = integracion)
  sys.source("Imputar.KNN.R", envir = integracion)
}, finally = setwd(directorio.actual))

# df.final es el resultado nuevo de la integración, con IQAir como base.
# El objeto df.final guardado en el .RData es de un avance anterior.
inicial <- as.data.frame(integracion$df.final)
observados <- inicial[rowSums(is.na(inicial)) < configuracion$excluir_desde_na, ]
imputados <- integracion$Imputar.KNN(observados)
variables <- setdiff(names(observados), "Pais")
marcas <- is.na(observados[variables]) & !is.na(imputados[variables])
rownames(marcas) <- observados$Pais

codigos <- integracion$df.pm25$Codigo[match(imputados$Pais, integracion$df.pm25$Pais)]
# Conservamos las claves del repositorio, con rótulos en español para el público.
nombres <- countrycode::countrycode(codigos, "iso3c", "country.name.es", custom_match = c(
  BHS = "Bahamas", BOL = "Bolivia", BMU = "Bermudas", CIV = "Costa de Marfil",
  CZE = "República Checa", GBR = "Reino Unido", IRN = "Irán", KOR = "Corea del Sur",
  MAC = "Macao", MDA = "Moldavia", NLD = "Países Bajos", PSE = "Palestina",
  RUS = "Rusia", TUR = "Turquía", USA = "Estados Unidos",
  VIR = "Islas Vírgenes de EE. UU."
))
paises <- data.frame(
  Pais = imputados$Pais, Codigo = codigos, Nombre = nombres,
  ISO2 = countrycode::countrycode(codigos, "iso3c", "iso2c")
)
resumen <- c(
  inicial = nrow(inicial),
  excluidos = nrow(inicial) - nrow(observados),
  analizados = nrow(observados),
  faltantes.antes = sum(is.na(observados[variables])),
  faltantes.despues = sum(is.na(imputados[variables])),
  indicadores = length(variables),
  vecinos = configuracion$knn$vecinos
)

perfiles <- configuracion$pesos
names(perfiles)[names(perfiles) == "Economia"] <- "Economía"
perfiles <- lapply(perfiles, function(pesos) {
  pesos <- unlist(pesos)
  valores <- setNames(numeric(length(variables)), variables)
  # Cada perfil tiene pesos iguales entre sus indicadores activos.
  # Se escalan al rango de los controles de 0 a 10, conservando sus proporciones.
  valores[names(pesos)] <- 10 * pesos / max(pesos)
  valores
})

stopifnot(nrow(inicial) == nrow(integracion$df.pm25),
          identical(observados$Pais, imputados$Pais),
          !anyNA(paises), !anyDuplicated(paises$Codigo), !anyNA(imputados))

saveRDS(list(
  inicial = inicial, observados = observados, imputados = imputados, marcas = marcas,
  paises = paises, resumen = resumen, perfiles = perfiles,
  excluir.desde.na = configuracion$excluir_desde_na, min.comunes = configuracion$knn$min_comunes
), "shiny/data/proyecto.rds", version = 3)
print(resumen)
