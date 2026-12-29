// Firefox no lee esta primera línea.
// Cargador de Mosaiku para Zen: corre un solo módulo del perfil, el que recarga los colores en
// vivo, y ningún otro script. Un error aquí no puede salir: Zen no abriría.
try {
  // sin la bienvenida ni los botones de ventana; son valores de partida: lo que elija la persona manda
  defaultPref("zen.welcome-screen.seen", true);
  defaultPref("zen.view.experimental-no-window-controls", true);
} catch {}
try {
  const dir = Services.dirsvc.get("UChrm", Ci.nsIFile);
  dir.append("mosaiku");
  const mod = dir.clone();
  mod.append("reload.sys.mjs");
  // en el modo de resolución de problemas no se carga nada, como los complementos
  if (!Services.appinfo.inSafeMode && mod.exists()) {
    // los módulos solo se importan de direcciones internas, no de file://
    Services.io.getProtocolHandler("resource").QueryInterface(Ci.nsIResProtocolHandler).setSubstitution("mosaiku", Services.io.newFileURI(dir));
    ChromeUtils.importESModule("resource://mosaiku/reload.sys.mjs");
  }
} catch (e) {
  try {
    Services.console.logStringMessage(`Mosaiku: no se pudo cargar la recarga de colores: ${e}`);
  } catch {}
}
