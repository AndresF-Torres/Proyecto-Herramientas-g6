function () {
  const mapa = this;
  const enlaces = L.layerGroup().addTo(mapa);
  let pendiente = false;

  // La separación se mide en píxeles para que las coordenadas de cada país
  // se mantengan como referencia al acercar, alejar o mover el mapa.
  function separarMarcadores() {
    pendiente = false;
    enlaces.clearLayers();
    const grupo = mapa.layerManager?.getLayerGroup("podio-marcadores");
    if (!grupo) return;

    const usados = [];
    const desplazamientos = [
      [0, 0], [38, -18], [-38, -18], [38, 18], [-38, 18],
      [0, -45], [0, 45], [78, 0], [-78, 0]
    ];

    grupo.eachLayer(function (marcador) {
      const origen = marcador.lmOrigen || (marcador.lmOrigen = marcador.getLatLng());
      const punto = mapa.latLngToLayerPoint(origen);
      const lugar = desplazamientos.map(function (par) {
        return punto.add(L.point(par[0], par[1]));
      }).find(function (candidato) {
        return usados.every(function (usado) { return usado.distanceTo(candidato) >= 36; });
      }) || punto;
      usados.push(lugar);

      const destino = lugar.equals(punto) ? origen : mapa.layerPointToLatLng(lugar);
      if (!marcador.getLatLng().equals(destino)) marcador.setLatLng(destino);
      if (!lugar.equals(punto)) {
        L.polyline([origen, destino], {
          pane: "halos", interactive: false,
          color: "#BFCFE0", opacity: 0.68, weight: 1.2
        }).addTo(enlaces);
      }
    });
  }

  function programarSeparacion() {
    if (pendiente) return;
    pendiente = true;
    requestAnimationFrame(separarMarcadores);
  }

  mapa.on("zoomend moveend resize", programarSeparacion);
  mapa.on("layeradd layerremove", function (evento) {
    if (evento.layer instanceof L.Marker) programarSeparacion();
  });

  // Controles de navegación disponibles con teclado y rotulados en español.
  mapa.getContainer().setAttribute("aria-label", "Mapamundi interactivo de recomendaciones");
  const controles = mapa.getContainer().querySelectorAll(".leaflet-control-zoom a");
  controles.forEach(function (control) {
    const titulo = control.classList.contains("leaflet-control-zoom-in") ? "Acercar" : "Alejar";
    control.setAttribute("title", titulo);
    control.setAttribute("aria-label", titulo);
  });
  programarSeparacion();
}
