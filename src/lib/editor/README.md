# The Fortran path's code editor and diff (szaghi/figure#15 P16)

The seam is `figure_editor` as a whole: `code_editor_object`, `language_object`, `code_language`, `code_diff`,
`code_diff_lines`. Up to v0.9 the Dear ImGui build's `figure_editor` was a thin layer over the native glue's entry
points (`fig_editor_*`, `fig_code_diff*`: `native/figure_editor.cpp`, over ImGuiColorTextEdit, the goossens fork with
FIGURE's two patches, and dtl). The Fortran editor gives the same entry points, with the glue's names, arguments,
statuses and messages, as Fortran module procedures (`figure_code_editor`, `figure_code_view`, `figure_code_diff`).
`figure_editor.F90` here is that module with its interface block replaced by `use` statements of those modules (written
by a generator up to P27, FIGURE's own source since), so the two did not differ in an argument check, a status, a
message or a doc comment.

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
- `figure_editor` (written from the Dear ImGui build's module up to P27, frozen since): the public API over the Fortran
  editor.
- `figure_code_editor`: the editor (the fork's operations: insert and delete through transactions, find, replace,
  markers) and the glue's entry points (`fig_editor_*`): marks with severities from their colour, completion words, the
  word at the cursor.
- `figure_code_view`: the editor drawn: the glue's `fig_editor_draw` (the style's palette, IBM Plex Mono, a bordered
  child window) and `fig_editor_line_rect`; the fork's `render` in its order, `updateState`, the type setter (a row a
  line), the bracketeer, the scroll requests; the keys and the mouse (`handleKeyboardInputs`, `handleMouseInteractions`)
  with the edits and moves they make; the completion popup (the glue's suggestions) and the find and replace window. It
  draws through `figure_core_text` (`../core/seam/`, the inner seam's calls for the editor, `ct_*`).
- `figure_code_diff`: dtl's `Diff::compose` (the O(NP) shortest edit script of two texts' lines) and the glue's
  `fig_code_diff_lines`; the fork's `TextDiff` (one column and side by side, their scroll bars and the changes on the
  vertical one) and the glue's `fig_code_diff` (a diff kept per id, forgotten after 600 frames not drawn).

## Tests

Up to v0.9 a side-by-side test compared this seam with the C++ editor (the same calls of the public API after each call:
the text, cursors, selections, marks, find, replace, undo and redo, scripted and over random calls; the lines
`code_diff_lines` reports; each frame's draw result, rectangles and pictures, with scripted keys, clicks, drags and the
wheel; the completion popup and the find and replace window; `code_diff`; the 13 fork languages and FIGURE's coloured)
in one program, to the bit. Since szaghi/figure#15 P27 its checks are recorded expectations (src/tests/recorded/,
through the shared module figure_test_expect): this implementation's outputs, recorded on the last commit where the
side-by-side suite was green on gnu, nvf and ifx, then replayed and compared to the bit.

## The native calls the seam replaced

`fig_editor_create`, `fig_editor_destroy`, `fig_editor_language`, `fig_editor_set_text`, `fig_editor_string`,
`fig_editor_draw`, `fig_editor_mark`, `fig_editor_clear_marks`, `fig_editor_mark_of`, `fig_editor_goto`,
`fig_editor_find`, `fig_editor_replace`, `fig_editor_cursor`, `fig_editor_selection`, `fig_editor_select`,
`fig_editor_insert`, `fig_editor_completions`, `fig_editor_completing`, `fig_editor_option`, `fig_editor_undo`,
`fig_editor_info`, `fig_editor_focus`, `fig_editor_line_rect`, `fig_code_diff`, `fig_code_diff_lines`
(`native/figure_editor.cpp`), and through them the fork's `TextEditor`, `TextDiff` and dtl.

`figure_editor`'s, `figure_code_view`'s and `figure_code_diff`'s procedures are in submodules (`<module>_impl.F90`), so
that a use of the module reads its interfaces only (szaghi/figure#18; docs/guide/architecture.md).
