.pragma library

// Safe recursive-descent math expression evaluator (no eval/Function).
function tokenizeMath(expr) {
    const tokens = [];
    let i = 0;
    while (i < expr.length) {
        const ch = expr[i];
        if (ch === " " || ch === "\t") {
            ++i;
            continue;
        }
        if ((ch >= "0" && ch <= "9") || ch === ".") {
            let start = i;
            let dots = ch === "." ? 1 : 0;
            ++i;
            while (i < expr.length) {
                const c = expr[i];
                if (c >= "0" && c <= "9") {
                    ++i;
                } else if (c === "." && dots === 0) {
                    dots = 1;
                    ++i;
                } else {
                    break;
                }
            }
            const num = Number(expr.slice(start, i));
            if (!Number.isFinite(num)) return null;
            tokens.push({ type: "num", val: num });
            continue;
        }
        if ((ch >= "a" && ch <= "z") || (ch >= "A" && ch <= "Z")) {
            let start = i;
            ++i;
            while (i < expr.length) {
                const c = expr[i];
                if ((c >= "a" && c <= "z") || (c >= "A" && c <= "Z")) ++i;
                else break;
            }
            tokens.push({ type: "id", val: expr.slice(start, i).toLowerCase() });
            continue;
        }
        if ("+-*/%^()".indexOf(ch) >= 0) {
            tokens.push({ type: "op", val: ch });
            ++i;
            continue;
        }
        return null;
    }
    return tokens;
}

function evaluateMath(rawQuery) {
    if (typeof rawQuery !== "string") return null;
    let s = rawQuery.trim();
    if (s.length === 0) return null;

    const explicitEq = s.startsWith("=");
    if (explicitEq) {
        s = s.slice(1).trim();
    } else if (!/[+\-*/%^()]/.test(s)) {
        // Require either '=' prefix or an operator/paren so plain numbers still match apps
        return null;
    }
    if (s.length === 0) return null;

    const tokens = tokenizeMath(s);
    if (!tokens || tokens.length === 0) return null;

    const state = { pos: 0 };
    const peek = () => (state.pos < tokens.length ? tokens[state.pos] : null);
    const consume = () => tokens[state.pos++];

    function parseExpr() {
        let left = parseTerm();
        if (left === null) return null;
        while (peek() && peek().type === "op" && (peek().val === "+" || peek().val === "-")) {
            const op = consume().val;
            const right = parseTerm();
            if (right === null) return null;
            left = op === "+" ? left + right : left - right;
        }
        return left;
    }

    function parseTerm() {
        let left = parsePower();
        if (left === null) return null;
        while (peek() && peek().type === "op" && (peek().val === "*" || peek().val === "/" || peek().val === "%")) {
            const op = consume().val;
            const right = parsePower();
            if (right === null) return null;
            if (op === "*") left = left * right;
            else if (op === "/") left = right === 0 ? NaN : left / right;
            else left = right === 0 ? NaN : left % right;
        }
        return left;
    }

    function parsePower() {
        let base = parseUnary();
        if (base === null) return null;
        if (peek() && peek().type === "op" && peek().val === "^") {
            consume();
            const exp = parsePower();
            if (exp === null) return null;
            return Math.pow(base, exp);
        }
        return base;
    }

    function parseUnary() {
        if (peek() && peek().type === "op" && (peek().val === "+" || peek().val === "-")) {
            const op = consume().val;
            const inner = parseUnary();
            if (inner === null) return null;
            return op === "-" ? -inner : inner;
        }
        return parsePrimary();
    }

    function parsePrimary() {
        const tok = peek();
        if (!tok) return null;
        if (tok.type === "num") {
            consume();
            return tok.val;
        }
        if (tok.type === "op" && tok.val === "(") {
            consume();
            const inner = parseExpr();
            if (inner === null || !peek() || peek().type !== "op" || peek().val !== ")") return null;
            consume();
            return inner;
        }
        if (tok.type === "id") {
            consume();
            if (tok.val === "pi") return Math.PI;
            if (tok.val === "e") return Math.E;
            if (!peek() || peek().type !== "op" || peek().val !== "(") return null;
            consume();
            const arg = parseExpr();
            if (arg === null || !peek() || peek().type !== "op" || peek().val !== ")") return null;
            consume();
            const funcs = {
                sqrt: Math.sqrt,
                abs: Math.abs,
                round: Math.round,
                floor: Math.floor,
                ceil: Math.ceil,
                sin: Math.sin,
                cos: Math.cos,
                tan: Math.tan,
                log: Math.log
            };
            if (!funcs[tok.val]) return null;
            return funcs[tok.val](arg);
        }
        return null;
    }

    const result = parseExpr();
    if (result === null || state.pos !== tokens.length || !Number.isFinite(result)) {
        return null;
    }
    const clean = Number(result.toPrecision(12));
    return String(clean);
}
