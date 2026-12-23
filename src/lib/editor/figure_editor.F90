!< figure_editor, a code editor (code_editor_object) with highlighting, marks, completion and find, and a text diff.
module figure_editor
!< figure_editor, a code editor (code_editor_object) with highlighting, marks, completion and find, and a text diff.
!<
!< On the Fortran path (szaghi/figure#15 P16) the editor and the diff are Fortran, the fork's TextEditor and dtl and
!< FIGURE's glue ported (src/lib/editor/): window, headless and remote modes show the same pixels.
!< Text is UTF-8; lines and columns are numbered from 1, columns in characters. Everything is polled:
!< `ed%draw` returns true on the frame the user changed the text, `ed%completing` while the completion popup is open.
!<
!<```fortran
!< type(code_editor_object) :: ed
!< call ed%init(code_language('input'))          ! key = value files; code_language('fortran') for Fortran
!< call ed%set_text(text)
!< call ed%set_completions(['reynolds number', 'save frequency '])
!< ... every frame, inside a window:
!< if (ed%draw('editor')) call validate(ed%text())   ! the user changed it: check it again
!< call ed%clear_marks()
!< call ed%mark(3, 'error', 'reynolds number must be positive')
!<```
!<
!< A language (`language_object`) is data: keywords, types, comments, strings, numbers, case, and a key = value mode;
!< `code_language` gives the shipped ones (Fortran, input files, plain text) and the fork's own (C, C++, Python, JSON,
!< Markdown, ...). `code_diff` draws the difference of two texts, `code_diff_lines` reports the lines that differ.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_long_long
use, intrinsic :: iso_fortran_env, only : int32, real64

implicit none
private
public :: code_editor_object, language_object, code_language, code_diff, code_diff_lines

!< The fork's own languages, by the names `code_language` takes.

type :: language_object
   !< A language the editor highlights: `lang%init(name, ...)`, or one of `code_language`'s. Default: plain text.
   character(len=:), allocatable, private :: name_            !< Its name ('': plain text).
   logical,                       private :: fork = .false.   !< One of the fork's own languages.
   character(len=:), allocatable, private :: keywords         !< Keywords, LF-separated.
   character(len=:), allocatable, private :: types            !< Types and attributes, LF-separated.
   character(len=:), allocatable, private :: comment          !< Start of a line comment.
   character(len=:), allocatable, private :: comment_alt      !< Another start of a line comment.
   character(len=:), allocatable, private :: block_start      !< Start of a block comment.
   character(len=:), allocatable, private :: block_end        !< End of a block comment.
   character(len=:), allocatable, private :: preprocessor     !< The character starting a preprocessor line.
   logical,                       private :: single_quotes = .true.  !< '...' strings.
   logical,                       private :: double_quotes = .true.  !< "..." strings.
   logical,                       private :: numbers = .true.        !< Numbers coloured.
   logical,                       private :: case_sensitive = .true. !< Keywords and types by case.
   logical,                       private :: key_value = .false.     !< key = value lines.
   contains
      procedure, pass(self) :: init => language_init !< Define the language.
      procedure, pass(self) :: name => language_name !< Its name.
endtype language_object

type :: code_editor_object
   !< A code editor: `ed%init([language])`, `ed%set_text`, then `ed%draw` every frame. Not to be copied (the copy would
   !< share the editor). No finaliser, as `texture_object`: an assignment or a function result would finalise a copy
   !< and destroy the editor the original still uses; `destroy` releases it (at the program's end the system does).
   integer(c_int), private :: handle = 0_c_int !< Native handle (0: none).
   contains
      procedure, pass(self) :: init => editor_init !< Create the editor.
      procedure, pass(self) :: destroy => editor_destroy !< Release it.
      procedure, pass(self) :: is_initialized => editor_is_initialized !< Whether it exists.
      procedure, pass(self) :: set_language => editor_set_language !< Highlight another language.
      procedure, pass(self) :: set_text => editor_set_text !< Replace the text.
      procedure, pass(self) :: text => editor_text !< The text.
      procedure, pass(self) :: line_count => editor_line_count !< The number of lines.
      procedure, pass(self) :: draw => editor_draw !< Draw the editor as a widget.
      procedure, pass(self) :: mark => editor_mark !< Mark a line with a message.
      procedure, pass(self) :: clear_marks => editor_clear_marks !< Remove every mark.
      procedure, pass(self) :: mark_of => editor_mark_of !< The mark on a line.
      procedure, pass(self) :: goto => editor_goto !< Move the cursor to a line.
      procedure, pass(self) :: focus => editor_focus !< Give the editor the keyboard.
      procedure, pass(self) :: find => editor_find !< Select the next occurrence of a text.
      procedure, pass(self) :: replace => editor_replace !< Replace every occurrence of a text.
      procedure, pass(self) :: cursor => editor_cursor !< The cursor's line and column.
      procedure, pass(self) :: selection => editor_selection !< The selection.
      procedure, pass(self) :: select => editor_select !< Select a range.
      procedure, pass(self) :: insert => editor_insert !< Insert a text at the cursor.
      procedure, pass(self) :: word_at_cursor => editor_word_at_cursor !< The word at the cursor.
      procedure, pass(self) :: set_completions => editor_set_completions !< The words completion offers.
      procedure, pass(self) :: completing => editor_completing !< The completion popup is open.
      procedure, pass(self) :: read_only => editor_read_only !< Make it read-only, or editable.
      procedure, pass(self) :: is_read_only => editor_is_read_only !< Whether it is read-only.
      procedure, pass(self) :: set_options => editor_set_options !< Line numbers, tab size, whitespace, the current line.
      procedure, pass(self) :: undo => editor_undo !< Undo the last change.
      procedure, pass(self) :: redo => editor_redo !< Redo the last undone change.
      procedure, pass(self) :: line_rect => editor_line_rect !< A line's rectangle on the screen.
endtype code_editor_object

interface
   module recursive subroutine language_init(self, name, keywords, types, comment, comment_alt, block_comment, preprocessor, &
                                      single_quotes, double_quotes, numbers, case_sensitive, key_value, stat)
   !< Define a language: `name` (shown nowhere, it tells languages apart), the words it colours, its comments and
   !< strings. Keywords and types are each trimmed of trailing blanks; matched whole, by case only if `case_sensitive`.
   !< With `key_value`, a line `[section]` takes the types' colour and the words before a line's `=` the keywords'.
   !< Status: `FIG_ERR_ARGUMENT` for an empty name, a keyword or type with a blank or a separator inside, a preprocessor
   !< of more than one character. Any thread (it is data).
   class(language_object), intent(inout)         :: self             !< Language.
   character(len=*),       intent(in)            :: name             !< Its name.
   character(len=*),       intent(in),  optional :: keywords(:)      !< Keywords (the keywords' colour).
   character(len=*),       intent(in),  optional :: types(:)         !< Types, attributes (the types' colour).
   character(len=*),       intent(in),  optional :: comment          !< Start of a line comment (default none).
   character(len=*),       intent(in),  optional :: comment_alt      !< Another start of a line comment.
   character(len=*),       intent(in),  optional :: block_comment(2) !< Start and end of a block comment.
   character(len=*),       intent(in),  optional :: preprocessor     !< The character of a preprocessor line (`'#'`).
   logical,                intent(in),  optional :: single_quotes    !< '...' strings (default true).
   logical,                intent(in),  optional :: double_quotes    !< "..." strings (default true).
   logical,                intent(in),  optional :: numbers          !< Numbers coloured (default true).
   logical,                intent(in),  optional :: case_sensitive   !< By case (default true).
   logical,                intent(in),  optional :: key_value        !< key = value lines (default false).
   integer(int32),         intent(out), optional :: stat             !< Status.
   endsubroutine language_init

   module pure function language_name(self) result(name)
   !< The language's name (`''` for plain text).
   class(language_object), intent(in) :: self !< Language.
   character(len=:), allocatable      :: name !< Its name.
   endfunction language_name

   module recursive function code_language(name, stat) result(lang)
   !< A shipped language by name, in any case: `'fortran'` (free form, any case, `!` comments, both quotes, kinds and
   !< exponents in numbers, `#` preprocessor lines), `'input'` (key = value files: `[section]` lines, keys, `!` and `#`
   !< comments, the words `true`, `false`, `yes`, `no`, `on`, `off`), `'text'` or `''` (plain), and the fork's own:
   !< `'angelscript'`, `'c'`, `'c++'`, `'c#'`, `'glsl'`, `'hlsl'`, `'json'`, `'julia'`, `'lua'`, `'markdown'`,
   !< `'python'`, `'sql'`, `'wgsl'`. Status: `FIG_ERR_ARGUMENT` for another name (plain text returned). Any thread.
   character(len=*), intent(in)            :: name !< Language name.
   integer(int32),   intent(out), optional :: stat !< Status.
   type(language_object)                   :: lang !< The language.
   endfunction code_language

   module recursive subroutine editor_init(self, language, stat)
   !< Create the editor (an existing one is destroyed first), empty, highlighting `language` (default: plain text). It
   !< shows line numbers, highlights the current line, matches brackets, and has the fork's find and replace window
   !< (ctrl+f; cmd+f on macOS), undo and redo (ctrl+z, ctrl+y), cut, copy and paste with the clipboard. After
   !< `app%init*`. Statuses: `FIG_ERR_STATE` from a task. The same in every mode.
   class(code_editor_object), intent(inout)         :: self     !< Editor.
   type(language_object),     intent(in),  optional :: language !< Language (default: plain text).
   integer(int32),            intent(out), optional :: stat     !< Status.
   endsubroutine editor_init

   module recursive subroutine editor_destroy(self)
   !< Release the editor (safe in any state).
   class(code_editor_object), intent(inout) :: self !< Editor.
   endsubroutine editor_destroy

   module pure function editor_is_initialized(self) result(yes)
   !< Whether the editor exists.
   class(code_editor_object), intent(in) :: self !< Editor.
   logical                               :: yes  !< Initialized.
   endfunction editor_is_initialized

   module recursive subroutine editor_set_language(self, language, stat)
   !< Highlight `language` from now on (the text, its marks and its undo history kept). Statuses: `FIG_ERR_STATE`
   !< before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self     !< Editor.
   type(language_object),     intent(in)            :: language !< Language.
   integer(int32),            intent(out), optional :: stat     !< Status.
   endsubroutine editor_set_language

   module recursive subroutine editor_set_text(self, text, stat)
   !< Replace the text with `text` (UTF-8, lines ended by LF or CR LF): the marks and the undo history go, the cursor
   !< goes to the start. Statuses: `FIG_ERR_STATE` before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self !< Editor.
   character(len=*),          intent(in)            :: text !< Text.
   integer(int32),            intent(out), optional :: stat !< Status.
   endsubroutine editor_set_text

   module recursive function editor_text(self) result(t)
   !< The text, its lines joined by LF (no LF after the last). `''` before `init` and from a task.
   class(code_editor_object), intent(in) :: self !< Editor.
   character(len=:), allocatable         :: t    !< Text.
   endfunction editor_text

   module recursive function editor_line_count(self) result(n)
   !< The number of lines (1 for an empty text; 0 before `init` and from a task).
   class(code_editor_object), intent(in) :: self !< Editor.
   integer(int32)                        :: n    !< Lines.
   endfunction editor_line_count

   module recursive function editor_draw(self, id, width, height, stat) result(changed)
   !< Draw the editor as a widget at the cursor, inside a window, `width` x `height` pixels (0: the available region;
   !< negative: up to that distance from its edge), in IBM Plex Mono at the current font size with the fallback font's
   !< symbols (they keep their own width: they may overlap the next character), and the style's colours. True on the
   !< frame the user changed the text (typing, a paste, undo, a completion: not `set_text`, `insert` or `replace`).
   !< The mouse and the keyboard as in a code editor (a click places the cursor, a drag selects, ctrl+click adds a
   !< cursor); the wheel scrolls. Statuses: `FIG_ERR_ARGUMENT` for an empty id; `FIG_ERR_STATE` before `init`, with no
   !< frame open, from a task. The same in every mode.
   class(code_editor_object), intent(inout)         :: self    !< Editor.
   character(len=*),          intent(in)            :: id      !< Widget id (unique in the window).
   real(real64),              intent(in),  optional :: width   !< Width [pixels] (default 0: the available width).
   real(real64),              intent(in),  optional :: height  !< Height [pixels] (default 0: the available height).
   integer(int32),            intent(out), optional :: stat    !< Status.
   logical                                          :: changed !< The user changed the text this frame.
   endfunction editor_draw

   module recursive subroutine editor_mark(self, line, severity, message, stat)
   !< Mark `line` with a message: `severity` `'error'`, `'warning'` or `'info'` tints the line and its number
   !< (vermilion, orange, blue) and puts its icon (a crossed circle, a triangle, an "i") beside the number; the
   !< message, after its severity's word, is the line's tooltip. A second mark on a line joins the messages and keeps
   !< the gravest severity. A mark moves with its line as lines are inserted or deleted above it, and goes with it.
   !< Statuses: `FIG_ERR_ARGUMENT` for another severity or a line outside [1, line_count()]; `FIG_ERR_STATE` before
   !< `init` and from a task.
   class(code_editor_object), intent(inout)         :: self     !< Editor.
   integer(int32),            intent(in)            :: line     !< Line, from 1.
   character(len=*),          intent(in)            :: severity !< `'error'`, `'warning'` or `'info'`.
   character(len=*),          intent(in)            :: message  !< Message (UTF-8).
   integer(int32),            intent(out), optional :: stat     !< Status.
   endsubroutine editor_mark

   module recursive subroutine editor_clear_marks(self, stat)
   !< Remove every mark. Statuses: `FIG_ERR_STATE` before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self !< Editor.
   integer(int32),            intent(out), optional :: stat !< Status.
   endsubroutine editor_clear_marks

   module recursive function editor_mark_of(self, line, message) result(severity)
   !< The severity of the mark on `line` (`'error'`, `'warning'`, `'info'`; `''` for none, a line out of range, before
   !< `init` and from a task), and its message as its tooltip shows it (each message after its severity's word, LF
   !< between two).
   class(code_editor_object),     intent(in)            :: self     !< Editor.
   integer(int32),                intent(in)            :: line     !< Line, from 1.
   character(len=:), allocatable, intent(out), optional :: message  !< Its message.
   character(len=:), allocatable                        :: severity !< Its severity.
   endfunction editor_mark_of

   module recursive subroutine editor_goto(self, line, column, focus, stat)
   !< Move the cursor to `line` (and `column`, default 1), clamped to the text, and scroll it into view at the next
   !< draw; with `focus`, give the editor the keyboard too. Statuses: `FIG_ERR_ARGUMENT` for a line or column below 1;
   !< `FIG_ERR_STATE` before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self   !< Editor.
   integer(int32),            intent(in)            :: line   !< Line, from 1.
   integer(int32),            intent(in),  optional :: column !< Column, from 1 [characters].
   logical,                   intent(in),  optional :: focus  !< Give it the keyboard (default false).
   integer(int32),            intent(out), optional :: stat   !< Status.
   endsubroutine editor_goto

   module recursive subroutine editor_focus(self, stat)
   !< Give the editor the keyboard at the next draw (as a click in it does). Statuses: `FIG_ERR_STATE` before `init`
   !< and from a task.
   class(code_editor_object), intent(inout)         :: self !< Editor.
   integer(int32),            intent(out), optional :: stat !< Status.
   endsubroutine editor_focus

   module recursive function editor_find(self, text, case_sensitive, whole_word, stat) result(found)
   !< Select the next occurrence of `text` after the cursor, from the start again past the end, and scroll it into view
   !< at the next draw. True when found (the selection is then `text`). Statuses: `FIG_ERR_ARGUMENT` for an empty
   !< text; `FIG_ERR_STATE` before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self           !< Editor.
   character(len=*),          intent(in)            :: text           !< Text to find.
   logical,                   intent(in),  optional :: case_sensitive !< By case (default true).
   logical,                   intent(in),  optional :: whole_word     !< Whole words only (default false).
   integer(int32),            intent(out), optional :: stat           !< Status.
   logical                                          :: found          !< Found.
   endfunction editor_find

   module recursive function editor_replace(self, text, by, case_sensitive, whole_word, stat) result(count)
   !< Replace every occurrence of `text` by `by`, as one change (one undo), and return how many were replaced. Statuses:
   !< `FIG_ERR_ARGUMENT` for an empty text; `FIG_ERR_STATE` for a read-only editor, before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self           !< Editor.
   character(len=*),          intent(in)            :: text           !< Text to replace.
   character(len=*),          intent(in)            :: by             !< Its replacement.
   logical,                   intent(in),  optional :: case_sensitive !< By case (default true).
   logical,                   intent(in),  optional :: whole_word     !< Whole words only (default false).
   integer(int32),            intent(out), optional :: stat           !< Status.
   integer(int32)                                   :: count          !< Occurrences replaced.
   endfunction editor_replace

   module recursive subroutine editor_cursor(self, line, column)
   !< The cursor's line and column, from 1 (column in characters); 1, 1 before `init` and from a task.
   class(code_editor_object), intent(in)  :: self   !< Editor.
   integer(int32),            intent(out) :: line   !< Line.
   integer(int32),            intent(out) :: column !< Column [characters].
   endsubroutine editor_cursor

   module recursive function editor_selection(self, first_line, first_column, last_line, last_column, text) result(has)
   !< The selection: true when some text is selected, from (`first_line`, `first_column`) to just before
   !< (`last_line`, `last_column`), from 1, columns in characters, and its `text`; false otherwise (the four positions
   !< are then the cursor's). False before `init` and from a task.
   class(code_editor_object),     intent(in)            :: self         !< Editor.
   integer(int32),                intent(out)           :: first_line   !< First line.
   integer(int32),                intent(out)           :: first_column !< First column [characters].
   integer(int32),                intent(out)           :: last_line    !< Last line.
   integer(int32),                intent(out)           :: last_column  !< Column after the last [characters].
   character(len=:), allocatable, intent(out), optional :: text         !< The selected text.
   logical                                              :: has          !< Some text is selected.
   endfunction editor_selection

   module recursive subroutine editor_select(self, first_line, first_column, last_line, last_column, stat)
   !< Select from (`first_line`, `first_column`) to just before (`last_line`, `last_column`) (from 1, clamped to the
   !< text). Statuses: `FIG_ERR_ARGUMENT` for a position below 1; `FIG_ERR_STATE` before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self         !< Editor.
   integer(int32),            intent(in)            :: first_line   !< First line.
   integer(int32),            intent(in)            :: first_column !< First column [characters].
   integer(int32),            intent(in)            :: last_line    !< Last line.
   integer(int32),            intent(in)            :: last_column  !< Column after the last [characters].
   integer(int32),            intent(out), optional :: stat         !< Status.
   endsubroutine editor_select

   module recursive subroutine editor_insert(self, text, stat)
   !< Insert `text` at the cursor, in place of the selection if any, as one change (one undo); the cursor goes after it.
   !< Statuses: `FIG_ERR_STATE` for a read-only editor, before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self !< Editor.
   character(len=*),          intent(in)            :: text !< Text (UTF-8).
   integer(int32),            intent(out), optional :: stat !< Status.
   endsubroutine editor_insert

   module recursive function editor_word_at_cursor(self) result(word)
   !< The word (letters, digits, `_`) the cursor is in or just after; `''` when none, before `init` and from a task.
   class(code_editor_object), intent(in) :: self !< Editor.
   character(len=:), allocatable         :: word !< Word.
   endfunction editor_word_at_cursor

   module recursive subroutine editor_set_completions(self, words, stat)
   !< The words completion offers (each trimmed of trailing blanks; none: completion off). While the user types a
   !< word, a popup under the cursor lists the words that start with it, then those that contain it, in this order
   !< and in any case; up and down choose, tab or enter inserts, escape closes it. In a key = value language a word
   !< may hold blanks and dashes (`'reynolds number'`): the term is then the line's text up to the cursor, its
   !< indentation kept. Not in comments and strings. Statuses: `FIG_ERR_STATE` before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self     !< Editor.
   character(len=*),          intent(in)            :: words(:) !< Words.
   integer(int32),            intent(out), optional :: stat     !< Status.
   endsubroutine editor_set_completions

   module recursive function editor_completing(self, words) result(open)
   !< True while the completion popup is open (from the frame after the typing that opened it), with the `words` it
   !< offers in its order (blank-padded to the longest). False before `init` and from a task.
   class(code_editor_object),     intent(in)            :: self     !< Editor.
   character(len=:), allocatable, intent(out), optional :: words(:) !< Words offered.
   logical                                              :: open     !< The popup is open.
   endfunction editor_completing

   module recursive subroutine editor_read_only(self, on, stat)
   !< Make the editor read-only (`on` true: the user moves, selects and copies, nothing changes the text but
   !< `set_text`) or editable again. Statuses: `FIG_ERR_STATE` before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self !< Editor.
   logical,                   intent(in)            :: on   !< Read-only.
   integer(int32),            intent(out), optional :: stat !< Status.
   endsubroutine editor_read_only

   module recursive function editor_is_read_only(self) result(on)
   !< Whether the editor is read-only (false before `init` and from a task).
   class(code_editor_object), intent(in) :: self !< Editor.
   logical                               :: on   !< Read-only.
   endfunction editor_is_read_only

   module recursive subroutine editor_set_options(self, line_numbers, tab_size, whitespace, line_highlight, stat)
   !< The editor's options: `line_numbers` shown (default true), `tab_size` [characters] in [1, 16] (default 4),
   !< `whitespace` shown as dots and arrows (default false), the current `line_highlight` (default true). Statuses:
   !< `FIG_ERR_ARGUMENT` for a tab size outside [1, 16]; `FIG_ERR_STATE` before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self           !< Editor.
   logical,                   intent(in),  optional :: line_numbers   !< Line numbers shown.
   integer(int32),            intent(in),  optional :: tab_size       !< Tab size [characters].
   logical,                   intent(in),  optional :: whitespace     !< Blanks and tabs shown.
   logical,                   intent(in),  optional :: line_highlight !< The current line highlighted.
   integer(int32),            intent(out), optional :: stat           !< Status.
   endsubroutine editor_set_options

   module recursive function editor_undo(self, stat) result(done)
   !< Undo the last change (as ctrl+z): true if there was one. Nothing in a read-only editor. Statuses: `FIG_ERR_STATE`
   !< before `init` and from a task.
   class(code_editor_object), intent(inout)         :: self !< Editor.
   integer(int32),            intent(out), optional :: stat !< Status.
   logical                                          :: done !< A change was undone.
   endfunction editor_undo

   module recursive function editor_redo(self, stat) result(done)
   !< Redo the last undone change (as ctrl+y): true if there was one. Statuses: `FIG_ERR_STATE` before `init` and from
   !< a task.
   class(code_editor_object), intent(inout)         :: self !< Editor.
   integer(int32),            intent(out), optional :: stat !< Status.
   logical                                          :: done !< A change was redone.
   endfunction editor_redo

   module recursive function editor_line_rect(self, line, x0, y0, x1, y1) result(visible)
   !< The rectangle [pixels] of `line`'s text area on the last draw, from the left of the text to the right of the
   !< editor (for a popup beside a line, or a test): true when the line was in view. False before the first draw,
   !< before `init` and from a task.
   class(code_editor_object), intent(in)  :: self    !< Editor.
   integer(int32),            intent(in)  :: line    !< Line, from 1.
   real(real64),              intent(out) :: x0      !< Left [pixels].
   real(real64),              intent(out) :: y0      !< Top [pixels].
   real(real64),              intent(out) :: x1      !< Right [pixels].
   real(real64),              intent(out) :: y1      !< Bottom [pixels].
   logical                                :: visible !< The line was in view.
   endfunction editor_line_rect

   module recursive subroutine code_diff(id, left, right, side_by_side, language, width, height, stat)
   !< Draw the difference of two texts (UTF-8, lines ended by LF or CR LF) as a widget at the cursor, `width` x `height`
   !< pixels (0: the available region; negative: up to that distance from its edge), read-only, in IBM Plex Mono:
   !< one column with each removed line of `left` (tinted red, marked `-`) before the added line of `right` (green,
   !< `+`), or `side_by_side`. Lines compared whole, by the diff's algorithm (dtl, the shortest edit script). Drawn by
   !< id, as a widget: the comparison is made again only when a text or the language changes; a diff not drawn for 600
   !< frames is forgotten. Statuses: `FIG_ERR_ARGUMENT` for an empty id, `FIG_ERR_STATE` with no frame open and from a
   !< task. The same in every mode.
   character(len=*),      intent(in)            :: id           !< Widget id (unique in the window).
   character(len=*),      intent(in)            :: left         !< The old text.
   character(len=*),      intent(in)            :: right        !< The new text.
   logical,               intent(in),  optional :: side_by_side !< Two columns (default false: one).
   type(language_object), intent(in),  optional :: language     !< Highlighting (default plain text).
   real(real64),          intent(in),  optional :: width        !< Width [pixels] (default 0: the available width).
   real(real64),          intent(in),  optional :: height       !< Height [pixels] (default 0: the available height).
   integer(int32),        intent(out), optional :: stat         !< Status.
   endsubroutine code_diff

   module recursive subroutine code_diff_lines(left, right, added, removed, stat)
   !< The lines that differ between two texts, as `code_diff` shows them: `added`, the lines of `right` not in `left`,
   !< and `removed`, the lines of `left` not in `right` (from 1, ascending; a changed line is one of each). No frame
   !< needed, any mode; a task may call it. Status: always `FIG_OK` (`FIG_ERR_EXCEPTION` if the native layer fails).
   character(len=*),            intent(in)            :: left       !< The old text.
   character(len=*),            intent(in)            :: right      !< The new text.
   integer(int32), allocatable, intent(out)           :: added(:)   !< Lines of `right` added.
   integer(int32), allocatable, intent(out)           :: removed(:) !< Lines of `left` removed.
   integer(int32),              intent(out), optional :: stat       !< Status.
   endsubroutine code_diff_lines
endinterface
endmodule figure_editor
