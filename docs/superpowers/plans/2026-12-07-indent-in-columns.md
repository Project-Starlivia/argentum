# Indentation in Columns Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Read `.ag` text by columns (spaces or tabs, deeper is nested), read `- name: value` as an object without a name that holds a block, and write two spaces.

**Architecture:** `Line::read` measures where a line's content starts, as an index and as a column. The parser stays recursive: a block is read at one column, and each object reads the block nested in it. Brackets over lines and multi-line values find their closing line by its content, not by its depth. The writer keeps its shape and changes what `indent` writes and when a list object is written with `- ` and its first object.

**Tech Stack:** MoonBit (`moon` 0.1.20261126), package `starlivia/argentum` in `src/`. TypeScript package in `js/` (pnpm, `node --test`).

**Spec:** `docs/superpowers/specs/2026-12-05-indent-and-dash-design.md` (the design, with the reasons) and `SPEC.md` (the rules, already rewritten). Where the two differ, `SPEC.md` is right and the difference is reported.

## Global Constraints

- Work on the branch `indent-and-dash`, in the worktree `C:\Users\taker\.t3\worktrees\argentum\indent-and-dash`. Never commit to `main`.
- A space is one column. A tab goes to the next column that is a multiple of 2.
- Nesting is at most 128 blocks deep, not counting the block of the text itself (`MAX_NESTING = 128`, unchanged).
- Error codes after this plan: `indent-space` and `indent-deep` are gone; `indent-unmatched` and `quote-indent` are new; all others keep their names.
- The writer gives two spaces for each block and never a tab.
- Comments and documentation in the repository are in English, in the plain words `SPEC.md` uses. The words are: column, place, block, nested, list object (see "Words" in `SPEC.md`).
- No prototype in another language. What has to be tried is tried in MoonBit.
- Every task ends with `moon check --deny-warn`, `moon fmt`, `moon info`, and `moon test --target js` passing. Before the last commit of the plan, also `moon test --target wasm`, `--target wasm-gc` and `--target native`.
- `tree-sitter-argentum/` and `editors/` are not in this plan. Their CI jobs read `tests/` and will fail after Task 1; they get a plan of their own before this branch is merged.

## Review Focus

1. A line whose indentation is a space and then a tab (`·→a: 1`): the tab goes to column 2, not 3. Pinned in Task 1, case `valid/090`.
2. One line with 130 `- ` in a row: `indent-limit`, not a crash of the stack. Pinned in Task 2, `error_test.mbt`.
3. CRLF line breaks with a multi-line value: the closing line `··"\r\n` closes, and no `\r` is in the value. Pinned in Task 1, `parser_test.mbt`.
4. A multi-line value or brackets still open when the text ends without a final line break: `quote-unclosed` or `inline-bracket` on the line that opened it. Pinned in Task 1, `error_test.mbt`.
5. A blank line or a comment between a line and the first line nested in it, and between the lines of brackets: it opens and closes nothing, whatever its column. Pinned in Task 1, case `valid/092`.

## File Structure

| File | Change |
|---|---|
| `src/lex_line.mbt` | `Line` gets `indent` and `column` in place of `depth`. `check_indent` goes. `column_after` is new |
| `src/parser_lines.mbt` | `Lines` loses `last_depth`, gets `closer` |
| `src/parser.mbt` | blocks by column; `read_item` for what follows `- ` |
| `src/parser_value.mbt`, `src/lex_quoted.mbt` | multi-line value cut at its closing line |
| `src/lex_list_object.mbt` | `is_plain_after_dash` refuses `-` and `- …` |
| `src/error_kind.mbt`, `src/error.mbt` | kinds and codes |
| `src/writer.mbt`, `src/writer_value.mbt` | two spaces; `- ` with the first object |
| `src/types.mbt`, `src/README.mbt.md` | comments and examples |
| `tests/valid/`, `tests/invalid/`, `tests/CASES.md` | cases |
| `js/src/index.ts`, `js/test/`, `js/README.md`, `playground/src/editor.ts`, `playground/src/sample.ts` | codes, trees, two spaces |
| `README.md`, `README_JA.md`, `DECISIONS.md`, `.editorconfig` | documents |

In the cases below, `·` is a space, `→` a tab and `⏎` a line break. An `expected.json` of a valid case has the shape `src/cases_test.mbt` documents; of an invalid case, `{"line": N, "code": "…"}`. A case is a folder `tests/<valid|invalid>/<name>/` with `input.ag` and `expected.json`. Every `input.ag` ends with a line break.

---

### Task 0: Commit the design and the specification

**Files:**
- Add: `SPEC.md`, `docs/superpowers/specs/2026-12-05-indent-and-dash-design.md`, `docs/superpowers/plans/2026-12-07-indent-in-columns.md`

- [ ] **Step 1: Commit**

```bash
git add SPEC.md docs/superpowers
git commit -m "Specify indentation in columns, and \`- \` with a place of its own"
```

---

### Task 1: Read indentation in columns

`- ` keeps its reading of today in this task: `- name: a` is still the object `name`. The lines nested in a list object are the lines deeper than its `-`.

**Files:**
- Modify: `src/lex_line.mbt`, `src/parser_lines.mbt`, `src/parser.mbt`, `src/parser_value.mbt`, `src/lex_quoted.mbt`, `src/error_kind.mbt`, `src/error.mbt`
- Test: `src/error_test.mbt`, `src/parser_test.mbt`, `tests/valid/`, `tests/invalid/`

**Interfaces:**
- Produces, in `src/lex_line.mbt`:
  - `Line` with `indent : Int32` (the index where its content starts; 0 for a blank line) and `column : Int32` (the column of that index) in place of `depth`.
  - `fn column_after(s : StringView, from : Int32, column : Int32, to : Int32) -> Int32`: the column of `s[to]`, when `s[from]` is at `column` and `s[from:to]` is whitespace.
  - `Line::is_skipped` looks at `text[indent]`.
- Produces, in `src/parser_lines.mbt`: `Lines` with `mut closer : UInt16` (the closing bracket of the innermost open brackets over lines, 0 when none) and without `last_depth`. `Lines::take(self)` takes no depth.
- Produces, in `src/parser.mbt`:
  - `fn read_objects(lines : Lines, column : Int32, depth : Int32) -> Array[Object] raise ParseError`: the objects of the block at `column`. `depth` is how many blocks it is nested in; the block of the text is 0.
  - `fn read_nested(lines : Lines, place : Int32, depth : Int32) -> Array[Object]? raise ParseError`: the block nested in an object at `place`, or `None` when the next line is not deeper than `place`. Raises `NestedTooDeep` when `depth > MAX_NESTING`.
  - `fn read_named(lines : Lines, l : Line, name : Name, place : Int32, depth : Int32) -> Object raise ParseError`.
  - `fn read_brackets(lines : Lines, opener : Line, at : Int32, depth : Int32) -> Array[Object] raise ParseError`.
- Produces, in `src/error_kind.mbt`: kinds `ColumnUnmatched` (code `indent-unmatched`), `ValueLineIndent` (code `quote-indent`), `NestedTooDeep` (code `indent-limit`, in place of `TooManyTabs`). Removed: `TabsTooDeep`, `SpaceIndent`, `MultilineNotClosedBy`. In `src/error.mbt`: `ErrorCode` loses `IndentDeep` and `IndentSpace`, gets `IndentUnmatched` and `QuoteIndent`.

- [ ] **Step 1: Add the valid cases**

| Name | `input.ag` | `expected.json` |
|---|---|---|
| `087-spaces-two` | `a:⏎··b: 1⏎··c:⏎····d: 2⏎` | `[{"name":"a","value":[{"name":"b","value":1},{"name":"c","value":[{"name":"d","value":2}]}]}]` |
| `088-spaces-any-width` | `a:⏎·b: 1⏎·c:⏎········d: 2⏎e: 3⏎` | `[{"name":"a","value":[{"name":"b","value":1},{"name":"c","value":[{"name":"d","value":2}]}]},{"name":"e","value":3}]` |
| `089-child-one-column` | `a: 1⏎b: 2⏎·c: 3⏎d: 4⏎` | `[{"name":"a","value":1},{"name":"b","value":2,"children":[{"name":"c","value":3}]},{"name":"d","value":4}]` |
| `090-tabs-and-spaces` | `a:⏎→b: 1⏎··c: 2⏎·→d: 3⏎` | `[{"name":"a","value":[{"name":"b","value":1},{"name":"c","value":2},{"name":"d","value":3}]}]` |
| `091-first-line-indented` | `··a: 1⏎··b: 2⏎····c: 3⏎` | `[{"name":"a","value":1},{"name":"b","value":2,"children":[{"name":"c","value":3}]}]` |
| `092-comment-any-column` | `a:⏎·····# x⏎⏎··b: 1⏎# y⏎··c: [⏎·# z⏎····d⏎⏎····]⏎` | `[{"name":"a","value":[{"name":"b","value":1},{"name":"c","value":[{"value":"d"}]}]}]` |
| `093-multiline-closing-line` | `text: "⏎····line 1⏎··line 2⏎··"⏎` | `[{"name":"text","value":"  line 1\nline 2"}]` |
| `094-multiline-closing-column-0` | `a:⏎··text: "⏎··line 1⏎"⏎··b: 1⏎` | `[{"name":"a","value":[{"name":"text","value":"  line 1"},{"name":"b","value":1}]}]` |
| `095-multiline-shallow-lines` | `··text: "⏎x⏎⏎y⏎"⏎` | `[{"name":"text","value":"x\n\ny"}]` |
| `096-multiline-children` | `text: "⏎····x⏎····"⏎·note: y⏎` | `[{"name":"text","value":"x","children":[{"name":"note","value":"y"}]}]` |
| `097-multiline-tab-prefix` | `a: "⏎→x⏎→··y⏎→"⏎` | `[{"name":"a","value":"x\n  y"}]` |
| `098-brackets-closing-any-column` | `item: {⏎··kind: fruit⏎}⏎··count: 3⏎` | `[{"name":"item","value":[{"name":"kind","value":"fruit"}],"children":[{"name":"count","value":3}]}]` |
| `099-brackets-shallow-lines` | `··item: {⏎kind: fruit⏎··note: sweet⏎······}⏎····count: 3⏎` | `[{"name":"item","value":[{"name":"kind","value":"fruit","children":[{"name":"note","value":"sweet"}]}],"children":[{"name":"count","value":3}]}]` |
| `100-brackets-empty` | `a: [⏎]⏎b: {⏎····}⏎` | `[{"name":"a","value":[]},{"name":"b","value":[]}]` |

- [ ] **Step 2: Add the invalid cases**

| Name | `input.ag` | `expected.json` |
|---|---|---|
| `107-indent-unmatched` | `a:⏎··x: 1⏎·c: 3⏎` | `{"line":3,"code":"indent-unmatched"}` |
| `108-indent-unmatched-top` | `··a: 1⏎b: 2⏎` | `{"line":2,"code":"indent-unmatched"}` |
| `109-indent-unmatched-in-brackets` | `a: {⏎····x: 1⏎··y: 2⏎····}⏎` | `{"line":3,"code":"indent-unmatched"}` |
| `110-quote-indent` | `a: "⏎··x⏎····"⏎` | `{"line":2,"code":"quote-indent"}` |
| `111-quote-indent-tab-for-spaces` | `a: "⏎··x⏎→"⏎` | `{"line":2,"code":"quote-indent"}` |

- [ ] **Step 3: Add the tests of the errors and of line breaks**

In `src/error_test.mbt`, replace the tests `"error: indent-deep"` and the one for `indent-space` by `"error: indent-unmatched"` and `"error: quote-indent"`, written like their neighbours, with these inputs: `"a:\n  x: 1\n c: 3"` (line 3, `IndentUnmatched`) and `"a: \"\n  x\n    \""` (line 2, `QuoteIndent`). Change `"error: a line has at most 128 tabs"` to build its text with a loop: `n` lines `a:` each two spaces deeper than the one before, then a line `b: 1` two spaces deeper. `n = 128` is read; `n = 129` is `IndentLimit` on the last line. Add:

```mbt
///|
test "error: what is still open when the text ends is reported where it was opened" {
  assert_error("a: 1\nb: \"\n  x", line=2, code=QuoteUnclosed)
  assert_error("a: 1\nb: [\n  x", line=2, code=InlineBracket)
}
```

(`assert_error` stands for the helper `error_test.mbt` already uses to compare a line and a code; use it under its own name.)

In `src/parser_test.mbt`:

```mbt
///|
test "parse: CRLF, with a multi-line value closed by its line" {
  let document = @argentum.parse("a: \"\r\n  x\r\n  \"\r\nb: 1\r\n")
  assert_true(
    document
    is [
      { name: Some("a"), value: String("x"), children: None, },
      { name: Some("b"), value: Number(_), children: None, },
    ],
  )
}
```

- [ ] **Step 4: Run the tests and see them fail**

Run: `moon test --target js`
Expected: FAIL. The new cases fail with `indent-space`, and the new tests do not compile until the codes exist.

- [ ] **Step 5: Measure a line in `Line::read`**

One pass over the whitespace a line starts with gives `indent` and `column`: a space adds 1 to the column, a tab sets it to `(column / 2 + 1) * 2`. A blank line has `indent = 0` and `column = 0`. Add `column_after` with the same counting. Remove `Line::check_indent`.

- [ ] **Step 6: Read blocks by column in `src/parser.mbt` and `src/parser_lines.mbt`**

- `parse`: when a line is there, `read_objects(lines, lines.line.column, 0)`; then any line left is `ColumnUnmatched`.
- `read_objects(lines, column, depth)`, on the next line that is not skipped: at `column`, read it; shallower, return; deeper, `ColumnUnmatched` (a deeper line is always taken by the object before it, so one left here is at no open block). A line whose content is only `lines.closer` ends every block: return.
- `read_nested(lines, place, depth)`: `None` unless the next line is deeper than `place`; else `read_objects` at its column.
- The place of an object on a line of its own is `l.column`. The place of a list object is the column of its `-`; what follows `- ` is read as today, and its nested lines are those deeper than the `-`.
- `ColumnUnmatched` covers the whitespace of the line: `fail(ColumnUnmatched, l.number, 0, l.indent)`.

- [ ] **Step 7: Read brackets over lines by their closing line**

`read_brackets` sets `lines.closer` to `]` or `}` and restores the old one when it returns. The first line in the brackets sets their column, whatever it is. A line whose content is only the closer closes them, at any column. A line of the brackets that is not at their column is `ColumnUnmatched`: nothing outside is looked at. The end of the text is `BracketsNotClosed(list)` on the opener, as today.

- [ ] **Step 8: Cut a multi-line value at its closing line**

In `read_multiline`: take lines until one is whitespace and then only `"` (`l.end == l.indent + 1 && l.text[l.indent] == '"'`); the end of the text first is `MultilineNotClosedAtEnd` on the opener. Then, from the first line to the last: a blank line is an empty line; any other must start with the whitespace of the closing line, unit for unit, or it is `fail(ValueLineIndent, l.number, 0, l.indent)`; what follows that whitespace is written with `write_value_line`. `read_value_line` goes.

- [ ] **Step 9: Change the error kinds and codes**

As under "Interfaces". Messages and hints: `ColumnUnmatched` "no line above starts at this column", hint "start the line where a line above it starts, or deeper than the line before it"; `ValueLineIndent` "the line does not start with the whitespace of the closing line", hint "indent the line as the closing `\"` is indented"; `NestedTooDeep` "nested more than 128 deep". The hint of `MultilineNotClosedAtEnd` becomes "close it with a line of only `\"`".

- [ ] **Step 10: Bring the old cases in line**

Run `moon test --target js`. For each case of `tests/` that now fails:
- an invalid case whose input is now read: delete its folder (the new valid cases cover it), unless its name says something no new case does; then move it to `tests/valid/` under the next free number with its tree;
- an invalid case with another code: set the code and the line in `expected.json`, and rename the folder after the code;
- a valid case: never expected in this task. Stop and report.

Known: `invalid/003` to `006` (spaces in the indentation), `008` (two tabs deeper) and `038`, `041` (closing line not one tab deep) are read; `007` is `not-an-object`; `046` is `quote-indent` on line 2; `103` (a shallower line in brackets) is `indent-unmatched`.

- [ ] **Step 11: Run everything**

Run: `moon check --deny-warn && moon fmt && moon info && moon test --target js`
Expected: PASS. `pkg.generated.mbti` shows only the two codes removed and the two added.

- [ ] **Step 12: Commit**

```bash
git add src tests
git commit -m "Read indentation in columns"
```

---

### Task 2: `- ` opens a block where the next word is

**Files:**
- Modify: `src/parser.mbt`, `src/lex_list_object.mbt`, `src/types.mbt`
- Test: `src/error_test.mbt`, `src/parser_test.mbt`, `tests/valid/`, `tests/invalid/`

**Interfaces:**
- Consumes: `read_objects`, `read_nested`, `read_named`, `column_after` of Task 1.
- Produces, in `src/parser.mbt`: `fn read_item(lines : Lines, l : Line, at : Int32, place : Int32, depth : Int32) -> Object raise ParseError`: the object written at `l.text[at]`, which is at column `place`: a list object when a `- ` is there, an object with a name otherwise. It replaces `read_object`, `read_list_object` and `read_after_dash` on a line; inside `[` over lines, where a `- ` is text, the reading of today stays under the name `read_list_line`.

- [ ] **Step 1: Add the valid cases**

| Name | `input.ag` | `expected.json` |
|---|---|---|
| `101-list-object-record` | `steps:⏎··- name: build⏎····run: make⏎······shell: bash⏎··- name: test⏎` | `[{"name":"steps","value":[{"value":[{"name":"name","value":"build"},{"name":"run","value":"make","children":[{"name":"shell","value":"bash"}]}]},{"value":[{"name":"name","value":"test"}]}]}]` |
| `102-list-object-wide-dash` | `-···name: build⏎····run: make⏎` | `[{"value":[{"name":"name","value":"build"},{"name":"run","value":"make"}]}]` |
| `103-list-object-children-of-first` | `- size: large⏎····unit: cm⏎··color: red⏎` | `[{"value":[{"name":"size","value":"large","children":[{"name":"unit","value":"cm"}]},{"name":"color","value":"red"}]}]` |
| `104-list-in-list` | `- - a⏎··- b⏎- - c⏎` | `[{"value":[{"value":"a"},{"value":"b"}]},{"value":[{"value":"c"}]}]` |
| `105-list-in-list-mixed` | `- - a⏎··x: 1⏎- - - b⏎` | `[{"value":[{"value":"a"},{"name":"x","value":1}]},{"value":[{"value":[{"value":"b"}]}]}]` |
| `106-list-object-nested-value` | `- g:⏎····a: 1⏎··h!⏎` | `[{"value":[{"name":"g","value":[{"name":"a","value":1}]},{"name":"h","value":null}]}]` |
| `107-list-object-multiline` | `- text: "⏎····x⏎····"⏎··n: 1⏎` | `[{"value":[{"name":"text","value":"x"},{"name":"n","value":1}]}]` |
| `108-list-object-tab-after-dash` | `-→a: 1⏎→b: 2⏎` | `[{"value":[{"name":"a","value":1},{"name":"b","value":2}]}]` |
| `109-list-object-quoted-dash` | `- "- a"⏎- "-"⏎` | `[{"value":"- a"},{"value":"-"}]` |
| `110-list-object-value-children` | `- red⏎·shade: dark⏎` | `[{"value":"red","children":[{"name":"shade","value":"dark"}]}]` |

- [ ] **Step 2: Add the invalid cases**

| Name | `input.ag` | `expected.json` |
|---|---|---|
| `112-empty-list-object-after-dash` | `- -⏎` | `{"line":1,"code":"empty-list-object"}` |
| `113-indent-unmatched-under-dash` | `-···a: 1⏎··b: 2⏎` | `{"line":2,"code":"indent-unmatched"}` |
| `114-nested-none-at-the-name` | `- g:⏎··a: 1⏎` | `{"line":1,"code":"nested-none"}` |

- [ ] **Step 3: Add the test of the limit on one line**

In `src/error_test.mbt`:

```mbt
///|
test "error: `- ` on one line is nested at most 128 deep" {
  // The n-th `-` is in a block nested n - 1 deep.
  assert_true(@argentum.parse("- ".repeat(129) + "a") is [_])
  assert_error("- ".repeat(130) + "a", line=1, code=IndentLimit)
}
```

- [ ] **Step 4: Run the tests and see them fail**

Run: `moon test --target js`
Expected: FAIL: `101` reads `run` as a child of `name`, `104` reads the string `- a`.

- [ ] **Step 5: Implement `read_item`**

At `l.text[at]`, which is at column `place`:
- a `-` and nothing after it: `NothingAfterDash`;
- `- `: let `next` be where what follows starts, and `inner` its column (`column_after`). When what follows is another `- ` or reads as an object (the test of today: `may_be_object` and `read_name`), the list object is `{ name: None, value: Objects(block), children: None }`, where `block` is `read_item(lines, l, next, inner, depth + 1)` and then the objects that `read_objects(lines, inner, depth + 1)` gives; `NestedTooDeep` when `depth + 1 > MAX_NESTING`. Otherwise it has the value read at `next`, and its children are `read_nested(lines, place, depth + 1)`;
- anything else: `read_named(lines, l, read_name(…), place, depth)`.

`read_objects` calls `read_item(lines, l, l.indent, l.column, depth)` for every line.

- [ ] **Step 6: Refuse `-` and `- …` as plain after `- `**

`is_plain_after_dash(s)` is also false when `s` is `-`, or starts with `-` and then whitespace.

- [ ] **Step 7: Bring the old cases in line**

- `valid/042`, `068`, `073`, `079`: the input stays; `expected.json` gets the tree with the object without a name around each `- name`.
- `valid/045`, `046`, `058`, `061`: where a `- name:` has its value one tab deeper, or a `- name: value` has a child one tab deeper, move those lines one tab deeper, so that the case says what its name says; then set `expected.json`.
- `valid/076`: the lines `- -` and `- - -` go; `expected.json` gets lists in lists for the rest.
- `invalid/024`: stays `nested-none`. `invalid/028` (`- stop!` with a line below) is read: delete it. `invalid/043`: set the code the new rules give, and rename.
- Change the comment in `src/types.mbt` (`- name: a` is the same object as `name: a`) to say what `SPEC.md` says under "Data model".

- [ ] **Step 8: Run everything**

Run: `moon check --deny-warn && moon fmt && moon info && moon test --target js`
Expected: PASS, with the round trip of every case of `tests/valid`: the writer of today writes a list object in brackets, which reads back as the same tree.

- [ ] **Step 9: Commit**

```bash
git add src tests
git commit -m "Read \`- \` before an object as a block of its own"
```

---

### Task 3: The writer

**Files:**
- Modify: `src/writer.mbt`, `src/writer_value.mbt`, `src/README.mbt.md`
- Test: `src/writer_test.mbt`

**Interfaces:**
- Consumes: `is_plain_after_dash` of Task 2.
- Produces: `indent(out, depth)` writes `2 * depth` spaces. `write_object` gets `on_dash_line~ : Bool = false`: the object follows `- ` on a line that is already indented.

- [ ] **Step 1: Write the failing tests**

In `src/writer_test.mbt`, with the helpers the file already has for building trees:

```mbt
///|
test "stringify: two spaces for each block" {
  let document : @argentum.Document = [
    @argentum.Object::named("a", Objects([@argentum.Object::named("b", String("c"))])),
  ]
  inspect(@argentum.stringify(document), content="a:\n  b: c\n")
}

///|
test "stringify: a list object that does not fit on one line starts with its first object" {
  let long = "x".repeat(50)
  let document : @argentum.Document = [
    @argentum.Object::unnamed(
      Objects([
        @argentum.Object::named("a", String(long)),
        @argentum.Object::named("b", String(long)),
      ]),
    ),
  ]
  inspect(@argentum.stringify(document), content="- a: \{long}\n  b: \{long}\n")
}

///|
test "stringify: a list in a list that cannot be on one line" {
  let inner = @argentum.Object::unnamed(
    String("a"),
    children=[@argentum.Object::named("n", String("1"))],
  )
  let document : @argentum.Document = [
    @argentum.Object::unnamed(Objects([inner, @argentum.Object::unnamed(String("b"))])),
  ]
  inspect(@argentum.stringify(document), content="- - a\n    n: \"1\"\n  - b\n")
}

///|
test "stringify: after `- `, a string that would be read as a list object is quoted" {
  let document : @argentum.Document = [
    @argentum.Object::unnamed(String("- a")),
    @argentum.Object::unnamed(String("-")),
  ]
  inspect(@argentum.stringify(document), content="- \"- a\"\n- \"-\"\n")
}

///|
test "stringify: a multi-line value is two columns deeper than its object" {
  let document : @argentum.Document = [
    @argentum.Object::named("t", String("x\ny")),
  ]
  inspect(@argentum.stringify(document), content="t: \"\n  x\n  y\n  \"\n")
}
```

- [ ] **Step 2: Run them and see them fail**

Run: `moon test --target js -p starlivia/argentum -f writer_test.mbt`
Expected: FAIL: tabs where spaces are expected, `- {` where `- a:` is expected.

- [ ] **Step 3: Implement**

- `indent` writes two spaces for each `depth`. The width of a line is `2 * depth + head.length()`.
- In `write_object`, for a value of objects that is not written on one line: when the object has no name, no children, is on a line of its own (`place is Line`) and has objects, write `- `, then the first object with `write_object(out, first, depth + 1, Line, on_dash_line=true)`, then the rest with `write_objects(out, rest, depth + 1, Line)`. Fail as `indent` does when `depth + 1 > MAX_NESTING`. Inside `[` over lines (`ListLine`) brackets over lines stay.
- With `on_dash_line`, `write_object` does not write the indentation.
- Update the existing expectations of `writer_test.mbt` from tabs to two spaces, and from `- {` over lines to the new form, one by one; do not rewrite a test whose tree is not affected.
- Update the doc comment of `stringify` and the examples of `src/README.mbt.md`.

- [ ] **Step 4: Run everything**

Run: `moon check --deny-warn && moon fmt && moon info && moon test --target js`
Expected: PASS, with the round trip of every case of `tests/valid`.

- [ ] **Step 5: Commit**

```bash
git add src
git commit -m "Write two spaces, and a list object with its first object"
```

---

### Task 4: The TypeScript package and the playground

**Files:**
- Modify: `js/src/index.ts`, `js/README.md`, `playground/src/editor.ts`, `playground/src/sample.ts`
- Test: `js/test/*.test.ts`

**Interfaces:**
- Consumes: the codes of Task 1.

- [ ] **Step 1: Change `ErrorCode` in `js/src/index.ts`**: remove `"indent-deep"` and `"indent-space"`, add `"indent-unmatched"` and `"quote-indent"`, in the order of the letters.

- [ ] **Step 2: Bring the tests of `js/test/` in line** with the new trees and codes, and with texts written in two spaces. Add one test that parses `"steps:\n  - name: build\n    run: make\n"` and expects one object without a name whose value has `name` and `run`.

- [ ] **Step 3: Run**

Run: `cd js && pnpm test`
Expected: PASS.

- [ ] **Step 4: The playground**: `indentUnit.of("  ")` in `playground/src/editor.ts`; the sample of `playground/src/sample.ts` in two spaces and with the same data as `tests/valid/058`. Run its build and its tests as its `package.json` names them.

- [ ] **Step 5: Commit**

```bash
git add js playground
git commit -m "Give the new error codes in TypeScript, and indent the playground with two spaces"
```

---

### Task 5: The documents

**Files:**
- Modify: `README.md`, `README_JA.md`, `DECISIONS.md`, `.editorconfig`, `tests/CASES.md`

- [ ] **Step 1: `README.md` and `README_JA.md`**: the sample in two spaces, with the text of `tests/valid/058`; the row "Indentation is tabs only" becomes "Indentation is spaces or tabs: deeper is nested"; the row that says `[color: blue]` is `- color: blue` says it is `color: blue` in a list, and that `- color: blue` is `[{color: blue}]`.

- [ ] **Step 2: `DECISIONS.md`**: add sections dated 2026-12-07, each with "Why" and "Considered instead" as the others have, taken from the design: "Indentation is counted in columns", "A tab is two columns", "`- ` before an object opens a block" (which answers the section of 2026-12-01 on `- color: blue`), "`- - a` is a list in a list" (which takes back the section of 2026-12-04), "A closing line may be at any column", "`|` and `>` of YAML are left out", "The writer gives two spaces". Add the list "What others do" of the design to the first.

- [ ] **Step 3: `.editorconfig`**: for `*.ag`, `indent_style = space`, `indent_size = 2`, `tab_width = 2`.

- [ ] **Step 4: `tests/CASES.md`**

Run: `moon run tests/list_cases.mbtx`
Expected: `tests/CASES.md` lists every case of `tests/`.

- [ ] **Step 5: Run on every target**

Run: `moon check --deny-warn && moon test --target wasm && moon test --target wasm-gc && moon test --target js && moon test --target native`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add README.md README_JA.md DECISIONS.md .editorconfig tests/CASES.md
git commit -m "Document indentation in columns"
```
