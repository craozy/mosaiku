// Aplicaciones web de Mosaiku: «zen-bin -mosaiku-app NOMBRE» abre su página en una ventana propia, sin pestañas ni barras,
// en este mismo perfil: con las sesiones iniciadas y los complementos de siempre.
//
// Es la ventana que Firefox ya tiene para esto (taskbar tab): Zen la deja fuera de la sesión, así que no toca las pestañas,
// y los enlaces a otros sitios se abren en Zen. Las aplicaciones están en webapps.json, que escribe Mosaiku.
const DIR = PathUtils.join(Services.dirsvc.get("UChrm", Ci.nsIFile).path, "mosaiku");
const lazy = {};
ChromeUtils.defineESModuleGetters(lazy, { BrowserWindowTracker: "resource:///modules/BrowserWindowTracker.sys.mjs" });

function make(id, contract, value) {
  const x = Cc[contract].createInstance(id);
  x.data = value;
  return x;
}

async function open(name) {
  const app = JSON.parse(await IOUtils.readUTF8(PathUtils.join(DIR, "webapps.json")))[name];
  const url = Services.io.newURI(app.url);
  if (!url.schemeIs("https") && !url.schemeIs("http")) {
    throw new Error("no es una página web");
  }
  const extra = Cc["@mozilla.org/hash-property-bag;1"].createInstance(Ci.nsIWritablePropertyBag2);
  extra.setPropertyAsAString("taskbartab", `mosaiku-${name}`);
  extra.setPropertyAsAString("taskbartabclass", `mosaiku-${name}`); // con esto el escritorio sabe qué app es
  const args = Cc["@mozilla.org/array;1"].createInstance(Ci.nsIMutableArray);
  // el orden de los argumentos de una ventana de Firefox; el sexto es el contenedor: ninguno
  for (const a of [make(Ci.nsISupportsString, "@mozilla.org/supports-string;1", url.spec), extra, null, null, undefined,
    make(Ci.nsISupportsPRUint32, "@mozilla.org/supports-PRUint32;1", 0), null, null, Services.scriptSecurityManager.getSystemPrincipal()]) {
    args.appendElement(a);
  }
  const win = await lazy.BrowserWindowTracker.promiseOpenWindow({ args, features: "titlebar,toolbar,resizable", all: false });
  for (const tab of win.gBrowser.tabs) {
    win.gBrowser.getBrowserForTab(tab).browsingContext.displayMode = "standalone";
  }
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
