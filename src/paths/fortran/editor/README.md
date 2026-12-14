# The Fortran path's code editor and diff (szaghi/figure#15 P16)

The seam is `figure_editor` as a whole: `code_editor_object`, `language_object`, `code_language`, `code_diff`,
`code_diff_lines`. Its current implementation, `src/paths/imgui/editor/figure_editor.F90`, is a thin layer over the
native glue's entry points (`fig_editor_*`, `fig_code_diff*`: `native/figure_editor.cpp`, over ImGuiColorTextEdit, the
goossens fork with FIGURE's two patches, and dtl). The Fortran editor gives the same entry points, with the glue's names,
arguments, statuses and messages, as Fortran module procedures (`figure_code_editor`, `figure_code_view`,
`figure_code_diff`). Since the seam's switch the Fortran path's `figure_editor` is here (`figure_editor.F90`): the
current path's module with its interface block replaced by `use` statements of those modules (written by a generator
up to P27, FIGURE's own source since), so the two did not differ in an argument check, a status, a message or a doc
comment; `$PATH_FORTRAN` takes it in place of src/paths/imgui/editor/. Its tests
(`src/tests/recorded/figure_test_code_editor_*.F90`) check the Fortran one against values recorded from it where it
equalled the current path's (szaghi/figure#15 P27, K12).

The editor is the fork's `TextEditor` as FIGURE's glue configures it: no blanks shown, no pairs completed, no
mini-map, no pan indicator, a decoration column of two glyphs (the marks' icons), completion by the program's words.
The fork's features the glue never turns on (line folding, word wrap and its Unicode line breaking, squiggles, user
data, the change callbacks, custom carets and line numbers) are left out.

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (P16), not here.

## Modules

- `figure_code_unicode_tables` (written from `TextEditor.cpp`, frozen since P27): the fork's 16-bit
  code-point tables (FIGURE builds Dear ImGui with 16-bit `ImWchar`).
- `figure_code_unicode`: `TextEditor::CodePoint`: UTF-8 read and written as the fork does (U+FFFD for a sequence cut
  short or of four bytes), letters, numbers, white space, words, case, glyph widths. StringiFor's Unicode 17.0 tables
  are not used here: they classify some code points otherwise than the fork's, and the editor's words, columns and case
  changes must be the fork's.
- `figure_code_document`: `Document`, `Cursor`, `Cursors`, `Transactions`: lines of glyphs (code point, colour,
  columns) with room to grow, positions as the fork's `DocPos` (from 0), the cursors sorted and merged as the fork's,
  the undo list flat (every transaction's actions, texts and saved cursors in pools cut at the undo index).
- `figure_code_language`: `Language` and `Colorizer`: a registry of languages (one per packed definition, one per fork
  language), keyword sets searched by bisection, an identifier spelt into a fixed buffer (no allocation), FIGURE's own
  tokenizers (identifiers, numbers with Fortran's kinds and exponents, ASCII punctuation, key = value lines), the
  fork's languages' (C's identifiers and punctuation, Julia's tokenizers by hand; the rest generated), the comment
  and string levels (Lua's long brackets).
- `figure_code_languages_fork` (written from the fork's language files, frozen since P27): the
  re2c state machines translated state for state, each language's definition and keyword sets.
- `figure_editor` (written from the current path's module, frozen since P27): the public API over the Fortran editor.
- `figure_code_editor`: the editor (the fork's operations: insert and delete through transactions, find, replace,
  markers) and the glue's entry points (`fig_editor_*`): marks with severities from their colour, completion words, the
  word at the cursor.
- `figure_code_view`: the editor drawn: the glue's `fig_editor_draw` (the style's palette, IBM Plex Mono, a bordered
  child window) and `fig_editor_line_rect`; the fork's `render` in its order, `updateState`, the type setter (a row a
  line), the bracketeer, the scroll requests; the keys and the mouse (`handleKeyboardInputs`,
  `handleMouseInteractions`) with the edits and moves they make; the completion popup (the glue's suggestions) and
  the find and replace window. It draws through `figure_core_text` (`src/paths/imgui/core/`, the inner
  seam's calls for the editor, `ct_*`).
- `figure_code_diff`: dtl's `Diff::compose` (the O(NP) shortest edit script of two texts' lines) and the glue's
  `fig_code_diff_lines`; the fork's `TextDiff` (one column and side by side, their scroll bars and the changes on the
  vertical one) and the glue's `fig_code_diff` (a diff kept per id, forgotten after 600 frames not drawn).

## Tests

`src/tests/recorded/figure_test_code_editor_*.F90` (szaghi/figure#15 P27, K12), built by the default modes: once
side-by-side tests (the same calls of FIGURE's public API on the C++ editor and on `figure_editor`'s, compared after
each call), now the Fortran editor's values checked against those recorded from it where it equalled the C++ one
(figure_test_expect, `src/tests/data/sbs/`). `_text`: the text, cursors, selections, marks, find, replace, undo and
redo, statuses and messages, scripted and over 1500 random calls (texts with tabs, CR LF, two- and three-byte UTF-8, a
wide glyph, sequences cut short; the texts as checksums); the lines `code_diff_lines` reports for 400 random pairs of
texts. `_draw`: the editor drawn by given calls in a window, each frame's draw result, cursor, selection and lines'
rectangles to the bit, the last pictures at threshold 2 with no pixel failing (marks and their tooltips, focus and the
caret, brackets, selections, white space, tabs, wide glyphs, scrolling, the light palette, options). `_input`: scripted
keys, characters, clicks, drags, middle button and wheel, each frame's text, cursor, selection and rectangles to the
bit, the last pictures. `_popups`: the same for the completion popup (its words every frame) and the find and replace
window, two pictures per case. `_diff`: `code_diff`, pictures, scrolled by the keys and the wheel. `_languages`: the 13
fork languages and FIGURE's coloured, pictures.

## The native calls the seam replaces

`fig_editor_create`, `fig_editor_destroy`, `fig_editor_language`, `fig_editor_set_text`, `fig_editor_string`,
`fig_editor_draw`, `fig_editor_mark`, `fig_editor_clear_marks`, `fig_editor_mark_of`, `fig_editor_goto`,
`fig_editor_find`, `fig_editor_replace`, `fig_editor_cursor`, `fig_editor_selection`, `fig_editor_select`,
`fig_editor_insert`, `fig_editor_completions`, `fig_editor_completing`, `fig_editor_option`, `fig_editor_undo`,
`fig_editor_info`, `fig_editor_focus`, `fig_editor_line_rect`, `fig_code_diff`, `fig_code_diff_lines`
(`native/figure_editor.cpp`), and through them the fork's `TextEditor`, `TextDiff` and dtl.
