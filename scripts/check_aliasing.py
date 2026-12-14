"""Check FIGURE's Fortran layers for a dummy argument that aliases a part of another the procedure changes.

F2023 15.5.2.14: while an actual argument is associated with a dummy argument, its value (or allocation) may be
changed only through that dummy, and once changed it may be referenced only through it, unless the dummies have the
POINTER or TARGET attribute. A call that passes a structure together with one of its own parts (``call
f(doc, doc%n)``), or the same variable twice, breaks the rule whenever the procedure changes the overlap through
either dummy: compilers assume it does not, and gfortran -O0 read ``doc%n`` after ``doc`` had incremented it (commit
b507c2b, figure_test_editor under fpm).

The check reads ``src/lib`` and ``src/paths/fortran`` (the library and the Fortran path), every call statement and
every reference of a procedure of those sources (a function, a type-bound or a procedure-pointer call, its passed
object included). Two actual arguments overlap when they are variables with the same base (associate names and
pointers assigned in the caller are expanded to their targets), one designator a prefix of the other, unless the
subscripts are constants that differ, constant ranges that do not meet, or the same name with different constant
offsets (``k`` and ``k + 1``); a part reached through a pointer component is not part of the structure. An overlap is
reported when the procedure (found by name: internal, module, generic, type-bound, procedure pointer and its targets)
changes it through either dummy: an intent(out) dummy, an assignment, ``allocate``, ``deallocate``, ``move_alloc``,
``nullify`` or an internal ``write`` to the dummy or a part that overlaps (through associate names and pointers too),
or the dummy passed on to a procedure that changes it, followed through the call graph. A VALUE dummy, two intent(in)
dummies, or two POINTER or TARGET dummies are right. A part of a variable of the caller's module, passed to a
procedure of that module, is reported when the procedure (or one of the module's it calls) changes that part through
the module variable itself (``call add_node(nodes(i)%key)`` while ``add_node`` reallocates ``nodes``).

The check is syntactic and conservative: it does not see a condition that keeps two subscripts apart, or a branch
that changes the overlap only on another path; the comment ``! alias-ok: <reason>``, on a line of the call or on the
comment lines right above it, accepts it. It does not follow a module variable into the procedures of other modules.
Exit status 0 when nothing is found, 1 otherwise (each finding printed as ``file:line: callee: a <> b: evidence``).
``--self-test`` runs the check on built-in cases, each of which must be found or not as stated. Standard library only
(Python >= 3.11).
"""

from __future__ import annotations

import argparse
import re
import sys
import tempfile
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

DEFAULT_DIRS = ("src/lib", "src/paths/fortran")
ACCEPT = re.compile(r"!\s*alias-ok\b", re.I)
PROC = re.compile(
    r"^(?:(?:pure|impure|elemental|recursive|non_recursive|module|simple)\s+|"
    r"(?:integer|real|logical|complex|character|type|class|double\s+precision)\s*(?:\((?:[^()]|\([^()]*\))*\))?\s+)*"
    r"(subroutine|function)\s+(\w+)\s*(?:\(([^)]*)\))?(.*)$",
    re.I,
)
MODULE_PROCEDURE = re.compile(r"^module\s+procedure\s+(\w+)\s*$", re.I)
END = re.compile(
    r"^end\s*(subroutine|function|procedure|module|submodule|program|type|interface)?\b\s*(\w+)?\s*$", re.I
)
END_OTHER = re.compile(r"^end\s*(if|do|select|where|forall|critical|enum|associate|block)\b", re.I)
DECL = re.compile(
    r"^(integer|real|logical|complex|character|type|class|procedure|double\s+precision)\b\s*"
    r"(\((?:[^()]|\([^()]*\))*\))?\s*(,[^:]*)?::\s*(.*)$",
    re.I,
)
TYPE_DEF = re.compile(r"^type\s*(?:,\s*([^:]*?))?\s*(?:::)?\s*(\w+)\s*$", re.I)
STATEMENTS = {
    "if", "call", "allocate", "deallocate", "associate", "select", "case", "do", "while", "where", "write", "read",
    "print", "open", "close", "inquire", "forall", "return", "stop", "error", "nullify", "block",
}  # fmt: skip
LITERAL = re.compile(r"(-?\d+)(?:_\w+)?")

Path_ = list[tuple[str, str | None]]  # a designator: (name, subscripts) per part


@dataclass
class Stmt:
    """A statement: its first line, its code (continuations joined, comments out) and its comments."""

    line: int
    code: str
    comment: str


@dataclass
class Proc:
    """A procedure (or an interface body): its dummies, declarations, statements and internal procedures."""

    name: str
    args: list[str] | None
    file: str
    module: str | None
    host: Proc | None
    is_interface: bool
    separate: bool = False
    decl: dict[str, dict] = field(default_factory=dict)
    body: list[Stmt] = field(default_factory=list)
    internal: dict[str, Proc] = field(default_factory=dict)

    def key(self) -> str:
        return f"{self.module}::{self.host.name + '::' if self.host else ''}{self.name}"


def strip_comment(line: str) -> tuple[str, str]:
    """The code and the comment of a source line (a ``!`` outside a string starts the comment)."""
    quote = None
    for i, ch in enumerate(line):
        if quote:
            if ch == quote:
                quote = None
        elif ch in "\"'":
            quote = ch
        elif ch == "!":
            return line[:i], line[i:]
    return line, ""


def split_top(text: str, sep: str = ",") -> list[str]:
    """``text`` split at ``sep`` outside parentheses, brackets and strings."""
    out, depth, cur, quote = [], 0, "", None
    for ch in text:
        if quote:
            cur += ch
            if ch == quote:
                quote = None
            continue
        if ch in "\"'":
            quote = ch
        elif ch in "([":
            depth += 1
        elif ch in ")]":
            depth -= 1
        elif ch == sep and depth == 0:
            out.append(cur)
            cur = ""
            continue
        cur += ch
    out.append(cur)
    return out


def match_paren(text: str, i: int) -> int:
    """The index of the parenthesis closing the one at ``i`` (-1: none)."""
    depth, quote = 0, None
    for j in range(i, len(text)):
        ch = text[j]
        if quote:
            if ch == quote:
                quote = None
        elif ch in "\"'":
            quote = ch
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return j
    return -1


def mask_strings(text: str) -> str:
    """``text`` with the characters inside strings blanked (positions kept)."""
    out, quote = [], None
    for ch in text:
        if quote:
            out.append(ch if ch == quote else " ")
            if ch == quote:
                quote = None
            continue
        if ch in "\"'":
            quote = ch
        out.append(ch)
    return "".join(out)


def statements(text: str) -> list[Stmt]:
    """The statements of a free-form source (preprocessor lines skipped: both branches are read). A statement's
    comments are those of its lines and of the comment lines right above it."""
    out: list[Stmt] = []
    code_acc, comment_acc, start = "", "", 0
    for number, raw in enumerate(text.split("\n"), 1):
        if raw.lstrip().startswith("#"):
            continue
        code, comment = strip_comment(raw)
        code = code.strip()
        if not code:  # a comment line (above a statement or between its lines), or a blank one (which ends those)
            comment_acc = comment_acc + comment if comment or code_acc else ""
            continue
        if not code_acc:
            start = number
        elif code.startswith("&"):
            code = code[1:]
        comment_acc += comment
        if code.endswith("&"):
            code_acc += code[:-1]
            continue
        code_acc += code
        for part in split_top(code_acc, ";"):
            if part.strip():
                out.append(Stmt(start, part.strip(), comment_acc))
        code_acc, comment_acc = "", ""
    return out


def parse_decl(m: re.Match) -> dict[str, dict]:
    """The entities of a type declaration statement and their attributes."""
    base, spec, attrs, names = m.group(1).lower(), (m.group(2) or ""), (m.group(3) or "").lower(), m.group(4)
    words = set(re.findall(r"\w+", attrs))
    intent = re.search(r"intent\s*\(\s*(in\s*out|inout|in|out)\s*\)", attrs)
    info = {
        "base": base,
        "type": spec.strip("() ").lower() if base in ("type", "class") else None,
        "iface": spec.strip("() ").lower() if base == "procedure" else None,
        "intent": intent.group(1).replace(" ", "") if intent else None,
        "value": "value" in words,
        "pointer": "pointer" in words,
        "target": "target" in words,
        "optional": "optional" in words,
        "nopass": "nopass" in words,
    }
    out = {}
    for entity in split_top(names):
        name = re.match(r"\s*(\w+)", entity)
        if name:
            out[name.group(1).lower()] = dict(info)
    return out


class Index:
    """Procedures, types, generics and bindings of the sources read."""

    def __init__(self) -> None:
        self.procs: dict[str, list[Proc]] = defaultdict(list)
        self.module_procs: dict[str | None, dict[str, Proc]] = defaultdict(dict)
        self.interfaces: dict[str, Proc] = {}
        self.generics: dict[str, set[str]] = defaultdict(set)
        self.bindings: dict[str, list[tuple[str, str, str]]] = defaultdict(list)
        self.types: dict[str, dict] = {}
        self.module_vars: dict[str | None, dict[str, dict]] = defaultdict(dict)
        self.global_vars: dict[str, dict] = {}
        self.pointer_targets: dict[str, set[str]] = defaultdict(set)
        self.scanned: list[Proc] = []

    def read(self, file: str, text: str) -> None:
        """Index a source."""
        stack: list[tuple] = []
        module = None
        for st in statements(text):
            code, low = st.code, st.code.lower()
            top = stack[-1] if stack else None
            if stack and END.match(low) and not END_OTHER.match(low):
                stack.pop()
                continue
            if top and top[0] == "type":
                self._type_statement(top, code, low)
                continue
            if top and top[0] == "interface":
                mp = re.match(r"^(?:module\s+)?procedure\s*(?:::)?\s*(.*)$", low)
                if mp and not PROC.match(code):
                    if top[1]:
                        self.generics[top[1]].update(s.strip() for s in mp.group(1).split(","))
                    continue
            mm = re.match(r"^(sub)?module\s*(\([^)]*\))?\s*(\w+)\s*$", low)
            if mm and not low.startswith("module procedure") and not PROC.match(code):
                module = mm.group(2).strip("() ").split(":")[0] if mm.group(1) else mm.group(3)
                stack.append(("module", module))
                continue
            mprog = re.match(r"^program\s+(\w+)", low)
            if mprog:
                module = mprog.group(1)
                stack.append(("module", module))
                continue
            mi = re.match(r"^(abstract\s+)?interface\b\s*(\w+)?", low)
            if mi:
                name = mi.group(2) if mi.group(2) not in ("operator", "assignment") else None
                stack.append(("interface", name))
                continue
            mt = TYPE_DEF.match(code)
            if mt and not re.match(r"^type\s*(\(|is\b)", low):
                parent = re.search(r"extends\s*\(\s*(\w+)\s*\)", (mt.group(1) or "").lower())
                name = mt.group(2).lower()
                self.types[name] = {"comps": {}, "parent": parent.group(1) if parent else None}
                stack.append(("type", name, {"contains": False}))
                continue
            host = next((e[1] for e in reversed(stack) if e[0] == "proc"), None)
            mp = PROC.match(code)
            msep = MODULE_PROCEDURE.match(code)
            if (mp and not low.startswith("end")) or (msep and not (top and top[0] == "interface")):
                if mp:
                    name, args = mp.group(2).lower(), [a.strip().lower() for a in (mp.group(3) or "").split(",")]
                    args = [a for a in args if a]
                else:
                    name, args = msep.group(1).lower(), None
                in_interface = bool(top and top[0] == "interface")
                proc = Proc(name, args, file, module, host, in_interface, separate=args is None)
                if in_interface:
                    self.interfaces.setdefault(name, proc)
                    if top[1]:
                        self.generics[top[1]].add(name)
                else:
                    self.procs[name].append(proc)
                    if host:
                        host.internal[name] = proc
                    else:
                        self.module_procs[module][name] = proc
                stack.append(("proc", proc))
                continue
            md = DECL.match(code)
            if md:
                entities = parse_decl(md)
                if host:
                    host.decl.update(entities)
                else:
                    self.module_vars[module].update(entities)
                    self.global_vars.update(entities)
                continue
            if host:
                host.body.append(st)
                for mt2 in re.finditer(r"(?:^|%)\s*(\w+)\s*=>\s*(\w+)\s*$", low):
                    if mt2.group(2) not in (host.args or []):  # a dummy procedure is not the module's namesake
                        self.pointer_targets[mt2.group(1)].add(mt2.group(2))

    def _type_statement(self, top: tuple, code: str, low: str) -> None:
        name, state = top[1], top[2]
        if low == "contains":
            state["contains"] = True
            return
        if state["contains"]:
            mg = re.match(r"^generic\s*(?:,[^:]*)?::\s*(\w+)\s*=>\s*(.*)$", low)
            if mg:
                for s in mg.group(2).split(","):
                    self.bindings[mg.group(1)].append((name, "@generic:" + s.strip(), "pass"))
                return
            mp = re.match(r"^procedure\s*(\(\s*\w+\s*\))?\s*(,[^:]*)?(?:::)?\s*(.*)$", low)
            if mp:
                attrs = mp.group(2) or ""
                named = re.search(r"\bpass\s*\(\s*(\w+)\s*\)", attrs)
                passing = "nopass" if "nopass" in attrs else (named.group(1) if named else "pass")
                for entity in split_top(mp.group(3)):
                    binding, _, impl = (x.strip() for x in entity.partition("=>"))
                    impl = impl or binding
                    if mp.group(1):
                        impl = "@iface:" + mp.group(1).strip("() ")
                    self.bindings[binding].append((name, impl, passing))
            return
        md = DECL.match(code)
        if md:
            for comp, info in parse_decl(md).items():
                self.types[name]["comps"][comp] = info
                if info["base"] == "procedure":
                    self.bindings[comp].append((name, "@iface:" + (info["iface"] or ""), "nopass" if info["nopass"]
                                                else "pass"))

    def finish(self) -> None:
        """A separate module procedure takes its dummies from its interface body."""
        for name, procs in self.procs.items():
            for proc in procs:
                if proc.separate and name in self.interfaces:
                    body = self.interfaces[name]
                    proc.args = body.args
                    for a in body.args or []:
                        if a in body.decl:
                            proc.decl.setdefault(a, body.decl[a])

    # ---- lookups

    def variable(self, proc: Proc, name: str) -> dict | None:
        """The declaration of a name as the procedure sees it (local, host, its module, any module)."""
        p: Proc | None = proc
        while p is not None:
            if name in p.decl:
                return p.decl[name]
            p = p.host
        return self.module_vars.get(proc.module, {}).get(name) or self.global_vars.get(name)

    def component(self, tname: str | None, comp: str) -> dict | None:
        """A component of a derived type (its parents' too)."""
        for _ in range(20):
            if not tname or tname not in self.types:
                return None
            t = self.types[tname]
            if comp in t["comps"]:
                return t["comps"][comp]
            if t["parent"] == comp:
                return {"type": t["parent"], "pointer": False, "base": "type"}
            tname = t["parent"]
        return None

    def parts(self, proc: Proc, path: Path_) -> list[dict | None]:
        """The declaration of each part of a designator (None: unknown)."""
        info = self.variable(proc, path[0][0])
        out = [info]
        for name, _ in path[1:]:
            info = self.component(info.get("type"), name) if info else None
            out.append(info)
        return out

    def specifics(self, name: str, seen: set[str] | None = None) -> list[Proc]:
        """The procedures a name stands for (a generic's specifics, an interface body)."""
        seen = seen if seen is not None else set()
        if name in seen:
            return []
        seen.add(name)
        if name.startswith("@iface:"):
            body = self.interfaces.get(name[7:])
            return [body] if body and body.args is not None else []
        if name in self.generics:
            out = [p for s in self.generics[name] for p in self.specifics(s, seen)]
            if out:
                return out
        procs = list(self.procs.get(name, [])) or ([self.interfaces[name]] if name in self.interfaces else [])
        return [p for p in procs if p.args is not None]

    def resolve(
        self, proc: Proc, callee: Path_, actuals: list[tuple[str | None, str]]
    ) -> list[tuple[Proc, str | None]]:
        """The procedures a reference may call, each with its passed-object dummy (None: no passed object)."""
        nargs = len(actuals)
        keywords = [k for k, _ in actuals if k]

        def fits(p: Proc, passed: bool) -> bool:
            n = nargs + (1 if passed else 0)
            if p.args is None or n > len(p.args) or any(k not in p.args for k in keywords):
                return False
            required = [a for a in p.args if not p.decl.get(a, {}).get("optional")]
            return len(required) <= n + len(keywords)

        if len(callee) == 1:
            name = callee[0][0]
            p: Proc | None = proc
            while p is not None:
                if name in p.internal:
                    return [(p.internal[name], None)]
                p = p.host
            if name in self.module_procs.get(proc.module, {}) and name not in self.generics:
                return [(self.module_procs[proc.module][name], None)]
            var = self.variable(proc, name)
            names = [name]
            if var and var.get("base") == "procedure":
                names = ["@iface:" + (var.get("iface") or ""), *sorted(self.pointer_targets.get(name, ()))]
            return [(q, None) for n in names for q in self.specifics(n) if fits(q, False)]
        binding = callee[-1][0]
        info = self.parts(proc, callee[:-1])[-1]
        candidates = self.bindings.get(binding, [])
        if info and info.get("type"):
            chain, t = [], info["type"]
            while t and t in self.types and len(chain) < 20:
                chain.append(t)
                t = self.types[t]["parent"]
            candidates = [c for c in candidates if c[0] in chain] or candidates
        out: list[tuple[Proc, str | None]] = []
        for tname, impl, passing in candidates:
            if impl.startswith("@generic:"):
                specific = impl[9:]
                pairs = [(i2, p2) for t2, i2, p2 in self.bindings.get(specific, []) if t2 == tname]
            else:
                pairs = [(impl, passing)]
            for impl2, passing2 in pairs:
                names = [impl2]
                if impl2.startswith("@iface:"):
                    names += sorted(self.pointer_targets.get(binding, ()))
                for n in names:
                    for q in self.specifics(n):
                        if fits(q, passing2 != "nopass"):
                            out.append((q, None if passing2 == "nopass" else passing2))
        return out


def parse_designator(text: str) -> Path_ | None:
    """``x(i)%y%z(2:3)`` as ``[('x', 'i'), ('y', None), ('z', '2:3')]``; None when not a designator."""
    out: Path_ = []
    text, i = text.strip(), 0
    while True:
        m = re.match(r"\s*([a-z_]\w*)\s*", text[i:], re.I)
        if not m:
            return None
        name, sub = m.group(1).lower(), None
        i += m.end()
        if i < len(text) and text[i] == "(":
            j = match_paren(text, i)
            if j < 0:
                return None
            sub = re.sub(r"\s", "", text[i + 1 : j]).lower()
            i = j + 1
            while i < len(text) and text[i] == " ":
                i += 1
            if i < len(text) and text[i] == "(":  # a substring
                j = match_paren(text, i)
                if j < 0:
                    return None
                sub += "|" + re.sub(r"\s", "", text[i + 1 : j]).lower()
                i = j + 1
        out.append((name, sub))
        while i < len(text) and text[i] == " ":
            i += 1
        if i == len(text):
            return out
        if text[i] != "%":
            return None
        i += 1


def literal(text: str) -> int | None:
    m = LITERAL.fullmatch(text)
    return int(m.group(1)) if m else None


def subscripts_may_meet(s1: str | None, s2: str | None) -> bool:
    """Whether two subscript lists may select a common element (False only when provably apart)."""
    if s1 is None or s2 is None or s1 == s2:
        return True
    a, b = s1.split("|")[0].split(","), s2.split("|")[0].split(",")
    if len(a) != len(b):
        return True
    for x, y in zip(a, b, strict=True):
        if ":" in x or ":" in y:
            rx = (x.split(":") + [""])[:2] if ":" in x else [x, x]
            ry = (y.split(":") + [""])[:2] if ":" in y else [y, y]
            lx, ux, ly, uy = literal(rx[0]), literal(rx[1]), literal(ry[0]), literal(ry[1])
            if (ux is not None and ly is not None and ux < ly) or (uy is not None and lx is not None and uy < lx):
                return False
            continue
        if literal(x) is not None and literal(y) is not None and literal(x) != literal(y):
            return False
        mx = re.fullmatch(r"([a-z_]\w*)([+-]\d+(?:_\w+)?)?", x)
        my = re.fullmatch(r"([a-z_]\w*)([+-]\d+(?:_\w+)?)?", y)
        if mx and my and mx.group(1) == my.group(1):
            ox = literal(mx.group(2).lstrip("+")) if mx.group(2) else 0
            oy = literal(my.group(2).lstrip("+")) if my.group(2) else 0
            if ox != oy:
                return False
    return True


def overlap(pa: Path_, pb: Path_) -> bool:
    """Two designators overlap: the same base, one a prefix of the other, subscripts permitting."""
    for (na, sa), (nb, sb) in zip(pa, pb, strict=False):
        if na != nb or not subscripts_may_meet(sa, sb):
            return False
    return True


def names_overlap(a: list[str], b: list[str]) -> bool:
    return all(x == y for x, y in zip(a, b, strict=False))


def parse_actuals(args: str) -> list[tuple[str | None, str]]:
    out: list[tuple[str | None, str]] = []
    for a in split_top(args):
        a = a.strip()
        if not a:
            continue
        mk = re.match(r"^(\w+)\s*=(?![=>])\s*(.*)$", a, re.S)
        out.append((mk.group(1).lower(), mk.group(2).strip()) if mk else (None, a))
    return out


def references(index: Index, proc: Proc, code: str) -> list[tuple[Path_, list[tuple[str | None, str]], bool]]:
    """The calls and the procedure references of a statement: (callee designator, actuals, a call statement)."""
    low = mask_strings(code.lower())
    out = []
    for m in re.finditer(r"(?<![%\w.])([a-z_]\w*)", low):
        is_call = bool(re.search(r"\bcall\s*$", low[: m.start()]))
        if m.group(1) == "call":
            continue
        j, path, args = m.start(), [], None
        while True:
            mm = re.match(r"([a-z_]\w*)\s*", low[j:])
            if not mm:
                break
            name = mm.group(1)
            j += mm.end()
            if j < len(low) and low[j] == "(":
                k = match_paren(low, j)
                if k < 0:
                    break
                if low[k + 1 :].lstrip().startswith("%"):
                    path.append((name, re.sub(r"\s", "", low[j + 1 : k])))
                    j = low.index("%", k + 1) + 1
                    continue
                path.append((name, None))
                args = code[j + 1 : k]
                break
            path.append((name, None))
            if low[j:].lstrip().startswith("%"):
                j = low.index("%", j) + 1
                continue
            if is_call:
                args = ""
            break
        if args is None:
            continue
        name = path[-1][0]
        if not is_call:
            if len(path) == 1:
                var = index.variable(proc, name)
                if name in STATEMENTS or (var and var.get("base") != "procedure"):
                    continue
                if not (name in index.procs or name in index.generics or name in index.interfaces or var):
                    continue
            else:
                if name not in index.bindings:
                    continue
                info = index.parts(proc, path[:-1])[-1]
                comp = index.component(info.get("type"), name) if info else None
                if comp and comp.get("base") != "procedure":
                    continue
        out.append((path, parse_actuals(args), is_call))
    return out


def aliases_of(statements_: list[Stmt]) -> list[tuple[str, Path_]]:
    """The associate names and pointer assignments of some statements: (name, target designator)."""
    out = []
    for st in statements_:
        low = st.code.lower()
        ma = re.match(r"^(?:\w+\s*:\s*)?associate\s*\(", low)
        if ma:
            j = match_paren(low, ma.end() - 1)
            pairs = [x.split("=>", 1) for x in split_top(low[ma.end() : j]) if "=>" in x]
        else:
            mp = re.match(r"^(?:if\s*\(.*\)\s*)?([a-z_]\w*)\s*=>\s*(.*)$", low)
            pairs = [[mp.group(1), mp.group(2)]] if mp else []
        for lhs, rhs in pairs:
            target = parse_designator(rhs.strip())
            name = lhs.strip()
            if target and re.fullmatch(r"[a-z_]\w*", name) and target[0][0] != name:
                out.append((name, target))
    return out


def expand(amap: dict[str, Path_], path: Path_, depth: int = 0) -> Path_:
    """A designator with its base expanded when it is an associate name or a pointer of the caller."""
    if depth > 4 or path[0][0] not in amap:
        return path
    base = amap[path[0][0]]
    head = [*base[:-1], (base[-1][0], path[0][1] if path[0][1] is not None else base[-1][1])]
    return expand(amap, head + path[1:], depth + 1)


class Checker:
    """The aliasing check over an index."""

    def __init__(self, index: Index) -> None:
        self.index = index
        self.memo: dict[tuple, tuple[bool | None, str]] = {}

    def body(self, p: Proc, dummy: str) -> list[Stmt]:
        """A procedure's statements and those of its internal procedures that see ``dummy`` by host association."""
        out = list(p.body)
        for q in p.internal.values():
            if dummy not in q.decl and dummy not in (q.args or []):
                out += self.body(q, dummy)
        return out

    def changes(self, p: Proc, dummy: str, suffix: list[str], seen: set) -> tuple[bool | None, str]:
        """Whether ``p`` changes ``dummy`` or its part ``dummy%suffix``: True (and where), False, None (unknown)."""
        key = (p.key(), dummy, tuple(suffix))
        if key in seen:
            return False, "recursion"
        seen.add(key)
        decl = p.decl.get(dummy, {})
        if decl.get("value") or decl.get("intent") == "in":
            return False, "intent(in) or value"
        if decl.get("intent") == "out":
            return True, f"{Path(p.file).name}: {p.name}: {dummy} intent(out)"
        if not p.body and (p.is_interface or p.separate):
            return None, f"{p.key()}: no body"
        body = self.body(p, dummy)
        names = {dummy: []}
        for _ in range(2):
            for name, target in aliases_of(body):
                if target[0][0] in names:
                    names.setdefault(name, names[target[0][0]] + [n for n, _ in target[1:]])
        unknown = None

        def hit(text: str) -> bool:
            path = parse_designator(text)
            return bool(path and path[0][0] in names and
                        names_overlap(names[path[0][0]] + [n for n, _ in path[1:]], suffix))

        for st in body:
            where = f"{Path(p.file).name}:{st.line}: {st.code[:80]}"
            low = st.code.lower()
            s = st.code
            if re.match(r"^if\s*\(", low):
                s = s[match_paren(s, s.index("(")) + 1 :].strip()
            if not re.match(r"^(call|if|do|select|case|where|forall|allocate|deallocate|return|exit|cycle|print|"
                            r"write|read|open|close)\b", s, re.I):
                depth, quote = 0, None
                for i, ch in enumerate(s):
                    if quote:
                        quote = None if ch == quote else quote
                    elif ch in "\"'":
                        quote = ch
                    elif ch == "(":
                        depth += 1
                    elif ch == ")":
                        depth -= 1
                    elif ch == "=" and depth == 0:
                        if (i and s[i - 1] in "=<>/") or s[i + 1 : i + 2] in ("=", ">"):
                            continue
                        if hit(s[:i]):
                            return True, where
                        break
            mw = re.match(r"^(?:if\s*\(.*\)\s*)?write\s*\(\s*([a-z_][^,]*?)\s*,", low)
            if mw and hit(mw.group(1)):
                return True, where
            for kw in ("allocate", "deallocate", "move_alloc", "nullify"):
                mk = re.search(r"\b" + kw + r"\s*\(", low)
                if not mk:
                    continue
                j = match_paren(low, mk.end() - 1)
                for a in split_top(low[mk.end() : j]):
                    a = a.strip()
                    if re.match(r"^(stat|errmsg|source|mold)\s*=", a):
                        continue
                    a = re.sub(r"^\w+\s*=\s*", "", a)
                    if kw == "allocate":
                        a = re.sub(r"\([^()]*\)\s*$", "", a)
                    if hit(a):
                        return True, where
            for callee, actuals, _ in references(self.index, p, st.code):
                passed: list[tuple[str | None, Path_]] = []
                if len(callee) > 1:
                    passed.append(("@pass", callee[:-1]))
                for kw, text in actuals:
                    path = parse_designator(text)
                    if path:
                        passed.append((kw, path))
                hits = [(kw, path) for kw, path in passed if path[0][0] in names and
                        names_overlap(names[path[0][0]] + [n for n, _ in path[1:]], suffix)]
                if not hits:
                    continue
                if len(seen) > 4000:
                    unknown = "too deep"
                    continue
                resolved = self.index.resolve(p, callee, actuals)
                if not resolved:
                    unknown = f"{where}: callee not found"
                    continue
                for q, passing in resolved:
                    pdummy, adummies = map_dummies(q, passing, actuals)
                    for kw, path in hits:
                        comp = names[path[0][0]] + [n for n, _ in path[1:]]
                        if kw == "@pass":
                            if passing is None:
                                continue
                            qd = pdummy
                        else:
                            idx = [i for i, (k, t) in enumerate(actuals) if k == kw and parse_designator(t) == path]
                            qd = adummies[idx[0]] if idx else None
                        if qd is None:
                            unknown = f"{where}: dummy not mapped"
                            continue
                        changed, evidence = self.changes(q, qd, suffix[len(comp) :] if len(comp) < len(suffix)
                                                         else [], seen)
                        if changed:
                            return True, f"{where} -> {evidence}"
                        if changed is None:
                            unknown = evidence
        return (None, unknown) if unknown else (False, "")

    def module_variable(self, proc: Proc, name: str) -> bool:
        """Whether a name is a variable of the procedure's module (not a local, a dummy or a host's)."""
        p: Proc | None = proc
        while p is not None:
            if name in p.decl or name in (p.args or []):
                return False
            p = p.host
        decl = self.index.module_vars.get(proc.module, {}).get(name)
        return bool(decl and decl.get("base") != "procedure" and not decl.get("pointer"))

    def changes_module_variable(self, p: Proc, path: Path_, seen: set) -> tuple[bool, str]:
        """Whether ``p``, or a procedure of its module it calls, changes the module variable's part ``path``
        directly (not through a dummy)."""
        name, parts = path[0][0], [n for n, _ in path[1:]]
        if p.key() in seen or len(seen) > 4000 or name in p.decl or name in (p.args or []):
            return False, ""
        seen.add(p.key())

        def hit(text: str) -> bool:
            target = parse_designator(text)
            return bool(target and target[0][0] == name and names_overlap([n for n, _ in target[1:]], parts))

        for st in self.body(p, name):
            where = f"{Path(p.file).name}:{st.line}: {st.code[:80]}"
            low = st.code.lower()
            code = re.sub(r"^if\s*\(.*?\)\s*(?=[a-z_]\w*\s*[(%=])", "", low) if low.startswith("if") else low
            target = re.match(r"^([a-z_][\w%()\s:,+\-*]*?)\s*(?<![=<>/])=(?![=>])", code)
            if target and not re.match(r"^(call|do)\b", code) and hit(target.group(1)):
                return True, where
            for kw in ("allocate", "deallocate", "move_alloc", "nullify"):
                mk = re.search(r"\b" + kw + r"\s*\(", low)
                if mk:
                    args = split_top(low[mk.end() : match_paren(low, mk.end() - 1)])
                    if any(hit(re.sub(r"\([^()]*\)\s*$", "", a.strip()) if kw == "allocate" else a) for a in args):
                        return True, where
            for callee, actuals, _ in references(self.index, p, st.code):
                for q, _ in self.index.resolve(p, callee, actuals):
                    if q.module == p.module:
                        changed, evidence = self.changes_module_variable(q, path, seen)
                        if changed:
                            return True, f"{where} -> {evidence}"
        return False, ""

    def check_call(self, proc: Proc, amap: dict[str, Path_], st: Stmt, callee: Path_,
                   actuals: list[tuple[str | None, str]], is_call: bool) -> list[str]:
        """The findings of one reference."""
        items: list[tuple[object, Path_]] = []
        if len(callee) > 1:
            items.append(("@pass", expand(amap, callee[:-1])))
        for k, (_, text) in enumerate(actuals):
            path = parse_designator(text)
            if path and (self.index.variable(proc, path[0][0]) or path[0][0] in amap):
                items.append((k, expand(amap, path)))
        pairs = [(a, b) for i, a in enumerate(items) for b in items[i + 1 :] if overlap(a[1], b[1])]
        globals_ = [(k, path) for k, path in items if k != "@pass" and self.module_variable(proc, path[0][0])]
        if not pairs and not globals_:
            return []
        resolved = self.index.resolve(proc, callee, actuals)
        if not resolved:
            return [] if not is_call or not pairs else [f"{'%'.join(n for n, _ in callee)}: callee not found"]
        out = []
        for k, path in globals_:  # a module variable's part, which the procedure also reaches through the module
            for q, passing in resolved:
                dummy = map_dummies(q, passing, actuals)[1][k]
                if q.module != proc.module or dummy is None or q.decl.get(dummy, {}).get("value"):
                    continue
                changed, evidence = self.changes_module_variable(q, path, set())
                if changed:
                    out.append(f"{show(path)} (a module variable): {q.key()}({dummy}): {brief(evidence)}")
                    break
        for ia, ib in pairs:
            short, long_ = (ia, ib) if len(ia[1]) <= len(ib[1]) else (ib, ia)
            parts = self.index.parts(proc, long_[1])
            if any(parts[k] and parts[k].get("pointer") for k in range(len(short[1]), len(long_[1]) - 1)):
                continue
            last_pointer = len(long_[1]) > len(short[1]) and bool(parts[-1] and parts[-1].get("pointer"))
            for q, passing in resolved:
                if passing is None and "@pass" in (short[0], long_[0]):
                    continue
                pdummy, adummies = map_dummies(q, passing, actuals)
                ds = pdummy if short[0] == "@pass" else adummies[short[0]]
                dl = pdummy if long_[0] == "@pass" else adummies[long_[0]]
                if ds is None or dl is None:
                    out.append(f"{show(short[1])} <> {show(long_[1])}: {q.key()}: dummies not mapped")
                    continue
                d_s, d_l = q.decl.get(ds, {}), q.decl.get(dl, {})
                if last_pointer and not d_l.get("pointer"):
                    continue
                if d_s.get("value") or d_l.get("value"):
                    continue
                if d_s.get("intent") == "in" and d_l.get("intent") == "in":
                    continue
                if (d_s.get("pointer") or d_s.get("target")) and (d_l.get("pointer") or d_l.get("target")):
                    continue
                suffix = [n for n, _ in long_[1][len(short[1]) :]]
                c1, e1 = self.changes(q, ds, suffix, set())
                c2, e2 = (False, "") if c1 else self.changes(q, dl, [], set())
                if c1 or c2:
                    evidence = brief(e1 if c1 else e2)
                    out.append(f"{show(short[1])} <> {show(long_[1])}: {q.key()}({ds}, {dl}): {evidence}")
                    break
                if c1 is None or c2 is None:
                    out.append(f"{show(short[1])} <> {show(long_[1])}: {q.key()}({ds}, {dl}): unknown: "
                               f"{e1 if c1 is None else e2}")
                    break
        return out

    def run(self) -> list[tuple[str, int, str]]:
        """Every finding: (file, line, text)."""
        out = []
        for proc in self.index.scanned:
            amap = dict(aliases_of(proc.body))
            for st in proc.body:
                if ACCEPT.search(st.comment):
                    continue
                for callee, actuals, is_call in references(self.index, proc, st.code):
                    for finding in self.check_call(proc, amap, st, callee, actuals, is_call):
                        out.append((proc.file, st.line, f"{'%'.join(n for n, _ in callee)}: {finding}"))
        return out


def map_dummies(p: Proc, passing: str | None, actuals: list[tuple[str | None, str]]) -> tuple[str | None, list]:
    """The passed-object dummy and the dummy of each actual argument."""
    args = p.args or []
    pdummy = None
    rest = list(args)
    if passing:
        pdummy = (args[0] if args else None) if passing == "pass" else passing
        rest = [a for a in args if a != pdummy]
    out, i = [], 0
    for kw, _ in actuals:
        if kw:
            out.append(kw)
        else:
            out.append(rest[i] if i < len(rest) else None)
            i += 1
    return pdummy, out


def brief(evidence: str) -> str:
    """A chain of calls as its first and its last link."""
    links = evidence.split(" -> ")
    return evidence if len(links) <= 2 else f"{links[0]} -> ... -> {links[-1]}"


def show(path: Path_) -> str:
    return "%".join(n + (f"({s})" if s else "") for n, s in path)


def check_tree(root: Path, dirs: tuple[str, ...]) -> list[tuple[str, int, str]]:
    """The findings of the sources under ``dirs``."""
    index = Index()
    files = sorted(f for d in dirs for f in (root / d).rglob("*.F90"))
    for f in files:
        index.read(str(f.relative_to(root)), f.read_text(errors="replace"))
    index.finish()
    index.scanned = [p for procs in index.procs.values() for p in procs]
    return sorted(Checker(index).run())


SELF_TEST = r"""
module m
implicit none
type :: inner
   integer :: n = 0
endtype inner
type :: doc_t
   integer :: n = 0
   integer :: a(4) = 0
   integer, pointer :: p(:) => null()
   type(inner) :: in
   character(len=:), allocatable :: s
endtype doc_t
type(doc_t), allocatable :: g(:)
contains
   subroutine bump(k)
   integer, intent(in) :: k
   type(doc_t), allocatable :: grown(:)
   allocate(grown(2 * size(g)))
   call move_alloc(grown, g)
   g(1)%n = k
   endsubroutine bump
   subroutine grow(d, k)
   type(doc_t), intent(inout) :: d
   integer,     intent(in)    :: k
   d%n = d%n + 1
   endsubroutine grow
   subroutine look(d, k)
   type(doc_t), intent(inout) :: d
   integer,     intent(in)    :: k
   d%a(1) = k
   endsubroutine look
   subroutine both_in(d, k)
   type(doc_t), intent(in) :: d
   integer,     intent(in) :: k
   endsubroutine both_in
   subroutine by_value(d, k)
   type(doc_t), intent(inout) :: d
   integer,     value         :: k
   d%n = k
   endsubroutine by_value
   subroutine set_k(d, k)
   type(doc_t), intent(in)    :: d
   integer,     intent(inout) :: k
   k = 0
   endsubroutine set_k
   subroutine via(d, k)
   type(doc_t), intent(inout) :: d
   integer,     intent(in)    :: k
   call grow(d, 1)
   endsubroutine via
   subroutine via_inner(d, k)
   type(doc_t), intent(inout) :: d
   integer,     intent(in)    :: k
   associate(q => d%in)
      q%n = 1
   endassociate
   endsubroutine via_inner
   subroutine twice(a, b)
   integer, intent(in)    :: a(:)
   integer, intent(inout) :: b(:)
   b(1) = a(2)
   endsubroutine twice
   subroutine fill(d, p)
   type(doc_t), intent(inout) :: d
   integer,     intent(inout) :: p(:)
   d%n = 1
   p = 0
   endsubroutine fill
   subroutine calls(d)
   type(doc_t), intent(inout) :: d
   call grow(d, d%n)                ! FOUND: grow sets d%n
   call look(d, d%n)                ! the overlap (d%n) not changed
   call both_in(d, d%n)             ! intent(in) both
   call by_value(d, d%n)            ! value
   call set_k(d, d%n)               ! FOUND: k changed, a part of the intent(in) d
   call via(d, d%n)                 ! FOUND: through grow
   call via_inner(d, d%in%n)        ! FOUND: through an associate name
   call twice(d%a, d%a)             ! FOUND: the same array twice, one changed
   call twice(d%a(1:2), d%a(3:4))   ! apart
   call fill(d, d%p)                ! the pointer's target is not part of d
   call grow(d, d%n)                ! alias-ok: accepted
   ! alias-ok: accepted, from the line above
   call grow(d, d%n)
   call grow(d, &                   ! FOUND: a statement of two lines (reported at its first)
             d%n)
   call grow(d, (d%n))              ! an expression: a copy
   call bump(g(1)%n)                ! FOUND: a module variable the procedure reallocates
   call bump((g(1)%n))              ! a copy
   associate(e => d)
      call grow(e, d%n)             ! FOUND: e is d
   endassociate
   endsubroutine calls
endmodule m
"""


def self_test() -> int:
    """Run the check on the built-in cases; return the number of failures."""
    lines = SELF_TEST.split("\n")
    expected = {i for i, line in enumerate(lines, 1) if "! FOUND" in line}
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "src").mkdir()
        (Path(tmp) / "src" / "m.F90").write_text(SELF_TEST)
        found = {line for _, line, _ in check_tree(Path(tmp), ("src",))}
    failures = 0
    for line in sorted(expected | found):
        ok = (line in expected) == (line in found)
        if not ok:
            failures += 1
            state = "missed" if line in expected else "reported wrongly"
            print(f"self-test: line {line} {state}: {lines[line - 1].strip()}")
    print(f"check_aliasing self-test: {len(expected)} expected, {failures} failure(s)")
    return failures


def main() -> int:
    """Run the check (or its self-test)."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("dirs", nargs="*", default=list(DEFAULT_DIRS), help="source directories (default: %(default)s)")
    parser.add_argument("--self-test", action="store_true", help="run the check on its built-in cases")
    args = parser.parse_args()
    if args.self_test:
        return 1 if self_test() else 0
    root = Path(__file__).resolve().parent.parent
    findings = check_tree(root, tuple(args.dirs))
    for file, line, text in findings:
        print(f"{file}:{line}: {text}")
    print(f"check_aliasing: {len(findings)} finding(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
