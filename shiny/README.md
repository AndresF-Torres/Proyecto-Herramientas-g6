# LifeMatch — Encuentra tu lugar en el mundo

Aplicación R Shiny para la presentación del Grupo 6 de Herramientas de Datos I, Universidad de Costa Rica. Compara 123 países y territorios con el método TOPSIS según la importancia que le asignas a ocho indicadores.

## Ejecutar desde RStudio

1. Descomprir el ZIP y conservar juntas las carpetas `shiny`, `cod`, `config` y `data`. Abrir el archivo `Avance 3 - Grupo 6.Rproj` en RStudio.
2. Con conexión a internet, ejecutar en la consola de RStudio:

   ```r
   paquetes <- c(
     "shiny", "bslib", "bsicons", "leaflet", "sf", "dplyr",
     "plotly", "DT", "topsis"
   )
   faltantes <- setdiff(paquetes, rownames(installed.packages()))
   if (length(faltantes)) install.packages(faltantes, repos = "https://cloud.r-project.org")
   ```

3. Desde la raíz del proyecto, iniciar la aplicación en el navegador:

   ```r
   shiny::runApp("shiny", launch.browser = TRUE)
   ```

## Usar las pestañas

- **Explora el mundo.** Selecciona un perfil o ajusta los ocho deslizadores de 0 a 10. Cada uno muestra su valor y el porcentaje del total, redondeado a un decimal. Abre un marcador del mapa para consultar las cifras de sus indicadores. El botón de restablecimiento vuelve a Equilibrado.
- **Compara países.** Elige dos o tres entidades por nombre. Puedes cargar Costa Rica junto con los destinos recomendados. La comparación incluye valores y unidades, marcas de imputación, fortalezas y debilidades relativas, gráficos y ranking completo con buscador.
- **Datos y metodología.** Consulta el flujo del estudio, la cobertura, las imputaciones, y el análisis exploratorio sobre las observaciones del conjunto retenido. Las correlaciones de Spearman usan los pares con ambos valores disponibles.

La puntuación TOPSIS va de 0 a 1 y mide cercanía relativa al perfil ideal para los criterios y ponderaciones elegidos. El cambio de posición es el rango equilibrado menos el rango actual. Si dos puntuaciones son iguales, las entidades comparten el menor rango, tal como lo calcula el proyecto. El podio muestra hasta tres entidades en el orden de la base IQAir cuando hay empate. En ese caso, el número y color del marcador indican su lugar visual en el podio y la ficha muestra el rango estadístico compartido.

## Cómo está organizada

| Archivo o carpeta | Función |
| --- | --- |
| `app.R` | Carga los datos y define la navegación, el tema y los servidores de las tres pestañas. |
| `R/datos.R` | Describe los indicadores, carga la base procesada y llama a `calcular.ranking.topsis()` desde `cod/Funcion_topsis.R`. |
| `R/exploracion.R` | Lee las preferencias, sincroniza el perfil y prepara el mapa y las tarjetas del podio. |
| `R/mapa.R` | Une la cartografía local por código ISO y actualiza el resaltado con `leafletProxy()`. |
| `R/comparacion.R` | Usa el ranking actual y los cuatro escenarios para construir las comparaciones. |
| `R/metodologia.R` | Muestra los controles de calidad de datos, los gráficos exploratorios y las referencias. |
| `data/` y `www/` | Guardan las bases procesadas, la cartografía, los estilos y los recursos locales. |
| `scripts/preparar_datos.R` y `pruebas/` | Regeneran la base estadística y verifican escenarios y consistencia. |

Shiny separa la interfaz (`ui`) de la lógica de servidor (`server`). Cada navegador tiene sus propias preferencias. Cuando cambia un deslizador, un objeto `reactive()` lee los ocho valores y otro calcula el ranking solo cuando lo necesita una salida. Dividimos cada peso por la suma y omitimos del cálculo los criterios con peso cero, como en el informe. Si la suma es cero, se devuelve un ranking vacío y se retiran las capas del podio. La cartografía y la base se cargan al iniciar R. El mapa conserva la vista al modificar los pesos.

## Reproducir la base y verificar resultados

El archivo `data/proyecto.rds` en esta carpeta almacena la base integrada, el conjunto retenido antes de imputar, las cifras después de imputar y una máscara de las celdas estimadas. La preparación ejecuta el código original de integración. Para PIB, desempleo y homicidios recupera las tablas archivadas en `cod/.RData`, ya que los servicios originales pueden revisar sus series históricas. En ese archivo también hay un objeto `df.final` de un avance anterior. La preparación reconstruye la integración con IQAir como referencia y sigue el filtro del Quarto. Después ejecuta `cod/Imputar.KNN.R` con el procedimiento original de cinco vecinos y al menos tres indicadores comparables.

Para regenerar la base desde la raíz del proyecto en RStudio, instala los paquetes adicionales y ejecuta:

```r
install.packages(c("yaml", "purrr", "readxl", "countrycode"))
source("shiny/scripts/preparar_datos.R", encoding = "UTF-8")
```

Para ejecutar las comprobaciones desde la raíz:

```r
source("shiny/pruebas/verificar_datos.R", encoding = "UTF-8")
source("shiny/pruebas/verificar_mapa.R", encoding = "UTF-8")
source("shiny/pruebas/verificar_comparacion.R", encoding = "UTF-8")
source("shiny/pruebas/verificar_aplicacion.R", encoding = "UTF-8")
```

El escenario equilibrado debe devolver Luxemburgo (0,7878), Noruega (0,7829) e Irlanda (0,7695). Los líderes de Bienestar, Economía y Costos son Islandia, Bermudas y Pakistán. Las puntuaciones se calculan al ejecutar TOPSIS. Se verifican 138 entidades iniciales, 15 excluidas y 123 analizadas. Entre las retenidas, los faltantes pasan de 20 a 0.

Las barras comparativas se escalan entre el mínimo y el máximo de las 123 entidades y se invierten para los criterios que se minimizan. Esa escala facilita la lectura de la comparación. TOPSIS sigue usando su propia normalización. El informe original está en `cod/Grupo_6_HerramientasDatosI_2026.qmd` y su PDF en `res/`. Los datos proceden de años distintos y los valores imputados son estimaciones. El podio usa banderas locales y el mapa usa límites cartográficos de Natural Earth a escala mundial.

La cartografía usa las unidades administrativas y los puntos de rótulo de Natural Earth 1:50m, versión 5.1.2. Si se necesita regenerarla, desde `shiny/` ejecuta `Rscript scripts/preparar_cartografia.R` con internet o pasa como argumentos los GeoJSON originales de unidades cartográficas y países, en ese orden. Las banderas son de flag-icons 7.5.0 y su licencia se incluye en `www/flags/LICENSE.txt`.

## Modificar la aplicación

- Para editar los rótulos o unidades de los indicadores, usa la tabla `indicadores` en `R/datos.R`.
- Para modificar el diseño, edita `www/estilos.css` y los estilos de cada pestaña. Conserva los identificadores que usan los controles y el servidor.
- Para experimentar con perfiles, edita `config/parametros.yml` y vuelve a generar la base procesada. Usa proporciones que se puedan representar con números enteros en los deslizadores, como 2 a 1, que se convierte en 10 y 5. Los perfiles incluidos asignan el mismo peso a todos sus criterios activos.
