# Indentation in columns, and `- ` with a place of its own

2026-12-05, rewritten 2026-12-07. A design, not yet built. It changes the format:
SPEC.md, the parser, the writer, the tests, and after them the grammars of the editors.

The first version of this document counted levels of one unit for a file. It was dropped
on 2026-12-07 for what is below; see "Approaches".

## Why

A writer should be free in how a file is indented. Today a line is indented with tabs
and nothing else; a space in the indentation is the error `indent-space`. People who
come from YAML write spaces, and their editors write spaces when Tab is pressed.

Once spaces are read, the most common shape of YAML, a list of records, can be written
with the same lines and the same nesting as in YAML:

```
steps:
  - name: build
    run: make
  - name: test
```

Today the same data needs brackets (`- {name: build, run: make}`), or two more lines
for each record (`- {` … `}`).

## Goals

- A line is indented with spaces, of any number, or with tabs.
- A line that is deeper than another is nested in it. Lines at the same column follow
  each other. This is how YAML reads indentation.
- `- name: value` and the lines below `name` are one object without a name that holds
  them, as in YAML. `- - a` is a list in a list.
- Whatever cannot be placed is an error.
- What the writer gives, and what the documents show, is two spaces.

## Not goals

- `|` and `>` of YAML. Looked at and left out; see "Considered and left out".
- A line that is only `-`. It stays the error `empty-list-object`.
- An option of the writer for tabs or for another width. One tree gives one text.
- Keeping how a file was indented in a tree.
- Reading YAML. A YAML file is not an Argentum file; only these shapes are shared.
- The limits on names. `- first name: Taro` is a string today and stays one.

## Words

- **column**: where a line starts, counted from 0. A space is one column. A tab goes to
  the next column that is a multiple of 2.
- **place** of an object: the column where it is written. For an object on a line of
  its own, the column of the line. For what follows `- `, the column where it starts.
  For a list object, the column of its `-`.
- **block**: objects that follow each other at one column.

## The rules

### 1. Columns

1. Indentation is the whitespace a line starts with. Its column is counted as under
   "Words". Spaces and tabs may both be in it.
2. The objects of a text are a block. Its column is the column of the first object,
   which may be indented.
3. The lines nested in an object are a block. Its column is the column of its first
   line, which is deeper than the place of the object, by one column or more.
4. Every later line of a block is at exactly its column.
5. A line that is shallower closes blocks until one has its column. If no open block
   has it, the line is an error.
6. A line that is deeper than the block it follows is nested in the object before it
   (rule 3). What that means is as today: the children of `name: value`, of `- value`;
   the value of `name:`; an error after `name!`.
7. Blank lines have no column, as today. A comment may be indented with any whitespace;
   it opens and closes nothing.
8. Blocks are nested at most 128 deep, not counting the block of the text itself
   (`indent-limit`). Today a line with 128 tabs is read, and one with 129 is not. The
   block that `- ` opens counts as one. The lines in brackets over lines count as one,
   and so do the children after the closing bracket, at the same depth.

There is no unit, and no line is "too deep": `indent-deep` goes.

```
a: 1
b: 2
 c: 3        nested in b: one column is enough
d: 4

a:
  x: 1
 c: 3        an error: no open block is at column 1
```

### 2. `- ` opens a block where the next word is

1. `- ` followed by an object (`name: value`, `name:`, `name!`) or by another `- ` is
   read as if what follows were on a line of its own, at the column where it is
   written. The list object is an object without a name; its value is the block that
   starts there.

   ```
   - name: build        the - is at column 0, name at column 2
     run: make          column 2: follows name
       shell: bash      deeper than run: nested in run
   - name: test         column 0: the next list object
   ```

   is `[{name: build, run: make}, {name: test}]`, with `shell` a child of `run`.
2. What follows `- ` has its place where it is written, whatever the whitespace after
   the `-` is: `-   name: build` puts `name` at column 4, and `run` follows it at
   column 4.
3. A line between the column of the `-` and the column of the block is an error
   (rule 1.5).
4. `- - a` is a list in a list. The second `-` has its place at its column, and a line
   at that column that starts with `- ` follows it:

   ```
   - - a
     - b
   - - c
   ```

   is `[[a, b], [c]]`. The block of the second `-` holds any object: `- - a` followed
   by `x: 1` at the column of the second `-` is `[[a, x: 1]]`. The string `- a` is
   written `- "- a"`. This takes back the decision of 2026-12-04.

   A `-` with nothing after it is an error wherever it is, so `- -` and `- - -` are
   `empty-list-object`. Today they are the strings `-` and `- -`; these are written
   `- "-"` and `- "- -"`.
5. `- value`, where what follows is not an object and not `- `, is as today: an object
   without a name with that value. The lines deeper than its `-` are its children.
   Whether what follows is an object is tested as today (`may_be_object` and
   `read_name`). `- "`, `- [` and `- {` open what they open today.
6. An object without a name that has both a value of objects and children cannot be
   written this way. It is written with brackets over lines, as today.

The same in one sentence: `- X`, where X is an object or a list object, is a line that
is only `-` with X on the next line, one block deeper, and the first of the two lines
pulled up.

### 3. Multi-line values

1. A value that is only `"` opens it, as today.
2. The line that closes it is the first line after it that is whitespace and then only
   `"`. Nothing else can be that line: inside the value an unescaped `"` is an error,
   and a value line that is only `"` is written `\"`.
3. The closing line may be at any column: deeper than the object that opened the
   value, at its column, or shallower. Between the opening and the closing line no
   block is opened or closed.
4. Every line in between starts with the same whitespace as the closing line,
   character for character. That whitespace is removed; the rest is the line. A line
   that does not start with it is an error.
5. A blank line in between is an empty line of the value, as today.
6. The children of the object come after the closing line, as a block of their own
   (rule 1.3). Their column need not be that of the closing line.

```
text: "
    line 1
  line 2
  "
```

The closing line has two spaces. The value is `  line 1` and `line 2`.

```
text: "
  line 1
"
```

The closing line has no whitespace, so nothing is removed. The value is `  line 1`.

### 4. Brackets

1. On one line, `[…]` and `{…}` are as today.
2. Over lines: the lines inside are a block. Its column is the column of its first
   line, which may be any column: deeper than the object that opened the brackets, at
   its column, or shallower. The blocks that were open before the brackets are not
   seen inside: a line inside is at the column of a block opened inside, or it is
   `indent-unmatched`.
3. A line with only `]` after `[`, or only `}` after `{`, closes them, at any column.
   Nothing else can be that line: inside `{` a line is an object, which `}` alone is
   not, and inside `[` a value that is only `]` is quoted, as today.
4. After the closing line, the blocks that were open before are open again. The lines
   deeper than the place of the object are its children, a block of their own.
   Brackets that are not closed when the text ends are `inline-bracket`, on the line
   that opened them. No line "with fewer tabs" ends them any more.
5. Inside `[`, on one line and over lines, a `- ` is text, as today: `[- a]` has the
   value `- a`, and so has the line `- a` inside `[` over lines. An element there is a
   name with its value, or a value.
6. `[color: blue]` holds the object `color` itself, as today. It is no longer "the same
   as `- color: blue`", which now has an object without a name around it:
   `- color: blue` is `[{color: blue}]`. An object with a name in a list is written on
   a line without `- `, which is already read today (tests 054, 078).

This differs from YAML, where `[a: 1]` is `[{a: 1}]`. It is kept so that every tree
stays writable in brackets.

### 5. Tabs

A tab goes to the next column that is a multiple of 2. So a tab at the start of a line
is two columns, and a `-` at an even column followed by a tab puts the next word where
`- ` does.

A file of tabs only reads as it does today, where it has no `- ` before a name or
before another `-`. With tabs shown 2 wide, the nesting of every text looks as it is
read. With another width, a text that mixes tabs and spaces may look otherwise than it
is read; a text of tabs only, or of spaces only, shows its nesting rightly at any width.

The lines of a multi-line value are not counted in columns: their whitespace is
compared with that of the closing line character for character (rule 3.4). A tab there
and two spaces look the same and are not the same.

### 6. Trees that change

Texts without `- ` before a name, or before another `-`, keep their trees. The writer
of today never puts `- ` before a name. It does write `- - a` for the string `- a` and
`- -` for the string `-`; these two change.

Texts with `- ` before a name, as written today with tabs (a tab is two columns, so
"one tab deeper than the `-`" is the column of the name):

| The `-` line | Below it | Today | After | |
|---|---|---|---|---|
| `- a: 1` | nothing | `[a: 1]` | `[{a: 1}]` | changes silently |
| `- a: 1` | `b: 2`, one tab deeper | `b` is a child of `a` | `[{a: 1, b: 2}]` | changes silently |
| `- s!` | nothing | `[s!]` | `[{s!}]` | changes silently |
| `- g:` | lines one tab deeper | the value of `g` | `nested-none` | read → error |
| `- a: "`, `- a: [`, `- a: {` | lines and closer one tab deeper | `[a: …]` | `[{a: …}]` | changes silently |
| `- a: 1` | `b: 2`, two tabs deeper | `indent-deep` | `b` is a child of `a` | error → read |
| `- g:` | lines two tabs deeper | `indent-deep` | the value of `g` | error → read |
| `- s!` | `x: 1`, one tab deeper | `nested-after-bang` | `[{s!, x: 1}]` | error → read |
| `- - a` | | the string `- a` | `[[a]]` | changes silently |
| `- -` | | the string `-` | `empty-list-object` | read → error |

A text changes silently where the name has its value on the line, or opens a
multi-line value or brackets over lines; where the value is nested lines (`- g:`), the
text becomes an error.

In `tests/`: `valid/042`, `045`, `046`, `058`, `061`, `068`, `073`, `079` have `- `
before a name, and `valid/076` has `- -`; `invalid/024`, `028`, `043` have `- ` before
a name. The sample of the README (`valid/058`) is rewritten.

Cases without `- ` change too, because spaces are read and nothing is "too deep".
`invalid/003` to `007` are for `indent-space`, `invalid/008` for `indent-deep`.
`invalid/038` (`a: "`, a line with a tab, `"` at column 0) and `invalid/041` (value
lines aligned with spaces) are read. `invalid/046` (a `"` line deeper than the value
lines) becomes `quote-indent`. Every case of `invalid/` is read again against the
rules above.

`types.mbt` says "`- name: a` is the same object as `name: a`". That is no longer so.
The types themselves (`Object`, `Value`) do not change, and no tree stops being
writable.

### 7. The writer

- Two spaces for each block. Lists are written `- `.
- An object without a name whose value is objects, when it has no children and is not
  written in brackets on one line, is written as `- ` with its first object, and the
  rest two columns deeper. It is not written on one line when the line would be longer
  than 80, or when it cannot be: an object inside has children. Today it is written in
  brackets over lines.
- Brackets over lines stay for an object that has both a value of objects and children,
  and for an object without a name inside `[` over lines, where no `- ` is written.
- After `- `, a string that is `-`, or that starts with `-` and whitespace, is quoted.
- The 80 of a line is counted in columns, with its indentation.
- A line that would be nested deeper than 128 cannot be written; what would be on it is
  written in brackets on its line, as today past 128 tabs.
- The lines of a multi-line value, and its closing line, are two columns deeper than
  the place of the object.
- The order of choices stays: brackets on one line when the line is at most 80 long,
  otherwise lines.
- Reading back what is written gives the same tree. The tests of the writer hold this.

### 8. Errors

`indent-space` and `indent-deep` go. `indent-limit` stays.

| Code | Error |
|---|---|
| `indent-unmatched` | a line at a column that no open block has |
| `quote-indent` | a line of a multi-line value that does not start with the whitespace of its closing line |

`quote-unclosed` for a multi-line value is now only: the text ends before a closing
line. It is reported on the line that opened the value. No line "with too few tabs"
ends a value any more.

The errors of a multi-line value are found in this order: first that it is closed;
then its lines from top to bottom, and on each line its whitespace before its escapes.

The codes are part of the TypeScript package (`ErrorCode` in `js/src/index.ts`) and of
the table of SPEC.md.

## What stays as it is, and is known

- A line that is one column too deep, right after a line that can have children, is
  read as its child without an error. It is so today with one tab too many. YAML reads
  `b:` then a deeper line the same way, and refuses it after `b: 2` only because a YAML
  value cannot have children.
- In a file indented with four spaces, the lines that follow `- name` are at column 6,
  which the Tab key does not stop at. `-   name` puts them at column 8.
- `- Warning: disk full` is an object, and `- first name: Taro` is a string, as today.
- A multi-line value whose closing line is forgotten goes on to the closing line of the
  next one. The error then comes on a later line, most often as `quote-bare` where the
  next value opens. Today a line with too few tabs stops it at once.

## Approaches

**How depth is counted**

1. *Levels of one unit for a file, set by the first indented line* (Haml). The first
   version of this document. Every shifted line is an error. But `- ` is two characters
   and a level may be four: the word after `- ` then has one place by the rule and
   another on the screen, and the fix was to demand `-   name`. The unit also needed
   rules of its own: which line sets it, what a multi-line value before it does, what
   the first `-` does.
2. *Columns: deeper is nested, the same column follows* (YAML, Python, Scala 3).
   **Chosen.** The place of a word is where it is written, so what is seen and what is
   read cannot differ, and the rules of the unit are not needed. A line one column too
   deep is not always an error.

**Tabs**

- *Not allowed* (YAML, Nim, F#, Lean 4). Files of today are tabs.
- *One of tabs or spaces for a file* (Haml, Pug, Sass, GDScript). Needs columns of
  spaces to align below `- name` in a file of tabs.
- *The whitespace compared as text* (Scala 3). No width, but `- name` has a place that
  no whitespace of tabs can name.
- *A width taken from the first indentation of the file.* No language found does this.
- *A fixed width* (Python 8, Haskell 8, CommonMark 4). **Chosen, with 2**: a tab, two
  spaces and `- ` are then the same step, and 2 is what the writer gives.

**What is removed from the lines of a multi-line value**

- *The whitespace of the first line* (YAML, which needs `|2` for a value whose first
  line starts with spaces).
- *The whitespace of the closing line* (Swift, C#; Java counts the closing line in).
  **Chosen**: any value can be written, and SPEC.md already makes that line
  unmistakable.

**`- - a`**

- *The string `- a`*, as decided on 2026-12-04. Differs from YAML without an error.
- *A list in a list.* **Chosen**: the rule for `- name` gives it with no word added.

## What others do

Read in their sources and specifications on 2026-12-05 and 2026-12-07.

- Depth by columns: YAML 1.2.2; Python; Scala 3 ("Indentation widths are the
  indentation prefixes themselves, ordered by the string prefix relation").
- `- ` as indentation: YAML 1.2.2 ("both the `-` indicator and the following spaces are
  considered to be part of the indentation of the nested collection"); CommonMark (a
  list item is continued at the width of the marker plus the 1 to 4 spaces after it).
  NestedText has no such notation.
- One unit for a file, no `- ` with content on its line: Haml, Pug, Stylus, Sass,
  CoffeeScript, GDScript, LiveScript; Genie declares it (`[indent=4]`).
- Tabs with a fixed width: Python (8, and counted again with 1; both must agree, else
  `TabError`; CPython 3.11 `tokenizer.c`), Haskell 2010 (8), CommonMark (4), Slim
  (4, an option of the parser), reStructuredText (8, a setting).
- Tabs not allowed: YAML, NestedText, Nim, Elm, F#, Lean 4.
- Multi-line strings: Swift and C# remove the whitespace before the closing quotes from
  every line; Java counts the line of the closing delimiter in; YAML takes the first
  line, or a number after `|`.
- Shifted lines, tried with the YAML parser of Bun 1.3.14: `b: 2` then ` c: 3` is an
  error; `b:` then ` c: 3` is `{b: {c: 3}}`; `- b` then ` - c` is the string `b - c`;
  `a:`, `  b:`, ` c: 1` is an error; `- - a`, `  - b` is `[[a, b]]`.
- Width in style guides and formatters. 2: Nim, Scala, MoonBit, Prettier, JavaScript
  Standard, Google Java and C++, Elixir; libyaml, go-yaml and jq write 2. 4: Python,
  Rust, Kotlin, C#, F#, PHP, Julia, Zig, Elm.
- Tabs only came with commit 87e53a5, which replaced value lines aligned with spaces by
  the quoted block one tab deeper.

## Considered and left out

- **`|` of YAML.** One line fewer than the `"` block, and `"` and `\` need no escape.
  But its lines end where the indentation goes back, so nothing can be nested in the
  object after it. There would be two ways to write a multi-line value, and one of them
  without children. Not added, and a value that is only `|` stays the string `|`.
- **`>` of YAML.** The value is not what is seen: line breaks become spaces by three
  rules. Against "What you see is the value".
- **A line that is only `-`.** `- name: value` writes the same tree.

## What it touches

In this order. The format comes first; the grammars of the editors follow and may lag.

- `SPEC.md`: Words, Classifying lines, Objects, Quoted (multi-line), List objects,
  Brackets over lines, Data model, Errors. `README.md`, `README_JA.md`,
  `src/README.mbt.md`, `js/README.md`: the examples in two spaces, the row "Indentation
  is tabs only", the row about `[color: blue]`.
- `DECISIONS.md`: new sections for columns, for tabs, for `- `, for the closing line,
  for what was left out, and for what the writer gives. The sections of 2026-12-01 on
  `- color: blue` and of 2026-12-04 on the first `- ` are answered, not rewritten.
- `tests/`: `CASES.md`, `valid/`, `invalid/`. The cases written with tabs stay where
  their trees stay. New cases for spaces, for mixed tabs and spaces, for each rule
  above and each new error.
- `src/`: `lex_line.mbt` (`Line::read` counts the column; `check_indent` goes),
  `parser_lines.mbt` and `parser.mbt` (blocks by column instead of depths by tab,
  `read_after_dash`), `parser_value.mbt` and `lex_quoted.mbt` (the closing line),
  `lex_list_object.mbt`, `error_kind.mbt`, `writer*.mbt`, `types.mbt` (comments).
- `js/`: `ErrorCode`, the tests of the tree. `playground/`: the editor indents with two
  spaces.
- `editors/vscode/`, `editors/zed/`, `.editorconfig`: two spaces, tabs shown 2 wide.
- `tree-sitter-argentum/`: `scanner.c` counts tabs today. After the rest.
- `benches/`: the texts are written with tabs. Whether to add the same texts in spaces
  is left to the builder.

Speed matters here (see the commits on `Line::read`): the line is still measured in one
pass. A multi-line value is cut at its closing line, which is found by reading on.

## Left to the builder

- Whether it is one pull request or several.
- The words of the messages and of the hints of the new errors.
- How the open blocks are kept, and how the lines of a multi-line value are held until
  the closing line is read.
- Other branches are open on this repository (`au-spec`, `flat-reader`, `grammar-words`
  and more). Which of them touch the same files is to be looked at before starting.

## Calls made here, not by the author of the format

- The first object of a text may be indented (rule 1.2), as in YAML. The author leaned
  to this on 2026-12-07 and has not settled it.
- A comment is free in its indentation (rule 1.7).
- After a closing bracket the children are a block of their own (rule 4.4). Found by
  the review of this document. That the lines in brackets and the closing bracket may
  be at any column was decided by the author on 2026-12-07 ("we allow everything"), as
  was that the lines of a multi-line value need not be deeper than their object.
- Inside brackets over lines the blocks outside are not seen (rule 4.2). It follows
  from lines inside that may be shallower than the object.
- Inside `[`, a `- ` stays text (rule 4.5), so that `valid/082` keeps its tree.
- `- -` is an error, not the string `-` (rule 2.4).
- The order in which the errors of a multi-line value are found (rule 8).
- The children of an object with a multi-line value need not be at the column of its
  closing line (rule 3.6).
- The closing bracket is at the column of the lines inside (rule 4.2), as today.
- Mixed tabs and spaces are not an error (rule 5).
- The two new codes and their names (rule 8).
- The writer writes `- - a` for a list in a list that does not fit on one line, by the
  same rule as for a record (rule 7).
- `|` is not reserved.
