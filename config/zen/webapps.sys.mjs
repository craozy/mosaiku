// Aplicaciones web de Mosaiku: «zen-bin -mosaiku-app NOMBRE» abre su página en la ventana simple de Zen (Little Zen), la misma
// de los enlaces que llegan de fuera, y en este mismo perfil: con las sesiones iniciadas y los complementos de siempre.
//
// Zen no guarda esas ventanas en la sesión, así que no tocan las pestañas. Las aplicaciones están en webapps.json, que escribe Mosaiku.
const DIR = PathUtils.join(Services.dirsvc.get("UChrm", Ci.nsIFile).path, "mosaiku");
const LITTLE = "resource:///modules/zen/littlewindow/ZenLittleWindow.sys.mjs";

function little(url) {
  try {
    return ChromeUtils.importESModule(LITTLE).ZenLittleWindow.open({ url, atPointer: false });
  } catch (e) {
    console.error("Mosaiku: este Zen no tiene ventana simple", e);
    return null;
  }
}

async function open(name) {
  const app = JSON.parse(await IOUtils.readUTF8(PathUtils.join(DIR, "webapps.json")))[name];
  const url = Services.io.newURI(app.url);
  if (!url.schemeIs("https") && !url.schemeIs("http")) {
    throw new Error("no es una página web");
  }
  const win = little(url.spec) ?? ChromeUtils.importESModule("resource:///modules/BrowserWindowTracker.sys.mjs").BrowserWindowTracker.openWindow({ url: url.spec });
  // la clase de la ventana, que dice al escritorio qué app es: solo se lee antes de que se dibuje
  win.addEventListener("MozBeforeInitialXULLayout", () => win.document.documentElement.setAttribute("windowclass", `mosaiku-${name}`), { once: true });
  await new Promise(done => win.addEventListener("load", done, { once: true }));
  win.gBrowser.selectedBrowser.browsingContext.displayMode = "standalone";
  win.focus();
}

class Handler {
  QueryInterface = ChromeUtils.generateQI([Ci.nsICommandLineHandler, Ci.nsIFactory]);

  createInstance(iid) {
    return this.QueryInterface(iid);
  }

  handle(line) {
    const name = line.handleFlagWithParam("mosaiku-app", false);
    if (!name) {
      return;
    }
    line.preventDefault = true;
    // sin ninguna ventana todavía, Zen se cerraría antes de abrir esta
    Services.startup.enterLastWindowClosingSurvivalArea();
    open(name)
      .catch(e => console.error(`Mosaiku: no se pudo abrir ${name}`, e))
      .finally(() => Services.startup.exitLastWindowClosingSurvivalArea());
  }
}

const CONTRACT = "@mosaiku/webapps;1";
Components.manager
  .QueryInterface(Ci.nsIComponentRegistrar)
  .registerFactory(Services.uuid.generateUUID(), "Mosaiku", CONTRACT, new Handler());
Services.catMan.addCategoryEntry("command-line-handler", "a-mosaiku", CONTRACT, false, true);
// que Mosaiku sepa que este Zen ya entiende la orden: uno abierto desde antes no la conoce
IOUtils.writeUTF8(PathUtils.join(DIR, "webapps.pid"), String(Services.appinfo.processID)).catch(() => {});
