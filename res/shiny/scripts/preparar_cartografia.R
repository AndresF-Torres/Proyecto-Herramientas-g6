# Ejecutar desde shiny/. La app usa el RDS y no descarga capas durante su uso.
# Se pueden pasar dos GeoJSON locales como argumentos en el orden indicado.
argumentos <- commandArgs(trailingOnly = TRUE)
archivos <- c("ne_50m_admin_0_map_units.geojson", "ne_50m_admin_0_countries.geojson")
if (!length(argumentos)) {
  base <- paste0(
    "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/",
    "v5.1.2/geojson/"
  )
  argumentos <- file.path(tempdir(), archivos)
  for (i in seq_along(argumentos)) {
    download.file(paste0(base, archivos[i]), argumentos[i], mode = "wb", quiet = TRUE)
  }
}
stopifnot(length(argumentos) == 2L)

# El código de Natural Earth suele coincidir con ISO 3166-1 alfa-3.
# Si no existe, se conserva el identificador interno para el mapa de fondo.
codigo_geo <- function(objeto) {
  codigo <- objeto$ISO_A3_EH
  usar_interno <- !grepl("^[A-Z]{3}$", codigo)
  codigo[usar_interno] <- objeto$GU_A3[usar_interno]
  codigo[codigo == "KOS"] <- "XKX"
  codigo
}

# Las unidades de mapa separan territorios como Macao y las Bermudas.
# Varias unidades pueden pertenecer al mismo país (p. ej., Gaza y Cisjordania
# a Palestina). Todas se relacionan con el ranking mediante el mismo código.
unidades <- sf::st_read(argumentos[1], quiet = TRUE)
mapa <- unidades[, c("GU_A3", "NAME_ES")]
names(mapa)[1:2] <- c("Unidad", "Nombre")
mapa$Codigo <- codigo_geo(unidades)

# Los puntos de rótulo provienen del mismo conjunto cartográfico de Natural
# Earth. Los de nivel de país son preferibles para países con varias unidades.
puntos <- function(objeto) {
  data.frame(Codigo = codigo_geo(objeto), lng = objeto$LABEL_X, lat = objeto$LABEL_Y)
}
paises <- sf::st_read(argumentos[2], quiet = TRUE)
anclas <- rbind(puntos(paises), puntos(unidades))
anclas <- anclas[is.finite(anclas$lng) & is.finite(anclas$lat), ]
anclas <- anclas[!duplicated(anclas$Codigo), ]
stopifnot(all(abs(anclas$lng) <= 180), all(abs(anclas$lat) <= 90))

saveRDS(list(mapa = mapa, anclas = anclas), "data/cartografia.rds", compress = "xz", version = 2)
