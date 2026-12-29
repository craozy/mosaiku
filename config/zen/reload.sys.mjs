// Cambia los colores de Mosaiku en Zen sin reiniciarlo.
//
// El perfil importa userChrome.css y userContent.css de esta carpeta, pero Zen los lee una sola vez, al arrancar. Este
// módulo mira cada segundo si cambiaron y registra el contenido nuevo como hoja de agente: con !important le gana a la
// copia vieja del arranque.
import { setInterval } from "resource://gre/modules/Timer.sys.mjs";

const DIR = PathUtils.join(Services.dirsvc.get("UChrm", Ci.nsIFile).path, "mosaiku");
const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);

const SHEETS = [
  // como hoja de agente también llegaría a los sitios: se limita a la ventana
  { file: "userChrome.css", wrap: css => `@-moz-document url-prefix("chrome:") {\n${css}\n}\n` },
  { file: "userContent.css", wrap: css => css },
  { file: "webapps.css", wrap: css => `@-moz-document url-prefix("chrome:") {\n${css}\n}\n` },
].map(s => ({ ...s, path: PathUtils.join(DIR, s.file), uri: null, seen: "" }));

function drop(s) {
  if (s.uri && sss.sheetRegistered(s.uri, sss.AGENT_SHEET)) {
    sss.unregisterSheet(s.uri, sss.AGENT_SHEET);
  }
  s.uri = null;
}

async function look(s) {
  let info;
  try {
    info = await IOUtils.stat(s.path);
  } catch {
    drop(s);
    s.seen = "";
    return;
  }
  const mark = `${info.lastModified}:${info.size}`;
  if (mark === s.seen) {
    return;
  }
  // data: y no file:, para que no salga una copia guardada del archivo viejo
  const uri = Services.io.newURI("data:text/css;charset=utf-8," + encodeURIComponent(s.wrap(await IOUtils.readUTF8(s.path))));
  if (!s.uri?.equals(uri)) {
    // la nueva entra antes de que salga la vieja: no parpadea
    sss.loadAndRegisterSheet(uri, sss.AGENT_SHEET);
    drop(s);
    s.uri = uri;
  }
  s.seen = mark;
}

let busy = false;

async function turn() {
  if (busy) {
    return;
  }
  busy = true;
  for (const s of SHEETS) {
    try {
      await look(s);
    } catch (e) {
      console.error(`Mosaiku: ${s.file}`, e);
    }
  }
  busy = false;
}

turn();
setInterval(turn, 1000);

// las aplicaciones web van aparte: si algo suyo cambia en Zen, los colores siguen
try {
  // ya, y no más tarde: Zen puede estar abriéndose precisamente para una de ellas
  ChromeUtils.importESModule("resource://mosaiku/webapps.sys.mjs");
} catch (e) {
  console.error("Mosaiku: aplicaciones web", e);
}
