"""Lower expressions in the local Q# kernel subset to reversible primitives."""

import ast
import re


def emit(expr):
    if isinstance(expr, ast.Name):
        return expr.id
    if isinstance(expr, ast.Constant):
        return str(expr.value)
    if isinstance(expr, ast.Call):
        return emit(expr.func) + "(" + ",".join(map(emit, expr.args)) + ")"
    if isinstance(expr, ast.Subscript):
        return f"{emit(expr.value)}[{emit(expr.slice)}]"
    if isinstance(expr, ast.UnaryOp):
        if isinstance(expr.op, ast.Not):
            return f"qnot({emit(expr.operand)})"
        if isinstance(expr.op, ast.USub) and isinstance(expr.operand, ast.Constant):
            return "-" + emit(expr.operand)
    if isinstance(expr, ast.BoolOp):
        # Preserve short circuiting: a skipped subtree may fail or diverge.
        out = emit(expr.values[-1])
        for x in reversed(expr.values[:-1]):
            v = emit(x)
            if isinstance(expr.op, ast.And):
                out = f"({v} ? qand(1,{out}) : false)"
            else:
                out = f"({v} ? true : qor(0,{out}))"
        return out
    if isinstance(expr, ast.Compare):
        if len(expr.ops) != 1:
            raise ValueError(expr)
        x, y = emit(expr.left), emit(expr.comparators[0])
        op = type(expr.ops[0])
        if op in (ast.Gt, ast.LtE):
            x, y = y, x
        f = "qeq" if op in (ast.Eq, ast.NotEq) else "qlt"
        out = f"{f}({x},{y})"
        return f"qnot({out})" if op in (ast.GtE, ast.LtE, ast.NotEq) else out
    if isinstance(expr, ast.BinOp):
        x, y = emit(expr.left), emit(expr.right)
        f = {
            ast.Add: "qadd",
            ast.Sub: "qsub",
            ast.Mult: "qmul",
            ast.BitAnd: "qand",
            ast.BitOr: "qor",
            ast.BitXor: "qxor",
            ast.Mod: "qmod",
            ast.Div: "qdiv",
            ast.LShift: "qshl",
            ast.RShift: "qshr",
        }[type(expr.op)]
        return f"{f}({x},{y})"
    raise ValueError(ast.dump(expr))


def expr(s):
    s = re.sub(r"\b(\d+)L\b", r"Big(\1)", s)
    s = (
        s.replace(">>>", ">>")
        .replace("<<<", "<<")
        .replace("&&&", "&")
        .replace("|||", "|")
        .replace("^^^", "^")
    )
    return emit(ast.parse("(" + s.strip() + ")", mode="eval").body)


def lower(body):
    lines = []
    indent = 1
    for part in re.split(r"([{};])", body):
        t = " ".join(part.split())
        if not t or t == ";":
            continue
        if t == "}":
            indent -= 1
        if t == "{":
            indent += 1
            continue
        if t.startswith(("if ", "while ", "elif ")):
            key, cond = t.split(" ", 1)
            line = ("else if" if key == "elif" else key) + " (" + expr(cond) + ") {"
        elif t == "else":
            line = "else {"
        elif t == "}":
            line = "}"
        elif t.startswith("fail "):
            line = "throw " + t[5:] + ";"
        elif t.startswith("return "):
            line = "return " + expr(t[7:]) + ";"
        else:
            key, v, op, rhs = t.split(" ", 3)
            if key not in ("let", "mutable", "set"):
                raise ValueError(t)
            if op in ("+=", "-="):
                rhs = v + " " + op[0] + " " + rhs
            elif op != "=":
                raise ValueError(t)
            line = ("" if key == "set" else "auto ") + v + " = " + expr(rhs) + ";"
        lines.append(("    " * indent) + line)
    return "\n" + "\n".join(lines) + "\n"
