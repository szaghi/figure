"""Check FIGURE's Fortran sources for the forms that nvfortran 26.9 compiles wrong (docs/adr/0001-fortran-stack.md).

Seven source patterns, each a defect with a reproducer on szaghi/figure#4 (``move-alloc``, ``hoist``, ``append``,
``select`` and ``move-alloc-dl`` with a canary in figure_test_canaries):

  - ``move-alloc``: ``call move_alloc(from, to)``, ``to`` a local array of a procedure or main program that has
    internal procedures, or a host's local from inside one of them: the array's size is wrong afterwards (a module
    variable, a dummy or a component is right);
  - ``hoist``: in an internal procedure, a loop whose body tests ``size``, ``allocated``, ``ubound`` or ``lbound`` of
    a host's allocatable or pointer array (or of a component of a host's variable) and calls a procedure: ``-O2 -mp``
    reads the size once, before the loop;
  - ``append``: ``x = [x, ...]`` (or ``[..., x]``), an insertion ``x = [x(:k), v, x(k + 1:)]``, a vector subscript
    ``x = x([...])`` or ``x = pack(x, ...)``, ``x`` declared ``type(...)`` or ``class(...)`` in the file: with
    allocatable or deferred-length components, the earlier elements get wrong components (a derived type without them
    is right, but the check does not resolve types: build into a temporary instead);
  - ``select``: in a file that holds a character typed array constructor (``[character(len=...) :: ...]``),
    ``select case`` on a call of a function whose result has deferred length (of the file, or of another scanned file
    when the name is not a variable where it is used), on ``trim``, ``adjustl`` or ``adjustr`` of a deferred-length
    scalar (a variable, a dummy, a module variable, a component), or a call of a function of the file whose result has
    its dummy's length (``character(len=len(s))``) with a variable as the actual: no case matches, the result is
    empty.
  - ``move-alloc-dl``: ``call move_alloc(from, to)`` (keywords too) with an argument a deferred-length scalar
    (``character(len=:), allocatable`` without a dimension): a variable, a dummy, a function result, a host's or the
    module's variable, or a component reference (``x%name``, ``b%all(k)%name``) whose last component a type of a
    scanned file declares so: when FROM got its length from a typed ``allocate(character(len=n) :: from)``, TO gets
    a wrong length (0, or its old one; szaghi/figure#4 N20, #21). An array is right; write ``to = from`` (then
    ``deallocate(from)``) instead.

  - ``stride-expr``: an arithmetic operator applied to a strided section (``x(1::4) * 0.25``, ``y(1:n:2, k) + 1``): the
    expression, assigned to an allocatable or passed as an actual argument, gets the parent array's extent (its
    ``size()`` is right); name the section first, or loop.

  - ``char-length``: ``achar(i)`` or ``char(i)`` with a non-constant ``i`` as an operand of the expression (itself,
    parenthesised or concatenated: ``s = achar(i)``, ``s = s//char(i)``) assigned to a scalar declared
    ``character(len=:), allocatable`` in the procedure, a host or the module (a function result, a dummy and a
    component too): the variable gets the length ``i`` (``len(s) + i`` for the concatenation; szaghi/figure#4). A
    constant argument, a fixed-length or substring target, an array target, ``len(achar(i))`` and an actual argument
    are right; assign the character to a ``character(len=1)`` local, or into a fixed-length buffer, first.

Two more patterns are not wrong code but a heap allocation per execution (szaghi/figure#16 S5, C4; measured with a
malloc counter, gfortran and ifx make none), checked in the library only (``src/lib``):

  - ``temp-actual``: an array-valued expression as an actual argument: an operator, a type conversion or an elemental
    function (``real(v, real64)``, ``abs(v)``, ``-v``, ``p + q``, ``merge(p, q, p > q)``) applied to a whole array or a
    section (an array constructor, a variable, a section, a parenthesised variable, a function result and an
    expression assigned to a variable or reduced by ``sum`` make none); name the value first (a fixed local), or pass
    scalars;
  - ``temp-overlap``: an assignment between two sections of the same array (or substrings of the same variable)
    whose ranges in one dimension differ and are not both constant and disjoint (``c(p + 2:n + 1) = c(p + 1:n)``,
    ``s(2:6) = s(1:5)``); write the loop (backward for a shift up).

Five more are latent nvfortran hazards, checked in the library only:

  - ``ctor-reset``: in a type definition, an array component with a scalar default initializer (``real :: r(4) =
    0.0``; an array constructor, ``(/ ... /)``, ``reshape``, ``spread``, ``pack`` or a named array constant is right):
    ``x = T()`` resets only the first element (HDFor#3 B8); flagged only in a type some structure constructor names
    (``T(...)`` in the library); spell the default as an array constructor (``[0.0, 0.0, 0.0, 0.0]``) or a named
    array, except on a component with explicit bounds (``a(0:1)``): ifx 2026.2 stops on a constructor of such a type
    (szaghi/figure#19 I2): keep the scalar default and reset from a saved default-initialized variable instead;
  - ``host-optional``: in an internal procedure, a reference to an optional dummy of its host (``present(x)``
    included; a local of the same name is right): nvfortran reads a stale value (foresight bug 27); pass the value, or
    ``present(x)``, as an argument; an ``! nvf-ok`` on the host's first line accepts every such reference in it;
  - ``optional-procedure``: a dummy procedure declared ``optional`` (``procedure(...), optional :: f``, an
    ``external`` with ``optional``, or ``optional :: f`` with ``procedure(...) :: f``): an absent one forwarded
    corrupts the hidden length of a character dummy of the call (SELAH); give no optional dummy procedure (a separate
    entry point, or a ``c_funptr``), or never forward it absent and put ``! nvf-ok`` on the procedure's first line;
  - ``stream-close``: ``close`` of a unit opened in the same procedure with ``access='stream'`` for writing
    (``action='write'`` or ``'readwrite'``, ``status='replace'`` or ``'new'``) with no ``flush`` of the unit in
    between: when the bytes cannot be written (a full disk) the runtime frees its buffer twice (HDFor#3 B3); ``flush(u,
    iostat=ios)`` before ``close``, and check ``ios``;
  - ``wall-clock``: ``system_clock`` or ``cpu_time``: nvfortran's ``system_clock`` reads ``gettimeofday`` (it steps
    when the system sets its time) and its ``cpu_time`` returns wall time; call ``figure_time`` (a monotonic clock).
  - ``ctor-assign``: ``x = T(...)``, a structure constructor of a type with allocatable components (directly or in
    a component) assigned to a variable: nvfortran does not free the variable's allocated components (a leak,
    szaghi/figure#19 N28); assign a saved, never written, default-initialized variable of the type instead;

The check is syntactic and conservative: a line may carry ``! nvf-ok: <reason>`` to accept it. Exit status 0 when no
pattern is found, 1 otherwise (each finding printed as ``file:line: pattern: text``). The default directories are
searched for ``*.f90``, ``*.F90`` and ``*.inc`` files. ``--self-test`` runs the check on built-in cases, each of which
must be found or not as stated. Standard library only (Python >= 3.11).
"""

from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

DEFAULT_DIRS = (
    "src/lib",
    "src/tests",
    "src/examples",
    "docs/examples/src",
)
ACCEPT = re.compile(r"!\s*nvf-ok\b", re.I)
PROC = re.compile(
    r"^\s*(?:(?:pure|elemental|impure|recursive|module|simple)\s+)*"
    r"(?:(?:integer|real|logical|complex|character|type|class)\s*(?:\([^)]*\))?\s+)?"
    r"(subroutine|function)\s+(\w+)\s*(\([^)]*\))?\s*(?:result\s*\(\s*(\w+)\s*\))?",
    re.I,
)
END_PROC = re.compile(r"^\s*end\s*(subroutine|function|program)\b", re.I)
PROGRAM = re.compile(r"^\s*program\s+(\w+)", re.I)
INTERFACE = re.compile(r"^\s*(abstract\s+)?interface\b", re.I)
END_INTERFACE = re.compile(r"^\s*end\s*interface\b", re.I)
TYPE_DEF = re.compile(r"^\s*type\s*(?:,[^:]*)?(?:::)?\s*[A-Za-z_]\w*\s*$", re.I)
END_TYPE = re.compile(r"^\s*end\s*type\b", re.I)
CONTAINS = re.compile(r"^\s*contains\b", re.I)
DO = re.compile(r"^\s*(\w+\s*:\s*)?do\b", re.I)
END_DO = re.compile(r"^\s*end\s*do\b", re.I)
CALL = re.compile(r"\bcall\b|%\s*\w+\s*\(", re.I)
SIZE_OF = re.compile(
    r"\b(?:size|allocated|ubound|lbound)\s*\(\s*([A-Za-z_][\w%]*)", re.I
)
COUNTED_DO = re.compile(r"^\s*(\w+\s*:\s*)?do\s+\w+\s*=", re.I)
MOVE_ALLOC = re.compile(r"\bcall\s+move_alloc\s*\((.*)\)", re.I)
TYPED_CHAR_CTOR = re.compile(r"\[\s*character\s*\([^)]*\)\s*::", re.I)
SELECT_CALL = re.compile(
    r"^\s*(?:\w+\s*:\s*)?select\s+case\s*\(\s*([A-Za-z_]\w*)\s*\(", re.I
)
STRIDED = r"[A-Za-z_][\w%]*\s*\((?:[^()]*,)?[^(),]*:[^(),]*:[^(),]*(?:,[^()]*)?\)"
STRIDE_EXPR = re.compile(rf"(?:{STRIDED})\s*(?:[-+/]|\*(?!\*))|(?<![*/])(?:[-+*/])\s*(?:{STRIDED})")
# intrinsics whose result does not carry the expression's extent (sizes, reductions, elementals inside a reduction)
ELEMENTAL_SAFE = {
    "size", "sum", "product", "maxval", "minval", "any", "all", "count", "maxloc", "minloc", "norm2", "dot_product",
    "shape", "ubound", "lbound", "abs", "sqrt", "exp", "log", "log10", "sin", "cos", "tan", "real", "int", "nint",
    "dble", "min", "max", "merge", "ieee_is_nan", "ieee_is_finite",
}
APPEND = re.compile(r"^\s*([A-Za-z_][\w%]*)\s*=\s*\[(.*)\]\s*$", re.I)
# append, widened: x = x([...]) and x = pack(x, ...)
REORDER = re.compile(
    r"^\s*([A-Za-z_][\w%]*)\s*=\s*(?:([A-Za-z_][\w%]*)\s*\(\s*\[|pack\s*\(\s*([A-Za-z_][\w%]*)\s*,)", re.I
)
# select, widened: select case on trim/adjustl/adjustr of a variable
SELECT_EXPR = re.compile(r"^\s*(?:\w+\s*:\s*)?select\s+case\s*\((.*)\)\s*$", re.I)
STRING_WRAPPER = re.compile(r"(trim|adjustl|adjustr)\s*\(", re.I)
# ctor-reset: a component's initializer that is an array (the rest are scalars)
ARRAY_INIT = re.compile(r"\[|\(/|(?:reshape|spread|pack)\s*\(", re.I)
DATA_DECL = re.compile(r"^\s*(integer|real|logical|complex|character|type\s*\(|class\s*\(|double)", re.I)
# optional-procedure, stream-close, wall-clock
PROCEDURE_DECL = re.compile(r"^\s*procedure\s*\(", re.I)
OPTIONAL_STMT = re.compile(r"^\s*optional\s*(?:::)?\s*([A-Za-z_][\w\s,]*)$", re.I)
OPEN = re.compile(r"^\s*(?:if\s*\(.*\)\s*)?open\s*\(", re.I)
CLOSE = re.compile(r"^\s*(?:if\s*\(.*\)\s*)?close\s*\(", re.I)
FLUSH = re.compile(r"^\s*(?:if\s*\(.*\)\s*)?(?:call\s+)?flush\s*(\(.*|[A-Za-z_][\w%]*)", re.I)
CTOR_ASSIGN = re.compile(r"^\s*([A-Za-z_][\w%()]*)\s*=\s*([A-Za-z_]\w*)\s*\(", re.I)
WALL_CLOCK = re.compile(r"(?<![%\w])(?:system_clock|cpu_time)\s*\(", re.I)
# temp-actual, temp-overlap: where they are checked, and what the expressions' names are
HOT_DIRS = ("src/lib/",)
NAME_REF = re.compile(r"([A-Za-z_][\w%]*)\s*\(")
# intrinsics whose result is not an array temporary of the expression (inquiries, reductions, scalar character work)
SCALAR_RESULT = {
    "size", "sum", "product", "maxval", "minval", "any", "all", "count", "maxloc", "minloc", "findloc", "norm2",
    "dot_product", "ubound", "lbound", "shape", "rank", "allocated", "associated", "present", "kind", "len",
    "len_trim", "storage_size", "is_contiguous", "c_loc", "c_associated", "loc", "trim", "adjustl", "adjustr",
    "index", "scan", "verify",
}
# intrinsic elemental (and array) functions: applied to an array, a temporary
INTRINSIC_ARRAY = {
    "abs", "real", "int", "nint", "dble", "sqrt", "exp", "log", "log10", "sin", "cos", "tan", "atan2", "min", "max",
    "merge", "floor", "ceiling", "mod", "modulo", "sign", "iand", "ior", "ieor", "ishft", "btest", "achar", "char",
    "ichar", "iachar", "cmplx", "aimag", "conjg", "transfer", "reshape", "pack", "spread", "matmul", "transpose",
    "cshift", "eoshift", "ieee_is_nan", "ieee_is_finite", "logical",
}
# names followed by a parenthesis that are statements, not references
KEYWORDS = {
    "if", "while", "case", "write", "read", "print", "open", "close", "inquire", "format", "where", "forall",
    "select", "associate", "call", "allocate", "deallocate", "nullify", "character", "type", "class", "integer",
    "complex", "rewind", "flush", "backspace", "endfile", "return", "stop", "error", "intent", "dimension", "go",
}
# char-length: the references, and the intrinsics a constant argument may apply (to constants)
CHAR_REF = re.compile(r"(?<![%\w])(?:achar|char)\s*\(", re.I)
CONSTANT_INTRINSICS = {
    "iachar",
    "ichar",
    "ior",
    "iand",
    "ieor",
    "ishft",
    "not",
    "int",
    "mod",
    "modulo",
    "min",
    "max",
    "abs",
    "kind",
    "len",
    "huge",
}


@dataclass
class Unit:
    """A procedure: its name, lines, declared names, dummies and internal procedures."""

    name: str
    start: int
    dummies: set[str]
    result: str
    end: int = 0
    declared: set[str] = field(default_factory=set)
    movable: set[str] = field(default_factory=set)
    derived: set[str] = field(default_factory=set)
    deferred: set[str] = field(default_factory=set)
    constants: set[str] = field(default_factory=set)
    optionals: set[str] = field(default_factory=set)
    optionals_ok: bool = False
    procedures: dict[str, int] = field(default_factory=dict)
    types: dict[str, str] = field(default_factory=dict)
    internals: list[Unit] = field(default_factory=list)
    host: Unit | None = None


def logical_lines(text: str) -> list[tuple[int, str, bool]]:
    """Return the statements of a free-form source: (first line number, code without comments, accepted)."""
    out: list[tuple[int, str, bool]] = []
    pending, first, accepted = "", 0, False
    for number, raw in enumerate(text.splitlines(), start=1):
        code = strip_comment(raw)
        accepted = accepted or bool(ACCEPT.search(raw))
        if not pending:
            first = number
        piece = code.strip()
        if pending and piece.startswith("&"):
            piece = piece[1:]
        if piece.endswith("&"):
            pending += piece[:-1] + " "
            continue
        statement = (pending + piece).strip()
        pending = ""
        if statement:
            for part in split_semicolons(statement):
                out.append((first, part, accepted))
        accepted = False
    return out


def strip_comment(line: str) -> str:
    """Return the line without its comment, quotes respected."""
    quote = ""
    for k, ch in enumerate(line):
        if quote:
            if ch == quote:
                quote = ""
        elif ch in "'\"":
            quote = ch
        elif ch == "!":
            return line[:k]
    return line


def split_semicolons(statement: str) -> list[str]:
    """Return the statements of a line split at semicolons outside quotes."""
    parts, quote, start = [], "", 0
    for k, ch in enumerate(statement):
        if quote:
            if ch == quote:
                quote = ""
        elif ch in "'\"":
            quote = ch
        elif ch == ";":
            parts.append(statement[start:k].strip())
            start = k + 1
    parts.append(statement[start:].strip())
    return [p for p in parts if p]


def declared_names(statement: str) -> set[str]:
    """Return the names a type declaration statement declares (empty for another statement)."""
    if "::" not in statement or not re.match(
        r"^\s*(integer|real|logical|complex|character|type|class|procedure|double)\b",
        statement,
        re.I,
    ):
        return set()
    entities = statement.split("::", 1)[1]
    depth, names, current = 0, [], ""
    for ch in entities:
        if ch in "([":
            depth += 1
        elif ch in ")]":
            depth -= 1
        elif ch == "," and depth == 0:
            names.append(current)
            current = ""
            continue
        current += ch
    names.append(current)
    return {
        m.group(1).lower() for n in names if (m := re.match(r"\s*([A-Za-z_]\w*)", n))
    }


def split_arguments(text: str) -> list[str]:
    """Return the top-level comma-separated items of an argument list or constructor."""
    depth, items, current, quote = 0, [], "", ""
    for ch in text:
        if quote:
            if ch == quote:
                quote = ""
        elif ch in "'\"":
            quote = ch
        elif ch in "([":
            depth += 1
        elif ch in ")]":
            depth -= 1
        elif ch == "," and depth == 0:
            items.append(current.strip())
            current = ""
            continue
        current += ch
    items.append(current.strip())
    return items


def balanced_end(text: str, start: int) -> int:
    """Return the index of the parenthesis closing the one at start (len(text) when none)."""
    depth = 0
    for k in range(start, len(text)):
        if text[k] == "(":
            depth += 1
        elif text[k] == ")":
            depth -= 1
            if depth == 0:
                return k
    return len(text)


def array_names(statement: str) -> set[str]:
    """Return the arrays a type declaration statement declares (empty for another statement)."""
    if "::" not in statement or not re.match(
        r"^\s*(integer|real|logical|complex|character|type|class|double)\b", statement, re.I
    ):
        return set()
    attributes, entities = statement.split("::", 1)
    dimension = bool(re.search(r"\bdimension\s*\(", attributes, re.I))
    out = set()
    for entity in split_arguments(entities):
        if (m := re.match(r"\s*([A-Za-z_]\w*)\s*(\()?", entity)) and (dimension or m.group(2)):
            out.add(m.group(1).lower())
    return out


def is_designator(text: str) -> bool:
    """Whether text is a name followed only by parenthesised groups and components (a variable, an element, a
    section; or, written the same, a function reference)."""
    t = text.strip()
    m = re.match(r"[A-Za-z_]\w*", t)
    if not m:
        return False
    k = m.end()
    while k < len(t):
        rest = t[k:].lstrip()
        k = len(t) - len(rest)
        if rest.startswith("("):
            k = balanced_end(t, k) + 1
        elif part := re.match(r"%\s*[A-Za-z_]\w*", rest):
            k += part.end()
        else:
            return False
    return True


def mask_calls(expr: str, keep: set[str]) -> str:
    """Return expr with the arguments of the references not named in keep replaced by 0 (their results are not
    temporaries of the expression; a call's own actual arguments are checked as that call's)."""
    out, k = expr, 0
    while m := NAME_REF.search(out, k):
        start = m.end() - 1
        if m.group(1).lower().split("%")[-1] in keep:
            k = start + 1
            continue
        end = balanced_end(out, start)
        out = out[:start] + "(0)" + out[end + 1 :]
        k = start + 3
    return out


def refers_to_array(expr: str, arrays: set[str]) -> bool:
    """Whether expr names a whole array or a section of one (an element does not count)."""
    for m in re.finditer(r"\b([A-Za-z_]\w*)\b(\s*\()?", expr):
        if m.group(1).lower() not in arrays or expr[: m.start()].rstrip().endswith("%"):
            continue
        if not m.group(2):
            return True
        inner = expr[m.end() : balanced_end(expr, m.end() - 1)]
        if any(":" in a for a in split_arguments(inner)):
            return True
    return False


def is_array_expression(actual: str, arrays: set[str], elemental: set[str]) -> bool:
    """Whether an actual argument is an array-valued expression (temp-actual)."""
    a = re.sub(r"^\s*[A-Za-z_]\w*\s*=(?!=)\s*", "", actual).strip()  # a keyword argument's value
    if not a or a.startswith("["):
        return False
    head = re.match(r"([A-Za-z_]\w*)\s*\(", a)
    applied = bool(head) and head.group(1).lower() in INTRINSIC_ARRAY | elemental
    if (is_designator(a) and not applied) or re.fullmatch(r"\(\s*[A-Za-z_][\w%]*\s*\)", a):
        return False
    return refers_to_array(mask_calls(a, (INTRINSIC_ARRAY | elemental | arrays) - SCALAR_RESULT), arrays)


def constant_disjoint(a: str, b: str) -> bool:
    """Whether two subscript triplets are constant ranges that do not overlap."""
    ra, rb = (re.fullmatch(r"(\d+)(?:_\w+)?:(\d+)(?:_\w+)?", t) for t in (a, b))
    if not (ra and rb):
        return False
    return int(ra.group(2)) < int(rb.group(1)) or int(rb.group(2)) < int(ra.group(1))


def single(triplet: str) -> bool:
    """Whether a subscript triplet is a single element written as a range (``k:k``): a copy of one, no temporary."""
    lo, _, hi = triplet.partition(":")
    return lo == hi and ":" not in hi


def deferred_scalars(statement: str) -> set[str]:
    """Return the scalars a declaration statement declares ``character(len=:), allocatable`` (empty otherwise)."""
    spec = re.match(r"^\s*character\s*\(([^()]*)\)", statement, re.I)
    if "::" not in statement or not spec:
        return set()
    attributes, entities = statement.split("::", 1)
    length = spec.group(1).replace(" ", "").lower()
    if not (length == ":" or length.startswith(":,") or "len=:" in length):
        return set()
    if not re.search(r"\ballocatable\b", attributes, re.I) or re.search(
        r"\b(dimension|pointer)\b", attributes, re.I
    ):
        return set()
    out = set()
    for entity in split_arguments(entities):
        if (m := re.match(r"\s*([A-Za-z_]\w*)\s*([(\[])?", entity)) and not m.group(2):
            out.add(m.group(1).lower())
    return out


def deferred_result(statement: str, result: str) -> bool:
    """Whether a declaration statement declares a function's result ``character`` of deferred length."""
    if not result or result not in declared_names(statement) or not re.match(r"^\s*character\b", statement, re.I):
        return False
    spec = statement.split("::", 1)[0].replace(" ", "").lower()
    return "len=:" in spec or "(:)" in spec


def array_constants(statement: str) -> set[str]:
    """Return the named array constants a declaration statement declares (empty for another statement)."""
    if "::" not in statement or not re.search(r"\bparameter\b", statement.split("::", 1)[0], re.I):
        return set()
    return array_names(statement)


def ctor_reset(statement: str, constants: set[str]) -> bool:
    """Whether a component declaration declares an array with a scalar default initializer (constants: the named array
    constants, an initializer that is right)."""
    if "::" not in statement or not DATA_DECL.match(statement):
        return False
    attributes, entities = statement.split("::", 1)
    dimension = bool(re.search(r"\bdimension\s*\(", attributes, re.I))
    for entity in split_arguments(entities):
        if not (m := re.match(r"\s*[A-Za-z_]\w*\s*", entity)):
            continue
        rest, shaped = entity[m.end() :], dimension
        if rest.startswith("("):
            rest, shaped = rest[balanced_end(rest, 0) + 1 :].lstrip(), True
        if not shaped or not re.match(r"=(?![=>])", rest):
            continue
        init = rest[1:].strip()
        if not ARRAY_INIT.match(init) and init.lower() not in constants:
            return True
    return False


def unit_of(args: str) -> str:
    """Return the unit of an ``open``, ``close`` or ``flush`` argument list (``unit=``, ``newunit=`` or the first
    positional item), lower case without blanks ('' when none)."""
    items = split_arguments(args)
    for item in items:
        if m := re.match(r"\s*(?:new)?unit\s*=\s*(.*)$", item, re.I):
            return m.group(1).replace(" ", "").lower()
    if items and not re.match(r"\s*\w+\s*=", items[0]):
        return items[0].replace(" ", "").lower()
    return ""


def statement_arguments(statement: str, keyword: str) -> str:
    """Return the argument list of an I/O statement (``open``, ``close``), after a one-line ``if`` too."""
    m = re.search(rf"(?<![%\w]){keyword}\s*\(", statement, re.I)
    if not m:
        return ""
    return statement[m.end() : balanced_end(statement, m.end() - 1)]


def specifier(args: str, name: str) -> str:
    """Return the constant value of a character specifier of an ``open`` (lower case, '' when absent or not a
    literal)."""
    for item in split_arguments(args):
        if m := re.match(rf"\s*{name}\s*=\s*['\"]\s*(\w+)\s*['\"]\s*$", item, re.I):
            return m.group(1).lower()
    return ""


def wrapped_variable(expr: str) -> str:
    """Return the designator ``trim``, ``adjustl`` or ``adjustr`` (nested too) apply to in expr ('' when expr is not
    such a call of a designator)."""
    e, wrapped = expr.strip(), False
    while (m := STRING_WRAPPER.match(e)) and balanced_end(e, m.end() - 1) == len(e) - 1:
        e, wrapped = e[m.end() : -1].strip(), True
    return e if wrapped and is_designator(e) else ""


def referenced_names(statement: str) -> set[str]:
    """Return the names a statement references (lower case): not in quotes, not components, not keywords of an
    argument list, not operators nor exponents."""
    code = re.sub(r"'[^']*'|\"[^\"]*\"", "''", statement)
    code = re.sub(r"\.[A-Za-z]+\.", " ", code)
    code = re.sub(r"%\s*[A-Za-z_]\w*", "%", code)
    out = set()
    for m in re.finditer(r"(?<![%\w.])([A-Za-z_]\w*)", code):
        if re.match(r"\s*=(?![=>])", code[m.end() :]) and re.search(r"[(,]\s*$", code[: m.start(1)]):
            continue  # a keyword argument
        out.add(m.group(1).lower())
    return out


TypeTable = dict[str, tuple[str, dict[str, str]]]


def type_definitions(lines: list[tuple[int, str, bool]]) -> TypeTable:
    """Return the derived types a source defines: name -> (parent type or '', component -> ``'dl'`` for a
    deferred-length scalar, ``'type:<name>'`` for a derived type, ``'other'`` else)."""
    table: TypeTable = {}
    current: dict[str, str] | None = None
    for _, statement, _ in lines:
        if TYPE_DEF.match(statement):
            name = re.search(r"([A-Za-z_]\w*)\s*$", statement).group(1).lower()
            parent = re.search(r"\bextends\s*\(\s*(\w+)", statement, re.I)
            current = {}
            table[name] = (parent.group(1).lower() if parent else "", current)
        elif END_TYPE.match(statement):
            current = None
        elif current is not None and not PROCEDURE_DECL.match(statement):
            if m := re.match(r"^\s*(?:type|class)\s*\(\s*(\w+)", statement, re.I):
                current.update(dict.fromkeys(declared_names(statement), f"type:{m.group(1).lower()}"))
            else:
                current.update(dict.fromkeys(declared_names(statement), "other"))
                current.update(dict.fromkeys(deferred_scalars(statement), "dl"))
    return table


def deferred_result_functions(lines: list[tuple[int, str, bool]]) -> set[str]:
    """Return the functions of a source whose result is ``character`` of deferred length (interface bodies not)."""
    out: set[str] = set()
    stack: list[tuple[str, str]] = []
    in_interface, in_type = 0, False
    for _, statement, _ in lines:
        if TYPE_DEF.match(statement) or END_TYPE.match(statement):
            in_type = bool(TYPE_DEF.match(statement))
            continue
        if INTERFACE.match(statement) or END_INTERFACE.match(statement):
            in_interface += 1 if INTERFACE.match(statement) else -1
            continue
        if in_type or in_interface:
            continue
        if (match := PROC.match(statement)) and not re.match(r"^\s*end\b", statement, re.I):
            name = match.group(2).lower()
            result = (match.group(4) or name).lower() if match.group(1).lower() == "function" else ""
            stack.append((name, result))
        elif END_PROC.match(statement) and stack:
            stack.pop()
        elif stack and deferred_result(statement, stack[-1][1]):
            out.add(stack[-1][0])
    return out


def assignment_sides(statement: str) -> tuple[str, str] | None:
    """Return the variable and the expression of an assignment statement, the action statement of a one-line ``if``
    too (None for another statement)."""
    code = re.sub(r"'[^']*'|\"[^\"]*\"", "''", statement)
    if m := re.match(r"^\s*if\s*\(", code, re.I):
        code = code[balanced_end(code, m.end() - 1) + 1 :]
        if re.match(r"\s*then\b", code, re.I):
            return None
    depth = 0
    for k, ch in enumerate(code):
        if ch in "([":
            depth += 1
        elif ch in ")]":
            depth -= 1
        elif ch == "=" and depth == 0:
            if code[k + 1 : k + 2] in ("=", ">") or (k and code[k - 1] in "=<>/"):
                return None
            lhs = code[:k].strip()
            return (lhs, code[k + 1 :]) if is_designator(lhs) else None
    return None


def operand_of(expr: str, at: int) -> bool:
    """Whether the reference at `at` is an operand of the expression (itself or parenthesised), not an actual argument
    of a reference nor an item of an array constructor."""
    depth = 0
    for k in range(at - 1, -1, -1):
        if expr[k] in ")]":
            depth += 1
        elif expr[k] in "([":
            if depth:
                depth -= 1
            elif expr[k] == "[" or re.search(r"\w\s*$", expr[:k]):
                return False
    return True


def constant_argument(args: str, constants: set[str]) -> bool:
    """Whether the character code of an ``achar``/``char`` argument list is a constant expression: literals, named
    constants and the intrinsics of ``CONSTANT_INTRINSICS`` applied to them."""
    items = [a for a in split_arguments(args) if not re.match(r"\s*kind\s*=", a, re.I)]
    code = re.sub(r"^\s*i\s*=(?!=)", "", items[0] if items else "", flags=re.I)
    code = re.sub(r"'[^']*'|\"[^\"]*\"|\.[A-Za-z]+\.", " ", code)
    code = re.sub(r"\b\d+(?:_\w+)?", " ", code)
    names = {n.lower() for n in re.findall(r"[A-Za-z_]\w*", code)}
    return names <= constants | CONSTANT_INTRINSICS


def check_temporaries(lines: list[tuple[int, str, bool]], text: str) -> list[tuple[int, str, str]]:
    """Return the temp-actual and temp-overlap findings of a source's statements."""
    elemental = {
        m.group(1).lower()
        for m in re.finditer(
            r"^\s*(?:\w+\s+)*elemental\s+(?:\w+\s+)*(?:function|subroutine)\s+(\w+)", text, re.I | re.M
        )
    }
    module_arrays: set[str] = set()
    scopes: list[set[str]] = []
    findings: list[tuple[int, str, str]] = []
    in_type, in_interface = False, 0
    for number, statement, _ in lines:
        if TYPE_DEF.match(statement) or END_TYPE.match(statement):
            in_type = bool(TYPE_DEF.match(statement))
            continue
        if INTERFACE.match(statement) or END_INTERFACE.match(statement):
            in_interface += 1 if INTERFACE.match(statement) else -1
            continue
        if in_type or in_interface:
            continue
        if PROC.match(statement) and not re.match(r"^\s*end\b", statement, re.I):
            scopes.append(set())
            continue
        if END_PROC.match(statement) and scopes:
            scopes.pop()
            continue
        if names := array_names(statement):
            (scopes[-1] if scopes else module_arrays).update(names)
            continue
        if not scopes:
            continue
        arrays = module_arrays.union(*scopes)
        code = re.sub(r"'[^']*'|\"[^\"]*\"", "''", statement)
        for m in NAME_REF.finditer(code):  # every call and function reference, nested ones too
            name = m.group(1).lower()
            last = name.split("%")[-1]
            if name in arrays or last in arrays or last in SCALAR_RESULT | INTRINSIC_ARRAY | KEYWORDS:
                continue
            args = code[m.end() : balanced_end(code, m.end() - 1)]
            if any(is_array_expression(a, arrays, elemental) for a in split_arguments(args)):
                findings.append((number, "temp-actual", statement))
                break
        else:
            lhs = re.match(r"^\s*([A-Za-z_][\w%]*)\s*\(", code)
            if not lhs:
                continue
            end = balanced_end(code, lhs.end() - 1)
            base = lhs.group(1).lower()
            if not re.match(r"^\s*=(?!=)", code[end + 1 :]):
                continue
            left = [a.replace(" ", "") for a in split_arguments(code[lhs.end() : end])]
            for m in NAME_REF.finditer(code[end + 1 :]):
                if m.group(1).lower() != base:
                    continue
                rhs = code[end + 1 :]
                right = [a.replace(" ", "") for a in split_arguments(rhs[m.end() : balanced_end(rhs, m.end() - 1)])]
                if len(right) == len(left) and any(
                    ":" in x and ":" in y and x != y and not constant_disjoint(x, y) and not (single(x) and single(y))
                    for x, y in zip(left, right)
                ):
                    findings.append((number, "temp-overlap", statement))
                    break
    return findings


def check_source(
    path: str,
    text: str,
    derived_elsewhere: frozenset[str] = frozenset(),
    hot: bool | None = None,
    deferred_elsewhere: frozenset[str] = frozenset(),
    constants_elsewhere: frozenset[str] = frozenset(),
    results_elsewhere: frozenset[str] = frozenset(),
    array_constants_elsewhere: frozenset[str] = frozenset(),
    lines: list[tuple[int, str, bool]] | None = None,
    types_elsewhere: TypeTable | None = None,
    constructed: frozenset[str] | None = None,
    owning_types: frozenset[str] = frozenset(),
) -> list[tuple[int, str, str]]:
    """Return the findings of one source file: (line, pattern, statement); derived_elsewhere: the components other
    files' type definitions declare ``type(...)`` or ``class(...)``; hot: check the temporaries and the latent hazards
    (default: a file under ``HOT_DIRS``); deferred_elsewhere: the components other files' type definitions declare
    ``character(len=:), allocatable``; constants_elsewhere: the named constants other files' modules declare;
    results_elsewhere: the functions of other files whose result has deferred length; array_constants_elsewhere: the
    named array constants other files' modules declare; lines: the logical lines of text, when already split;
    types_elsewhere: the derived types other files define (``type_definitions``)."""
    if lines is None:
        lines = logical_lines(text)
    type_table: TypeTable = {**(types_elsewhere or {}), **type_definitions(lines)}
    owning_here = set(owning_types) | owning_types_of([lines])
    # ctor-assign: the types visible here (defined in the file or imported by name; any, after a use without only)
    defined_here = set(type_definitions(lines))
    imported_here: set[str] = set()
    use_all = False
    for _, statement, _ in lines:
        if um := re.match(r"^\s*use\b(?:\s*,\s*(non_)?intrinsic)?\s*(?:::)?\s*\w+\s*(,\s*only\s*:(.*))?$", statement, re.I):
            if um.group(1) is None and re.search(r"\bintrinsic\b", statement.split("::")[0], re.I):
                continue
            if um.group(2):
                imported_here |= {i.split("=>")[0].strip().lower() for i in um.group(3).split(",") if i.strip()}
            else:
                use_all = True
    module_types: dict[str, str] = {}
    findings: list[tuple[int, str, str]] = []
    if hot is None:
        hot = any(d in Path(path).as_posix() for d in HOT_DIRS)
    if hot:
        findings += check_temporaries(lines, text)
    units: list[Unit] = []
    stack: list[Unit] = []
    module_names: set[str] = set()
    derived: set[str] = set(derived_elsewhere)
    module_derived: set[str] = set()
    module_deferred: set[str] = set()
    module_constants: set[str] = set(constants_elsewhere)
    deferred_components: set[str] = set(deferred_elsewhere)
    deferred_results: set[str] = set()
    length_of_dummy: set[str] = set()
    has_typed_ctor = any(TYPED_CHAR_CTOR.search(s) for _, s, _ in lines)
    array_constants_here: set[str] = set(array_constants_elsewhere)
    for _, statement, _ in lines:
        array_constants_here |= array_constants(statement)
    in_interface = 0
    in_type = False

    current_type = ""
    iface_ok = False  # `! nvf-ok` on the header of the interface body being read
    for number, statement, declared_ok in lines:
        if in_interface and PROC.match(statement) and not re.match(r"^\s*end\b", statement, re.I):
            iface_ok = declared_ok  # a separate module procedure's interface: its body carries the same mark
        if TYPE_DEF.match(statement):
            in_type = True
            named = re.match(r"^\s*type\s*(?:,[^:]*)?(?:::)?\s*([A-Za-z_]\w*)", statement, re.I)
            current_type = named.group(1).lower() if named else ""
            continue
        if END_TYPE.match(statement):
            in_type = False
            continue
        if in_type:  # a component: of a derived type, or not
            if re.match(r"^\s*(type|class)\s*\(", statement, re.I):
                derived |= declared_names(statement)
            deferred_components |= deferred_scalars(statement)
            if (
                hot
                and (constructed is None or current_type in constructed)
                and ctor_reset(statement, array_constants_here)
            ):
                findings.append((number, "ctor-reset", statement))
            continue
        # optional-procedure: the dummy procedures declared optional in one statement (interface bodies too)
        if (
            hot
            and not (stack and stack[-1].optionals_ok)  # `! nvf-ok` on the header accepts its optional procedures
            and not (in_interface and iface_ok)  # ... on an interface body's header too
            and (PROCEDURE_DECL.match(statement) or re.search(r"\bexternal\b", statement.split("::", 1)[0], re.I))
            and "::" in statement
            and re.search(r"\boptional\b", statement.split("::", 1)[0], re.I)
        ):
            findings.append((number, "optional-procedure", statement))
        if INTERFACE.match(statement):
            in_interface += 1
            continue
        if END_INTERFACE.match(statement):
            in_interface -= 1
            continue
        if in_interface:
            if re.match(r"^\s*end\s*(function|subroutine|procedure)\b", statement, re.I):
                iface_ok = False
            continue
        if (program := PROGRAM.match(statement)) and not stack:
            unit = Unit(program.group(1).lower(), number, set(), "")
            stack.append(unit)
            units.append(unit)
            continue
        match = PROC.match(statement)
        if match and not re.match(r"^\s*end\b", statement, re.I):
            dummies = {
                d.strip().lower()
                for d in (match.group(3) or "()")[1:-1].split(",")
                if d.strip()
            }
            name = match.group(2).lower()
            result = (
                (match.group(4) or name).lower()
                if match.group(1).lower() == "function"
                else ""
            )
            unit = Unit(
                name, number, dummies, result, host=stack[-1] if stack else None
            )
            unit.optionals_ok = declared_ok  # `! nvf-ok` on the header: its internal procedures may read its optionals
            if stack:
                stack[-1].internals.append(unit)
            stack.append(unit)
            units.append(unit)
            continue
        if END_PROC.match(statement) and stack:
            stack.pop().end = number
            continue
        names = declared_names(statement)
        is_derived = bool(re.match(r"^\s*(type|class)\s*\(", statement, re.I))
        typed = re.match(r"^\s*(?:type|class)\s*\(\s*(\w+)", statement, re.I)
        (stack[-1].types if stack else module_types).update(
            dict.fromkeys(names, typed.group(1).lower() if typed else "")
        )
        is_constant = bool(
            names and re.search(r"\bparameter\b", statement.split("::", 1)[0], re.I)
        )
        if stack:
            unit = stack[-1]
            unit.declared |= names
            unit.deferred |= deferred_scalars(statement)
            if is_constant:
                unit.constants |= names
            if is_derived:
                unit.derived |= names
            if names and re.search(r"\boptional\b", statement.split("::", 1)[0], re.I):
                unit.optionals |= names
            elif m := OPTIONAL_STMT.match(statement):
                unit.optionals |= {n.strip().lower() for n in m.group(1).split(",") if n.strip()}
            if PROCEDURE_DECL.match(statement):
                unit.procedures.update(dict.fromkeys(names, number))
            if re.search(
                r"\b(allocatable|pointer)\b", statement.split("::", 1)[0], re.I
            ):
                unit.movable |= names
            if (
                unit.result
                and unit.result in names
                and re.match(r"^\s*character\b", statement, re.I)
            ):
                spec = statement.split("::", 1)[0].replace(" ", "").lower()
                if "len=:" in spec or "(:)" in spec:
                    deferred_results.add(unit.name)
                if "len=len(" in spec:
                    length_of_dummy.add(unit.name)
        else:
            module_names |= names
            module_deferred |= deferred_scalars(statement)
            if is_constant:
                module_constants |= names
            if is_derived:
                module_derived |= names

    def owner(number: int) -> Unit | None:
        """Return the innermost procedure holding a line."""
        best = None
        for unit in units:
            if unit.start <= number <= unit.end and (
                best is None or unit.start > best.start
            ):
                best = unit
        return best

    def local_of(unit: Unit, name: str) -> bool:
        """Whether name is a local of unit (declared there, not a dummy nor the result)."""
        return (
            name in unit.declared and name not in unit.dummies and name != unit.result
        )

    def named_in_scope(unit: Unit | None, name: str) -> bool:
        """Whether name is declared (or a dummy, the result, a procedure) in unit or one of its hosts."""
        while unit is not None:
            if name in unit.declared or name in unit.dummies or name == unit.result or name == unit.name:
                return True
            unit = unit.host
        return False

    def host_associated(unit: Unit, name: str) -> bool:
        """Whether name, used in an internal procedure, is its host's (local or dummy)."""
        return (
            unit.host is not None
            and name not in unit.declared
            and name not in unit.dummies
            and (name in unit.host.declared or name in unit.host.dummies)
        )

    def chain_of(unit: Unit, attribute: str) -> list[set[str]]:
        """Return a set attribute of a procedure and of its hosts."""
        out: list[set[str]] = []
        scope: Unit | None = unit
        while scope is not None:
            out.append(getattr(scope, attribute))
            scope = scope.host
        return out

    def deferred_target(variable: str, unit: Unit) -> bool:
        """Whether an assignment's variable is a scalar of deferred length: a whole variable declared so where it is
        visible (the procedure, the hosts, the module), or a component declared so in a type definition."""
        v = variable.strip().lower()
        if v.endswith(")"):  # a substring or an element: its length is fixed
            return False
        if "%" in v:
            return v.rsplit("%", 1)[1].strip() in deferred_components
        scope: Unit | None = unit
        while scope is not None:
            if v in scope.declared:
                return v in scope.deferred
            scope = scope.host
        return v in module_deferred

    def reallocatable_in_host(unit: Unit, name: str) -> bool:
        """Whether name (a whole array or a component) is a host's array that a call can reallocate: an allocatable or
        pointer local or dummy of the host, or a component of the host's local or dummy."""
        base = name.split("%")[0]
        if unit.host is None or not host_associated(unit, base):
            return False
        return "%" in name or base in unit.host.movable

    def stride_expr_exposed(code: str, at: int, unit: Unit | None) -> bool:
        """Whether the expression at `at` is an actual argument of a call or of a non-intrinsic function, or the
        right side of an assignment to an allocatable or pointer variable."""
        depth = 0
        for k in range(at - 1, -1, -1):  # the innermost parenthesis enclosing the expression, and its name
            if code[k] == ")":
                depth += 1
            elif code[k] == "(":
                if depth == 0:
                    name = re.search(r"([A-Za-z_]\w*)\s*$", code[:k])
                    if re.match(r"^\s*call\b", code, re.I) and code.find("(") == k:
                        return True
                    if name and name.group(1).lower() not in ELEMENTAL_SAFE:
                        return True
                    if not name:  # a parenthesised operand: look further out
                        continue
                    return False
                depth -= 1
        lhs = re.match(r"^\s*([A-Za-z_][\w%]*)\s*=(?!=)", code)
        if not lhs:
            return False
        base = lhs.group(1).lower().split("%")
        if len(base) > 1:  # a component: its attributes are not resolved here
            return True
        scope = unit
        while scope is not None:
            if base[0] in scope.declared:
                return base[0] in scope.movable
            scope = scope.host
        return False

    def visible_variable(name: str, unit: Unit | None) -> bool:
        """Whether name is declared where it is used (the procedure, the hosts, the module): not a function of
        another file."""
        return name in module_names or (unit is not None and any(name in s for s in chain_of(unit, "declared")))

    def of_derived_type(target: str, unit: Unit | None) -> bool:
        """Whether an assignment's variable is declared ``type(...)`` or ``class(...)``: a component in a type of this
        file or another, a variable where it is visible (its procedure, the hosts, the module)."""
        if "%" in target:
            return target.split("%")[-1] in derived
        scope = unit
        while scope is not None:
            if target in scope.declared:
                return target in scope.derived
            scope = scope.host
        return target in module_derived

    def component_kind(type_name: str, component: str) -> str:
        """Return a component's kind in a type of the table (its parents searched): 'dl', 'type:<name>', 'other', or
        '' when the type or the component is not known."""
        seen: set[str] = set()
        while type_name in type_table and type_name not in seen:
            seen.add(type_name)
            parent, components = type_table[type_name]
            if component in components:
                return components[component]
            type_name = parent
        return ""

    def deferred_argument(reference: str, unit: Unit) -> bool | None:
        """Whether a ``move_alloc`` argument is a deferred-length scalar: a variable where it is visible, or a
        component through the types of its base and its parts (None when not resolved)."""
        parts = [re.sub(r"\(.*", "", p).strip() for p in re.sub(r"\s+", "", reference.lower()).split("%")]
        if not re.search(r"%|^[a-z_]\w*$", reference.strip().lower().replace(" ", "")):
            return False  # an element or a substring
        base, kind = parts[0], ""
        scope: Unit | None = unit
        while scope is not None:
            if base in scope.declared:
                kind = "dl" if base in scope.deferred else scope.types.get(base, "") and f"type:{scope.types[base]}"
                break
            scope = scope.host
        else:
            if base not in module_names:
                return None
            kind = "dl" if base in module_deferred else module_types.get(base, "") and f"type:{module_types[base]}"
        if len(parts) == 1:
            return kind == "dl"
        for component in parts[1:]:
            if not kind.startswith("type:"):
                return None
            kind = component_kind(kind[5:], component)
        return kind == "dl" if kind else None

    if hot:  # optional-procedure: ``optional :: f`` and ``procedure(...) :: f`` in two statements
        text_of = {number: statement for number, statement, _ in lines}
        for unit in units:
            for name, number in unit.procedures.items():
                if name in unit.optionals and not unit.optionals_ok:
                    findings.append((number, "optional-procedure", text_of[number]))

    procedures_here = {u.name for u in units}  # ctor-assign: a call of one is not a constructor
    loop_depth, loop_lines, loop_start = 0, [], 0
    accepted_lines: set[int] = set()
    streams: dict[str, int] = {}  # stream-close: the units opened for stream writing, not flushed since
    streams_of: Unit | None = None
    for number, statement, accepted in lines:
        unit = owner(number)
        if accepted:
            accepted_lines.add(number)
        # move-alloc-dl: a deferred-length scalar moved
        if (m := MOVE_ALLOC.search(statement)) and unit is not None:
            args = split_arguments(m.group(1))
            keyword = {
                k.group(1).lower(): k.group(2) for a in args if (k := re.match(r"\s*(\w+)\s*=(?!=)\s*(.*)$", a))
            }
            moved = [a for a in args[:2] if not re.match(r"\s*\w+\s*=(?!=)", a)]
            moved += [keyword[k] for k in ("from", "to") if k in keyword]
            verdicts = [deferred_argument(a, unit) for a in moved if is_designator(a)]
            if True in verdicts or (  # neither resolved: the last component's name, declared so in some type
                False not in verdicts
                and any("%" in a and deferred_target(a.replace(" ", ""), unit) for a in moved if is_designator(a))
            ):
                findings.append((number, "move-alloc-dl", statement))
        if hot:
            code = re.sub(r"'[^']*'|\"[^\"]*\"", "''", statement)
            # ctor-assign: a structure constructor of a type with allocatable parts assigned to a variable
            if (
                (m := CTOR_ASSIGN.match(code))
                and m.group(2).lower() in owning_here
                and "::" not in code
                and not named_in_scope(unit, m.group(2).lower())  # a variable or a function of the scope, not a type
                and m.group(2).lower() not in procedures_here  # a procedure of the file
                and (use_all or m.group(2).lower() in defined_here | imported_here)  # a type visible here
            ):
                findings.append((number, "ctor-assign", statement))
            # wall-clock
            if WALL_CLOCK.search(code):
                findings.append((number, "wall-clock", statement))
            # host-optional: an internal procedure's reference to its host's optional dummy
            if unit is not None and unit.host is not None and any(
                not unit.host.optionals_ok
                and name in unit.host.optionals
                and name in unit.host.dummies
                and host_associated(unit, name)
                for name in referenced_names(statement)
            ):
                findings.append((number, "host-optional", statement))
            # stream-close: the units of a procedure opened for stream writing, closed with no flush in between
            if unit is not streams_of:
                streams, streams_of = {}, unit
            if OPEN.match(code):
                args = statement_arguments(statement, "open")
                writes = specifier(args, "action") in ("write", "readwrite") or specifier(args, "status") in (
                    "replace",
                    "new",
                )
                if specifier(args, "access") == "stream" and writes and (u := unit_of(args)):
                    streams[u] = number
            elif m := FLUSH.match(code):
                target = m.group(1)
                if target.startswith("("):
                    target = unit_of(target[1 : balanced_end(target, 0)])
                streams.pop(target.replace(" ", "").lower(), None)
            elif CLOSE.match(code):
                if streams.pop(unit_of(statement_arguments(statement, "close")), None) is not None:
                    findings.append((number, "stream-close", statement))
        # move-alloc
        if (m := MOVE_ALLOC.search(statement)) and unit is not None:
            args = split_arguments(m.group(1))
            to = re.sub(
                r"^\s*to\s*=\s*", "", args[1] if len(args) > 1 else "", flags=re.I
            ).lower()
            if re.fullmatch(r"[a-z_]\w*", to) and (
                (unit.internals and local_of(unit, to))
                or (
                    unit.host is not None
                    and host_associated(unit, to)
                    and local_of(unit.host, to)
                )
            ):
                findings.append((number, "move-alloc", statement))
        # append
        if (m := APPEND.match(statement)) and "::" not in m.group(2):
            target = m.group(1).lower()
            items = [i.lower().replace(" ", "") for i in split_arguments(m.group(2))]
            sections = [bool(re.match(rf"{re.escape(target)}\(", i)) for i in items]  # x(:k), x(k + 1:)
            inserted = any(sections) and not all(sections)  # only sections of x: a removal, shown right
            if (target in items or inserted) and of_derived_type(target, unit):
                findings.append((number, "append", statement))
        elif (m := REORDER.match(statement)) and (
            (m.group(1).lower() == (m.group(2) or m.group(3)).lower()) and of_derived_type(m.group(1).lower(), unit)
        ):
            findings.append((number, "append", statement))
        # stride-expr: as an actual argument, or assigned to an allocatable (a fixed-shape target is right)
        code = re.sub(r"'[^']*'|\"[^\"]*\"", "''", statement)
        for m in STRIDE_EXPR.finditer(code):
            if stride_expr_exposed(code, m.start(), unit):
                findings.append((number, "stride-expr", statement))
                break
        # char-length: achar/char of a non-constant, an operand of an expression assigned to a deferred-length scalar
        if unit is not None and (sides := assignment_sides(statement)):
            if deferred_target(sides[0], unit):
                constants = module_constants.union(*chain_of(unit, "constants"))
                for m in CHAR_REF.finditer(sides[1]):
                    args = sides[1][m.end() : balanced_end(sides[1], m.end() - 1)]
                    if operand_of(sides[1], m.start()) and not constant_argument(
                        args, constants
                    ):
                        findings.append((number, "char-length", statement))
                        break
        # select
        if has_typed_ctor:
            if (m := SELECT_CALL.match(statement)) and (
                (name := m.group(1).lower()) in deferred_results
                or (name in results_elsewhere and not visible_variable(name, unit))
            ):
                findings.append((number, "select", statement))
            elif (
                unit is not None
                and (m := SELECT_EXPR.match(statement))
                and (variable := wrapped_variable(m.group(1)))
                and deferred_target(variable.replace(" ", ""), unit)
            ):
                findings.append((number, "select", statement))
            for name in length_of_dummy:
                for call in re.finditer(rf"\b{name}\s*\(([^()]*)\)", statement, re.I):
                    if unit is not None and unit.name == name:
                        continue
                    if any(
                        re.fullmatch(r"[A-Za-z_][\w%]*", a)
                        for a in split_arguments(call.group(1))
                    ):
                        findings.append((number, "select", statement))
        # hoist: loops of internal procedures
        if unit is not None and unit.host is not None:
            if DO.match(statement):
                if loop_depth == 0:
                    loop_lines, loop_start = [], number
                loop_depth += 1
            if loop_depth:
                loop_lines.append(statement)
            if END_DO.match(statement) and loop_depth:
                loop_depth -= 1
                if loop_depth == 0:
                    # a counted loop's bounds are evaluated once by the standard: only its body's tests count
                    body = "\n".join(
                        loop_lines[1:]
                        if COUNTED_DO.match(loop_lines[0])
                        else loop_lines
                    )
                    tested = {n.lower() for n in SIZE_OF.findall(body)}
                    if CALL.search(body) and any(
                        reallocatable_in_host(unit, n) for n in tested
                    ):
                        findings.append((loop_start, "hoist", loop_lines[0]))
        else:
            loop_depth = 0
    return sorted({f for f in findings if f[0] not in accepted_lines})


SELF_TESTS: list[
    tuple[str, str, set[str]] | tuple[str, str, set[str], bool] | tuple[str, str, set[str], bool, dict[str, set[str]]]
] = [
    (
        "an elemental expression of a strided section",
        """subroutine s(xs, ys)
real, intent(in) :: xs(:), ys(:, :)
call plot(xs(1::4) * 0.25, 1.0 + ys(1:41:4, 2))
endsubroutine
""",
        {"stride-expr"},
    ),
    (
        "a strided expression assigned to an allocatable",
        """subroutine s(xs)
real, intent(in) :: xs(:)
real, allocatable :: t(:)
t = xs(1::4) * 0.25
endsubroutine
""",
        {"stride-expr"},
    ),
    (
        "a strided expression assigned to a fixed-shape array or section, or reduced (right)",
        """subroutine s(xs)
real, intent(in) :: xs(:)
real :: t(11), r(4)
t = xs(1::4) * 0.25
r(1:3:2) = r(1:3:2) - 1.0
print *, size(xs(1::4) * 0.25), sum(xs(1::2) * 2.0)
endsubroutine
""",
        set(),
    ),
    (
        "a strided section passed as it is, and a contiguous section in an expression (right)",
        """subroutine s(xs)
real, intent(in) :: xs(:)
call plot(xs(1::4), xs(1:10) * 2.0)
endsubroutine
""",
        set(),
    ),
    (
        "move_alloc into a host local",
        """subroutine outer()
real, allocatable :: a(:), b(:)
allocate(b(3))
call move_alloc(b, a)
contains
subroutine inner()
endsubroutine
endsubroutine
""",
        {"move-alloc"},
    ),
    (
        "move_alloc into a dummy (right)",
        """subroutine outer(a)
real, allocatable, intent(inout) :: a(:)
real, allocatable :: b(:)
allocate(b(3))
call move_alloc(b, a)
contains
subroutine inner()
endsubroutine
endsubroutine
""",
        set(),
    ),
    (
        "size of a host array in an internal loop",
        """subroutine outer()
real, allocatable :: field(:)
call t()
contains
subroutine t()
integer :: k
do k = 1, 10
   if (size(field) > 0) exit
   call grow()
enddo
endsubroutine
subroutine grow()
endsubroutine
endsubroutine
""",
        {"hoist"},
    ),
    (
        "size of a local in an internal loop (right)",
        """subroutine outer()
call t()
contains
subroutine t()
real, allocatable :: field(:)
integer :: k
do k = 1, 10
   if (size(field) > 0) exit
   call grow()
enddo
endsubroutine
endsubroutine
""",
        set(),
    ),
    (
        "append to an array of a derived type",
        """subroutine add(h, r)
type(holder_t), intent(inout) :: h
type(run_t), intent(in) :: r
h%runs = [h%runs, r]
endsubroutine
""",
        set(),
    ),
    (
        "append to a component of a derived type declared in the file",
        """module m
type :: holder_t
   type(run_t), allocatable :: runs(:)
endtype
contains
subroutine add(h, r)
type(holder_t), intent(inout) :: h
type(run_t), intent(in) :: r
h%runs = [h%runs, r]
endsubroutine
endmodule
""",
        {"append"},
    ),
    (
        "append to a character array (right)",
        """subroutine add(seen, title)
character(len=128), allocatable, intent(inout) :: seen(:)
character(len=*), intent(in) :: title
seen = [character(len=128) :: seen, title]
endsubroutine
""",
        set(),
    ),
    (
        "select case on a deferred-length result, typed constructor in the file",
        """module m
character(len=*), parameter :: NAMES(2) = [character(len=9) :: 'title', 'nx']
contains
function name_of() result(name)
character(len=:), allocatable :: name
name = 'Setup'
endfunction
subroutine s()
select case (name_of())
case ('Setup')
endselect
endsubroutine
endmodule
""",
        {"select"},
    ),
    (
        "select case on a deferred-length result, no typed constructor (right)",
        """module m
contains
function name_of() result(name)
character(len=:), allocatable :: name
name = 'Setup'
endfunction
subroutine s()
select case (name_of())
case ('Setup')
endselect
endsubroutine
endmodule
""",
        set(),
    ),
    (
        "len(s) result with a variable actual, typed constructor in the file",
        """module m
contains
pure function lower(s) result(l)
character(len=*), intent(in) :: s
character(len=len(s)) :: l
l = s
endfunction
subroutine s(name)
character(len=*), intent(in) :: name
character(len=:), allocatable :: n
character(len=9), allocatable :: k(:)
k = [character(len=9) :: 'a', 'b']
n = lower(name)
n = lower(trim(adjustl(name)))
endsubroutine
endmodule
""",
        {"select"},
    ),
    (
        "temporaries: an array expression, a conversion, an elemental function as actual arguments",
        """module m
contains
pure elemental function twice(a) result(b)
real, intent(in) :: a
real :: b
b = 2.0 * a
endfunction
subroutine s(v, w)
real, intent(in) :: v(:), w(2)
real :: p(2), q(2)
call take(p + q)
call take_d(real(v(1:2), kind(1.0d0)))
call take(abs(w))
call take(twice(p))
endsubroutine
endmodule
""",
        {"temp-actual"},
        True,
    ),
    (
        "temporaries: a constructor, a variable, a section, an element expression, a function result, a reduction (right)",
        """subroutine s(v, x, y)
real, intent(in) :: v(:), x, y
real :: p(2), q(2), t
call take([x, y])
call take([p(1) + q(1), p(2)])
call take(p)
call take(v(1:2))
call take(v(1::2))
call take((p))
call take(p(1) + 1.0)
call take(pair(x, y))
call take(real(x, kind(1.0d0)))
t = sum(p * q)
p = q * 2.0
call take(size(v) * 1.0)
endsubroutine
""",
        set(),
        True,
    ),
    (
        "temporaries: shifted sections of one array, and substrings of one variable",
        """subroutine add(c, nc, p, s, k)
integer, intent(inout) :: c(:), nc
integer, intent(in) :: p, k
character(len=*), intent(inout) :: s
real :: r(6)
c(p + 2:nc + 1) = c(p + 1:nc)
r(2:6) = r(1:5)
s(k:k + 20) = s(k + 5:k + 25)
endsubroutine
""",
        {"temp-overlap"},
        True,
    ),
    (
        "temporaries: the same section, other columns, constant disjoint ranges, one character (right)",
        """subroutine s(m, k)
real, intent(inout) :: m(:, :)
integer, intent(in) :: k
real :: r(4)
m(:, 2) = m(:, 2) * 2.0
m(:, k + 1) = m(:, k)
r(3:4) = r(1:2) + 1.0
r(1:2) = r(1:2) + 1.0
endsubroutine
subroutine t(u, k, z)
character(len=*), intent(inout) :: u
integer, intent(in) :: k, z
u(k + z:k + z) = u(k:k)
endsubroutine
""",
        set(),
        True,
    ),
    (
        "temporaries outside the library and the paths (right)",
        """subroutine s(p, q)
real, intent(in) :: p(2), q(2)
call take(p + q)
endsubroutine
""",
        set(),
    ),
    (
        "achar or char of a variable assigned to a deferred-length local or dummy, or concatenated",
        """subroutine s(i, d)
integer, intent(in) :: i
character(len=:), allocatable, intent(inout) :: d
character(len=:), allocatable :: t
t = achar(i)
t = t//char(i + 1)
if (i > 0) d = 'x'//(achar(i))
endsubroutine
""",
        {"char-length"},
    ),
    (
        "achar of a variable into a deferred-length module variable, component and function result",
        """module m
type :: holder_t
   character(len=:), allocatable :: text
endtype
character(len=:), allocatable :: log
contains
function glyph(c) result(g)
integer, intent(in) :: c
character(len=:), allocatable :: g
g = achar(c, kind=kind('a'))
endfunction
subroutine add(h, c)
type(holder_t), intent(inout) :: h
character(len=1), intent(in) :: c
h%text = h%text//achar(iachar(c) + 32)
log = log//achar(iachar(c))
endsubroutine
endmodule
""",
        {"char-length"},
    ),
    (
        "achar of a constant, fixed-length, substring and array targets, a function's actual, a shadowing local (right)",
        """module m
integer, parameter :: TAB = 9
character(len=:), allocatable :: s
contains
subroutine t(i, buf)
integer, intent(in) :: i
character(len=4), intent(inout) :: buf
character(len=:), allocatable :: u, a(:)
character(len=1) :: c
u = achar(65)//char(10_int32)//achar(TAB)//achar(iachar('a') - 32)//new_line('a')
s = 'achar(i)'//achar(TAB + 1)
buf = achar(i)//achar(i)
u(1:1) = achar(i)
c = achar(i)
u = u//c
u = trim(achar(i))//repeat(char(i), 2)
a = [achar(i), achar(i)]
a = achar(i)
print *, len(achar(i))
endsubroutine
subroutine w(i)
integer, intent(in) :: i
character(len=1) :: s
s = achar(i)
endsubroutine
endmodule
""",
        set(),
    ),
    (
        "move_alloc of deferred-length scalars: locals, a dummy, keywords, a host's, the module's, components",
        """module m
type :: entry_t
   character(len=:), allocatable :: name
endtype
character(:), allocatable :: pool
contains
subroutine grow(text, b, k)
character(len=:), allocatable, intent(inout) :: text
type(bag_t), intent(inout) :: b
integer, intent(in) :: k
character(len=:), allocatable :: more
type(entry_t), allocatable :: grown(:)
allocate(character(len=64) :: more)
call move_alloc(more, text)
call move_alloc(to=pool, from=more)
call move_alloc(b%all(k)%name, grown(k)%name)
call move_alloc(b%tb%names, text)
call move_alloc(b%tb%names, b%other%names)
call inner()
contains
subroutine inner()
character(len=:), allocatable :: t
call move_alloc(more, t)
endsubroutine
endsubroutine
endmodule
""",
        {"move-alloc-dl"},
        False,
        {"deferred_elsewhere": {"names"}},
    ),
    (
        "move_alloc of deferred-length arrays, fixed-length scalars, components of the file's types (right)",
        """module m
type :: entry_t
   character(len=:), allocatable :: names(:)
   character(len=8), allocatable :: tag
endtype
contains
subroutine grow(e, f)
type(entry_t), intent(inout) :: e, f
character(len=:), allocatable :: a(:), b(:)
character(len=16), allocatable :: s, t
call move_alloc(a, b)
call move_alloc(s, t)
call move_alloc(e%names, f%names)
call move_alloc(e%tag, f%tag)
call move_alloc(from=a, to=e%names)
call move_alloc(e%names, b)
call move_alloc(e%tb%items, f%tb%items)
endsubroutine
endmodule
""",
        set(),
        False,
        {"deferred_elsewhere": {"names", "tag"}},
    ),
    (
        "an array component with a scalar default (the dimension attribute too)",
        """module m
type :: box_t
   real :: clip_rect(4) = 0.0
   integer, dimension(3) :: a = -1, b(2) = 0
endtype
endmodule
""",
        {"ctor-reset"},
        True,
    ),
    (
        "array components with array defaults, scalar components, pointers, a named array constant (right)",
        """module m
real, parameter :: WHITE(4) = [1.0, 1.0, 1.0, 1.0]
type :: box_t
   real :: clip_rect(4) = [0.0, 0.0, 0.0, 0.0]
   integer :: a(3) = (/1, 2, 3/), m(2, 2) = reshape([1, 2, 3, 4], [2, 2])
   real :: color(4) = WHITE
   real :: width = 1.0
   real, pointer :: p(:) => null()
   integer :: n(2)
contains
   procedure, pass(self) :: area => box_area
endtype
endmodule
""",
        set(),
        True,
    ),
    (
        "an internal procedure reading its host's optional dummy",
        """subroutine draw(x, label)
real, intent(in) :: x
character(len=*), intent(in), optional :: label
call inner()
contains
subroutine inner()
if (present(label)) print *, label, x
endsubroutine
endsubroutine
""",
        {"host-optional"},
        True,
    ),
    (
        "an internal procedure reading its host's optional dummy, accepted at the host's first line (right)",
        """subroutine draw(x, label) ! nvf-ok: covered by a test
real, intent(in) :: x
character(len=*), intent(in), optional :: label
call inner()
contains
subroutine inner()
if (present(label)) print *, label, x
endsubroutine
endsubroutine
""",
        set(),
        True,
    ),
    (
        "an internal procedure: its own optional, a shadowing local, a host's non-optional, a keyword (right)",
        """subroutine draw(x, label, width)
real, intent(in) :: x
character(len=*), intent(in), optional :: label
real, intent(in), optional :: width
call inner(present(label))
contains
subroutine inner(has_label, width)
logical, intent(in) :: has_label
real, intent(in), optional :: width
real :: label
label = 1.0
if (has_label .and. present(width)) call plot(x, label=label, width=width)
endsubroutine
endsubroutine
""",
        set(),
        True,
    ),
    (
        "an optional dummy procedure, in one statement or two",
        """subroutine walk(visit, done)
procedure(visit_i), optional :: visit
procedure(done_i) :: done
optional :: done
endsubroutine
""",
        {"optional-procedure"},
        True,
    ),
    (
        "an optional dummy procedure in a separate module procedure's interface: unmarked, then marked (right)",
        """module m
interface
   module subroutine walk(visit)
   procedure(visit_i), optional :: visit
   endsubroutine walk
   module subroutine run(visit) ! nvf-ok: never forwarded absent
   procedure(visit_i), optional :: visit
   endsubroutine run
endinterface
endmodule m
""",
        {"optional-procedure"},
        True,
    ),
    (
        "a dummy procedure not optional, an optional dummy that is not a procedure (right)",
        """subroutine walk(visit, n)
procedure(visit_i) :: visit
integer, optional, intent(in) :: n
endsubroutine
""",
        set(),
        True,
    ),
    (
        "a stream unit written and closed with no flush",
        """subroutine save(path, bytes)
character(len=*), intent(in) :: path
character(len=1), intent(in) :: bytes(:)
integer :: u, ios
open(newunit=u, file=path, access='stream', form='unformatted', status="replace", iostat=ios)
write(u) bytes
close(u)
endsubroutine
""",
        {"stream-close"},
        True,
    ),
    (
        "a stream unit flushed before close, read, or closed elsewhere (right)",
        """subroutine save(path, bytes)
character(len=*), intent(in) :: path
character(len=1), intent(in) :: bytes(:)
integer :: u, v, ios
open(newunit=u, file=path, access='stream', action='write', iostat=ios)
write(u) bytes
flush(u, iostat=ios)
close(u)
open(newunit=v, file=path, access='stream', action='read', iostat=ios)
close(v)
open(newunit=u, file=path, access='stream', action='readwrite', iostat=ios)
call finish(u)
endsubroutine
subroutine finish(u)
integer, intent(in) :: u
close(u)
endsubroutine
""",
        set(),
        True,
    ),
    (
        "system_clock and cpu_time",
        """subroutine t()
integer(8) :: c, r
real :: s
call system_clock(c, r)
call cpu_time(s)
endsubroutine
""",
        {"wall-clock"},
        True,
    ),
    (
        "the latent hazards outside the library (right)",
        """subroutine t(f)
procedure(f_i), optional :: f
integer(8) :: c
call system_clock(c)
endsubroutine
""",
        set(),
    ),
    (
        "select case on trim/adjustl of a deferred-length variable, typed constructor in the file",
        """module m
character(len=*), parameter :: NAMES(2) = [character(len=9) :: 'title', 'nx']
contains
subroutine s(key)
character(len=:), allocatable, intent(in) :: key
character(:), allocatable :: word
select case (trim(adjustl(key)))
case ('nx')
endselect
select case (adjustr(word))
case ('nx')
endselect
endsubroutine
endmodule
""",
        {"select"},
    ),
    (
        "select case on a deferred-length result of a function of another file, typed constructor in the file",
        """module m
character(len=*), parameter :: NAMES(2) = [character(len=9) :: 'title', 'nx']
contains
subroutine s()
select case (kind_name(3))
case ('nx')
endselect
endsubroutine
endmodule
""",
        {"select"},
        False,
        {"results_elsewhere": {"kind_name"}},
    ),
    (
        "select case on trim of a fixed-length variable, on a local array named as another file's function (right)",
        """module m
character(len=*), parameter :: NAMES(2) = [character(len=9) :: 'title', 'nx']
contains
subroutine s(key)
character(len=*), intent(in) :: key
character(len=9) :: kind_name(3)
select case (trim(key))
case ('nx')
endselect
select case (kind_name(3))
case ('nx')
endselect
endsubroutine
endmodule
""",
        set(),
        False,
        {"results_elsewhere": {"kind_name"}},
    ),
    (
        "an insertion, a vector subscript and a pack of an array of a derived type",
        """subroutine edit(runs, r, k)
type(run_t), allocatable, intent(inout) :: runs(:)
type(run_t), intent(in) :: r
integer, intent(in) :: k
runs = [runs(:k), r, runs(k + 1:)]
runs = runs([2, 1])
runs = pack(runs, runs%alive)
endsubroutine
""",
        {"append"},
    ),
    (
        "a structure constructor of a type with an allocatable component, assigned",
        """module m
type :: entry_t
   character(len=:), allocatable :: name
end type
contains
subroutine reset(e)
type(entry_t), intent(inout) :: e
e = entry_t()
endsubroutine
endmodule
""",
        {"ctor-assign"},
        True,
    ),
    (
        "a structure constructor of a type without allocatable components, assigned (right)",
        """module m
type :: point_t
   real :: x = 0.0
end type
contains
subroutine reset(p)
type(point_t), intent(inout) :: p
p = point_t()
endsubroutine
endmodule
""",
        set(),
        True,
    ),
    (
        "a removal from an array of a derived type, only sections of it (right: figure_test_canaries' append case)",
        """subroutine drop(runs, k)
type(run_t), allocatable, intent(inout) :: runs(:)
integer, intent(in) :: k
runs = [runs(:k - 1), runs(k + 1:)]
endsubroutine
""",
        set(),
    ),
    (
        "an insertion, a vector subscript and a pack of an intrinsic-type array (right)",
        """subroutine edit(v, x, k)
real, allocatable, intent(inout) :: v(:)
real, intent(in) :: x
integer, intent(in) :: k
v = [v(:k), x, v(k + 1:)]
v = v([2, 1])
v = pack(v, v > 0.0)
endsubroutine
""",
        set(),
    ),
    (
        "an accepted line",
        """subroutine outer()
real, allocatable :: a(:), b(:)
call move_alloc(b, a) ! nvf-ok: probed
contains
subroutine inner()
endsubroutine
endsubroutine
""",
        set(),
    ),
]


def self_test() -> int:
    """Run the built-in cases; return the number that fail."""
    failed = 0
    for title, source, expected, *extra in SELF_TESTS:
        hot = bool(extra and extra[0])
        elsewhere = {k: frozenset(v) for k, v in (extra[1] if len(extra) > 1 else {}).items()}
        found = {pattern for _, pattern, _ in check_source(title, source, hot=hot, **elsewhere)}
        status = "ok" if found == expected else "FAIL"
        failed += status == "FAIL"
        print(f"{status}: {title}: expected {sorted(expected)}, found {sorted(found)}")
    return failed


def owning_types_of(all_lines) -> set[str]:
    """The derived types with an allocatable component, directly or in a component of a derived type (ctor-assign)."""
    bodies: dict[str, list[str]] = {}
    for lines in all_lines:
        name = ""
        for _, statement, _ in lines:
            if TYPE_DEF.match(statement):
                named = re.match(r"^\s*type\s*(?:,[^:]*)?(?:::)?\s*([A-Za-z_]\w*)", statement, re.I)
                name = named.group(1).lower() if named else ""
                bodies[name] = []
            elif END_TYPE.match(statement):
                name = ""
            elif name:
                bodies[name].append(statement)
    owning: set[str] = set()
    changed = True
    while changed:
        changed = False
        for name, body in bodies.items():
            if name in owning:
                continue
            for statement in body:
                head = statement.split("::", 1)[0]
                inner = re.match(r"^\s*(?:type|class)\s*\(\s*(\w+)\s*\)", head, re.I)
                if re.search(r"\ballocatable\b", head, re.I) or (inner and inner.group(1).lower() in owning):
                    owning.add(name)
                    changed = True
                    break
    return owning


def constructed_types(all_lines, type_names: set[str]) -> set[str]:
    """The derived types a structure constructor names somewhere (``T(...)`` outside a ``type(T)``/``class(T)``
    declaration and outside type definitions): ctor-reset matters only for those."""
    found: set[str] = set()
    names = {n.lower() for n in type_names}
    for lines in all_lines:
        in_type = False
        for _, statement, _ in lines:
            if TYPE_DEF.match(statement):
                in_type = True
                continue
            if END_TYPE.match(statement):
                in_type = False
                continue
            if in_type:
                continue
            code = re.sub(r"\b(type|class)\s*\(\s*\w+\s*\)", " ", statement, flags=re.I)
            for m in re.finditer(r"(?<![%\w])([A-Za-z_]\w*)\s*\(", code):
                if m.group(1).lower() in names:
                    found.add(m.group(1).lower())
    return found


def main() -> int:
    """Check the given directories or files (default: the library and the two paths)."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "paths",
        nargs="*",
        default=list(DEFAULT_DIRS),
        help="directories or files to check",
    )
    parser.add_argument(
        "--self-test", action="store_true", help="run the built-in cases"
    )
    args = parser.parse_args()
    if args.self_test:
        return 1 if self_test() else 0
    files: list[Path] = []
    for name in args.paths:
        path = Path(name)
        files += sorted([*path.rglob("*.[Ff]90"), *path.rglob("*.inc")]) if path.is_dir() else [path]
    texts = {file: file.read_text(errors="replace") for file in files}
    lines_of = {file: logical_lines(text) for file, text in texts.items()}
    types: TypeTable = {}
    for lines in lines_of.values():
        types.update(type_definitions(lines))
    derived: set[str] = set()
    deferred: set[str] = set()
    constants: set[str] = set()
    array_constant_names: set[str] = set()
    results: set[str] = set()
    for lines in lines_of.values():
        results |= deferred_result_functions(lines)
        in_type, depth = False, 0
        for _, statement, _ in lines:
            if TYPE_DEF.match(statement):
                in_type = True
            elif END_TYPE.match(statement):
                in_type = False
            elif in_type:
                if re.match(r"^\s*(type|class)\s*\(", statement, re.I):
                    derived |= declared_names(statement)
                deferred |= deferred_scalars(statement)
            elif END_PROC.match(statement):
                depth -= 1
            elif PROGRAM.match(statement) or (
                PROC.match(statement) and not re.match(r"^\s*end\b", statement, re.I)
            ):
                depth += 1
            elif depth == 0 and re.search(
                r"\bparameter\b", statement.split("::", 1)[0], re.I
            ):  # a module's named constant
                constants |= declared_names(statement)
                array_constant_names |= array_constants(statement)
    owning = owning_types_of(lines_of.values())
    constructed = constructed_types(
        [lines for file, lines in lines_of.items() if any(str(file).startswith(d) for d in HOT_DIRS)], set(types)
    )  # constructors in the library: a test's function named like a type is not one
    count = 0
    for file, text in texts.items():
        for number, pattern, statement in check_source(
            str(file),
            text,
            frozenset(derived),
            deferred_elsewhere=frozenset(deferred),
            constants_elsewhere=frozenset(constants),
            results_elsewhere=frozenset(results),
            array_constants_elsewhere=frozenset(array_constant_names),
            lines=lines_of[file],
            types_elsewhere=types,
            constructed=frozenset(constructed),
            owning_types=frozenset(owning),
        ):
            print(f"{file}:{number}: {pattern}: {statement.strip()[:120]}")
            count += 1
    print(f"check_nvf_patterns: {len(files)} files, {count} finding(s)")
    return 1 if count else 0


if __name__ == "__main__":
    sys.exit(main())
