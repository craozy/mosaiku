import Quickshell

// la miniatura y el editor, juntos: shot(archivo) tras capturar, edit(archivo) para dibujar encima
Scope {
    function shot(file: string): void { pop.shot(file); }
    function edit(file: string): void { ed.edit(file); }
    ShotPop { id: pop; onEdit: f => ed.edit(f) }
    ShotEditor { id: ed; onSaved: f => pop.shot(f) }
}
