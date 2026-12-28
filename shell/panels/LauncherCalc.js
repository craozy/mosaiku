.pragma library

// cuentas sin eval: análisis descendente. Devuelve un número, o null si no es una cuenta
const FN = {
    sqrt: Math.sqrt, raiz: Math.sqrt, sin: Math.sin, sen: Math.sin, cos: Math.cos, tan: Math.tan, asin: Math.asin, acos: Math.acos, atan: Math.atan,
    ln: Math.log, log: Math.log10, exp: Math.exp, abs: Math.abs, round: Math.round, floor: Math.floor, ceil: Math.ceil
};
const HAS = Object.prototype.hasOwnProperty;
const NUM = { pi: Math.PI, e: Math.E, phi: (1 + Math.sqrt(5)) / 2 };

function tokens(s) {
    const o = [];
    s = s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/×|·/g, "*").replace(/÷/g, "/").replace(/−|–/g, "-").replace(/\*\*/g, "^").replace(/π/g, "pi").replace(/√/g, "sqrt");
    while (s) {
        const m = s.match(/^(?:\s+|(\d+(?:[.,]\d+)?(?:e[+-]?\d+)?|[.,]\d+)|(x(?=[\s\d(.])|de\b|of\b)|([a-z]+)|([-+*/^%()!]))/);
        if (!m) return null;
        s = s.slice(m[0].length);
        if (m[1]) o.push({ k: "n", lit: true, v: Number(m[1].replace(",", ".")) });
        else if (m[2]) o.push({ k: "*" });
        else if (m[3]) { if (HAS.call(FN, m[3])) o.push({ k: "f", v: FN[m[3]] }); else if (HAS.call(NUM, m[3])) o.push({ k: "n", v: NUM[m[3]] }); else return null; }
        else if (m[4]) o.push({ k: m[4] });
    }
    return o;
}

function calc(s) {
    if (!s || s.length > 200) return null;
    const t = tokens(s);
    if (!t || !t.length) return null;
    let i = 0;
    const is = k => i < t.length && t[i].k === k;
    const starts = j => j < t.length && ["n", "f", "("].includes(t[j].k);
    let pct = false;                        // el último término era «N %»: 50 + 10 % = 55
    function sum() {
        let v = mul();
        while (is("+") || is("-")) {
            const g = t[i++].k === "+" ? 1 : -1, r = mul();
            v = pct ? v * (1 + g * r) : v + g * r;
        }
        return v;
    }
    function mul() {
        let v = sign(), only = pct;
        while (i < t.length) {
            if (is("*")) { i++; v *= sign(); }
            else if (is("/")) { i++; v /= sign(); }
            else if (is("%")) { i++; v %= sign(); }
            else if (starts(i) && !t[i].lit) v *= sign();
            else break;
            only = false;
        }
        pct = only;
        return v;
    }
    function sign() {
        if (is("-")) { i++; return -sign(); }
        if (is("+")) { i++; return sign(); }
        pct = false;
        const v = post();
        if (is("^")) { i++; const p = sign(); pct = false; return Math.pow(v, p); }
        return v;
    }
    function post() {
        let v = atom();
        for (; i < t.length; i++) {
            if (is("!")) { if (v < 0 || v > 170 || v !== Math.floor(v)) throw 0; let r = 1; for (let n = 2; n <= v; n++) r *= n; v = r; }
            else if (is("%") && !starts(i + 1)) { v /= 100; pct = true; }
            else break;
        }
        return v;
    }
    function atom() {
        const x = t[i++];
        if (!x) throw 0;
        if (x.k === "n") return x.v;
        if (x.k === "f") return x.v(atom());
        if (x.k !== "(") throw 0;
        const v = sum();
        if (is(")")) i++;
        else if (i < t.length) throw 0;     // un paréntesis sin cerrar al final se da por cerrado
        pct = false;
        return v;
    }
    try {
        const v = sum();
        return i === t.length && isFinite(v) ? Number(v.toPrecision(12)) : null;
    } catch (e) {
        return null;
    }
}

// ¿lo escrito, sin «=», ya es una cuenta? («7-zip» o «2048» no)
function looks(s) { return /[\d)%!]\s*([-+*/^%×÷−x]|de\b|of\b)\s*[-\d(.a-zπ√]|\d!$|^[a-z]+\s*\(.*\d/i.test(s); }
