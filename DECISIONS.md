# Decisions

Choices about the format that were weighed and settled, with the reason.
What the rules are is in [SPEC.md](SPEC.md); this file says why.

## A list item can have children

2026-12-01

An item of a list can have children, named nodes or a list, as `name: value` can.

```
items:
	- 10
	- hello
	- md:
		note: x
```

**Considered instead:** an item cannot have children. A run of things with structure
would be written only as nodes with the same name, a list written on lines and a
value list `[a, b]` would be able to say exactly the same things, and a list would
hold nothing but values and lists.

**Why not:** plain values and things that carry something below them can sit in the
same list. Forbidding children would force the whole list to be rewritten as named
nodes as soon as one item needs them.

A line with only `-` is an error. The empty string is `- ""`.

## A line with a name can be an item

2026-12-01

After `- `, a line with a name can come: `- name: value`, `- name:`, `- name!`.
It is that item. Anything else after `- ` is a value.

```
items:
	- 10
	- hello
	- md:
		note: x
	- color: blue
```

**Before:** everything after `- ` was the value, so `- color: blue` was the string
`color: blue`. A list could hold values only.

**Why:** a list can hold plain values and named things side by side, and
`- color: blue` reads as it looks. To put the string in a list, quote it:
`- "color: blue"`.

`- - a` is an error. A list in a list is written `- [a, b]`, or as a list below
an item. Reading `- - a` as a list in a list would make the line after `- ` and
the lines one tab deeper siblings, and then `- color: blue` could not be an
ordinary pair with its children below it.

## A blank line has no meaning

2026-12-01

A blank line is skipped, wherever it is. It does not end a list, and it does not
separate one group of lines from the next. The only place a blank line counts is
inside a multi-line value, where it is an empty line of the value.

**Considered instead:** a blank line separates blocks, so that lines with a name
and a list could follow each other at the same depth when a blank line is between
them.

**Why not:** adding or removing one blank line would change the tree, or turn a
file that is read into an error. A blank line between two lines with a name is
there to be read more easily, and would have to mean something too. Most data
formats ignore blank lines (JSON, YAML, TOML, KDL); the ones that do not are
formats for records (Debian control files) and for documents (Markdown), where
it is a source of rules that are hard to keep in mind.

## At the top level, lines with a name and lists can follow each other

2026-12-01

```
abc: d
efg: c
- a
- b
def: g
```

A file is a sequence of blocks. A block is a run of lines with a name, or a list.
Where the kind of line changes, the next block starts. Below a line it stays as it
was: its lines all start with `- `, or none does.

**Before:** the top level followed the same rule as the lines below a line, so the
example was an error. A list had to be given a name and put below it.

**Why:** a file can hold a list as it is, between other things, without a name made
up for it. An empty file is a file with no blocks; it no longer has to be called an
empty run of named lines or an empty list.

**Considered instead:** the same freedom below a line. It was left out; only the
top level was asked for.

## A multi-line value is written one way, by splitting `""`

2026-12-07

```
text: "
	line 1
	line 2
	"
```

A value over several lines is written only this way: a `"` opens it, and a `"` on
a line of its own closes it.

**Considered instead:** more ways to write it, such as `|` and `''`. The `"` form
takes at least three lines, a `"` in the text has to be written `\"` on every line,
and people come with different ways of writing a string that they would like to keep.

**Why not:** the ways to support would have no end: `''`, `` ``` `` and so on.
There are as many ways to write a string as there are languages and formats. And
each way that is added is one that somebody is made to write; being made to write
`|` is hard on the people who would not have chosen it.

Splitting `""` is simple, and it is the same rule as a quoted value on one line.
For now it is taken as good enough. This is not closed for good.

# The library

Choices about the parser library (its functions and its types), not about the format.
These are from 2026-12-03 unless a date is given. The sections from 2026-12-04 on are
implemented ([#36](https://github.com/Project-Starlivia/argentum/pull/36),
[#37](https://github.com/Project-Starlivia/argentum/pull/37)); the last section says what
that changed in the earlier ones.

## Two functions read a file: `parse` and `parse_document`

`parse(text)` returns the values. `parse_document(text)` returns a tree that also
keeps how the file was written, so that a program can change a file a person wrote
and write it back without losing the comments and the layout. `stringify()` writes
a tree as text. The names are those of yaml (JS).

**Why two:** of the libraries read, the ones with two ways in (yaml, toml and
toml_edit, tomllib and tomlkit, go-toml, HCL, hjson, Json.NET, SnakeYAML) keep the
comments out of the plain one. The ones whose single way in keeps the comments
(kdl-rs, @bgotink/kdl, tomlkit, comment-json, ConfigObj, strictyaml) have no plain one.

- The tree of `parse` has no comments.
- The tree of `parse_document` has the comments.
- A value is one of four kinds: a string, a number, a boolean, null.

## No function looks a node up by its name

The trees are read by matching on their own types. `find_first`, `find_all` and
`nodes` were weighed and left out.

**Why:** the same name can appear more than once, so "the node named x" is not one
node. It can be added when a use asks for it.

## A file with an error gives the first error and no tree

`parse` and `parse_document` raise the first error. Reporting every error, and
returning what could be read, is left to
[#15](https://github.com/Project-Starlivia/argentum/issues/15).

## A position is a range

A position says where something starts and where it ends (`Span`), not only its line.
yaml (JS), kdl-rs, toml_edit and jsonc-parser all hold a range. Which tree carries
positions is not settled.

## The document tree keeps the writing of a name and of a value apart

The text a name was written as, and the text a value was written as, are held in two
places, not in one type with the whitespace.

**Why:** kdl-rs, @bgotink/kdl, toml_edit and tomlkit all hold the two apart. A list
item may have no name, and then nothing about a name should be there. Changing a
value should drop only what was kept about the value: kdl-rs keeps the text of the
value with the whitespace, and its `set_value` leaves the old text to be written.

What is left for the node as a whole (the comments before it, the end of the line,
the whitespace after `-`, whether the children are on the line) stays with the node.

## What reading other tools showed

Read in their sources, to know what a document tree is for.

- A tree that keeps the writing is used by commands that add or remove an entry of a
  file a person keeps: `cargo add` and `cargo remove`, mise, `starship config`, rye,
  commitizen (toml_edit, tomlkit), `gh config` (go-yaml `Node`), ansible-lint (ruamel.yaml).
- Tools that only replace one value do not use such a tree. VS Code and Angular CLI
  find the place and replace that part of the text (jsonc-parser `modify`).
  Dependabot, Renovate and `pre-commit autoupdate` use regular expressions.
- LibCST and dst (Go) say why a plain syntax tree, or a tree with positions only, is
  not enough to add, remove or move things: commas and whitespace have to be kept by
  hand, and comments held by position end up on the wrong node.

## Where this is going: close to YAML and TOML

Argentum should be usable in place of YAML above all, and TOML: converters, and
functions as close to theirs as the data allows. A YAML file that uses what JSON has
(strings, numbers, booleans, null, maps, lists) can be written as Argentum. Anchors,
tags, several documents in a file, and keys that are not strings are left out.

Not settled: what to do with Argentum that YAML cannot hold (the same name twice,
a node with both a value and children, named nodes and lists side by side at the
top level).

## The first round is `parse`, `stringify` and one error

The first round of the library is `parse(text)`, `stringify()`, and one error, the
first one of the file. It goes as far as the rules that are new in the SPEC: typed
values and null, and inline nodes.

Not thought about for now: a syntax tree, the tree of `parse_document`, and a layer
below the parser that gives the pieces of a file one after another.

`parse_document` is not built now. That its tree has the comments is not changed;
whether the tree is needed is judged again when the language server
([#28](https://github.com/Project-Starlivia/argentum/issues/28)) is taken up.

The names stay `parse` and `stringify`. Names with `to_` and `from_` are left free
for conversions: to and from a type, and to and from another format such as YAML.

## One package, split by the start of the file name

The library has four parts: `types`, `lex`, `parser`, `writer`. They are files of one
package (`src`), told apart by the start of the file name: `types.mbt`, `lex_*.mbt`,
`parser*.mbt`, `writer*.mbt`. They are not packages of their own.

**Why:** the libraries for a data format in MoonBit that were read (`json` of core,
yaml.mbt, bobzhang/yaml, xml-mbt, mizchi/markdown.mbt) have one package for the
library itself and split it by the start of the file name. Only toml-parser splits
it into packages. Core calls what makes a structure from a string `parse` and
`parser`, and the rules about characters `lex`.

## What a character is, is asked in `lex`

The rules about characters are in `lex`, and the parser and the writer call the same
functions. Whether a string can be written as it is (`is_plain`, `is_read_as_line`,
`is_plain_item`, today in `write_value.mbt`) is asked there too.

## One repository

The grammars (TextMate, tree-sitter), the editor extensions (VS Code, Zed) and the
playground are kept in this repository, with the SPEC and the parser. The MoonBit
module stays at the root: `moon.mod` at the root, the sources in `src/`.

## The tree of `parse`

2026-12-04

`parse` returns a `Document`. The notation is not MoonBit as it will be written.

```
type Document = Array[RootObject]

enum RootObject:
  Object(Object)
  ListObject(ListObject)

enum Object:
  Value(name: String, value: Value, children: Nested?)   // name: a   name: [a]   name!
  Nested(name: String, value: Nested)                    // written below `name:`

enum ListObject:
  Object(Object)                                         // - name: a
  ValueObject { value: Value, children: Nested? }        // - a

enum Nested:                                             // the lines written below
  List(Array[ListObject])
  Objects(Array[Object])

enum Value:                                              // what is written on the same line
  Raw(RawValue)
  Inline(Inline)

enum Inline:
  List(Array[Value])                                     // [a, b]
  Object(Array[InlinePair])                              // {x: 1, y: 2}

struct InlinePair:
  name: String
  value: Value

enum RawValue:
  String(String)
  Boolean(Bool)
  Number(…)        // what it holds is not settled
  Null
```

The tree has no line numbers.

`Document` is the name of the tree of `parse`. The tree with the comments gets
another name when it is taken up.

The names: `Nested` is from NestedText, which tells "nested" from "inline".
`Object::Value` is from toml_edit, `Item::Value(Value)`.

## What is on the line is a value

2026-12-04

- What is written on the same line is a value. `[…]` and `{…}` are values too, not
  children.
- What is written below `name:` is a value too (`Object::Nested`). It cannot have
  children then.
- Only a node with a value on its line can have children. Lines can be written below
  `name: value`, and below `name: [a]` and `name: {a: 1}` as well. The error
  `child-of-list` goes away.
- `name: null` with lines below it, and `name:` with lines below it, are two
  different things.
- `name!` and `name: null` are the same thing, written in two ways. Which one the
  writer writes is not settled.
- `pos: {x: 1, y: 2}`, and `pos:` with `x: 1` and `y: 2` below it, are the same as
  values, written in two ways, but two shapes in the tree (`Inline::Object` and
  `Nested::Objects`). The writer writes what the tree says.

The SPEC does not say this yet.

## A sequence is a plain `Array`

2026-12-04

A sequence is held as a plain `Array`. An empty one (`Nested::List([])` and the like,
as a `value` or as `children`) given to `stringify` is a `WriteError`.

**Considered instead:** a type that holds the first one and the rest, so that an
empty sequence cannot be built.

**Why not:** in MoonBit, core, moonyacc and moonbitlang/parser all hold a plain list
and check when reading.

## The shape of the data does not follow JSON or YAML

2026-12-04

A node can have both a value and children, and the same name can appear more than
once. That is the side of KDL, SDLang and XML.

A conversion to JSON or YAML
([#24](https://github.com/Project-Starlivia/argentum/issues/24)) cannot move the
data as it is; it has to choose rules. The other way, JSON or YAML written as
Argentum, goes through as it is.

## A number is a `Double`, or its text when a `Double` cannot hold it

2026-12-04

```
pub enum Number {      // read-only outside the package
  Double(Double)
  Text(String)
}
```

- The tree holds values, not how they were written. `1`, `1.0` and `1e0` are the same
  `Double(1)`. To keep a spelling, quote it: it is a string then.
- Integers and fractions are not told apart: the SPEC has one kind of number.
- A number is a `Double` when a `Double` holds it: when the `Double`, written back, is
  the same number. `0.1` is held. `9007199254740993`, `0.1000000000000000000001` and
  `1e400` are not, and keep their text.
- A `Number` is made only by `Number::parse` and `Number::from_double`. They refuse NaN,
  the infinities, and a text that is not a number, and they never give `Text` for a
  number a `Double` holds.

**Considered instead:**

- A `Double` together with its text (`Number(Double, repr~ : String?)`), as the core
  `json` package has. Both can then disagree
  ([moonbitlang/core#4643](https://github.com/moonbitlang/core/issues/4643)), and `==`
  has to choose which one it compares
  ([#2650](https://github.com/moonbitlang/core/issues/2650)).
- `BigInt` for large integers. It holds only one of the three kinds of number a
  `Double` cannot hold; the other two (many digits after the point, an exponent out of
  range) still need the text.
- An integer type beside `Double`, as the YAML and TOML libraries have. `1` and `1.0`
  would be two values, which the SPEC does not say.

**What others do:** serde_json has a `Number` made only through functions
(`from_f64` gives `None` for NaN) and holds the text under `arbitrary_precision`; Go has
`json.Number`, a string; simdjson gives a big integer as its text.

## One name for each thing

2026-12-04

The words of the tree are the words of the SPEC, the READMEs, the parser, the error
codes, and the cases.

| Thing | Word | Was |
|---|---|---|
| a file's text | document | file |
| a line with a name | object | node, named node |
| a line after `- ` | list object | list item |
| a value without a name after `- ` | value object | |
| `[…]` | inline list | value list |
| `{…}` | inline objects | inline nodes |
| one `x: 1` inside `{…}` | pair | item |
| lines one tab deeper | nested list, nested objects | children, block |
| a string, number, boolean, or null | raw value | |

- The types come first: where the SPEC and a type had two words, the type's word won.
- `Inline::Object` became `Inline::Objects`, so that `Object` is always one name with
  one value, and the group is `Objects` both inline and nested.
- "children" stays for the lines nested in a line that has its value on the line.
- "below" stays in messages and comments: it says where, and is not a name.

## An error is named where it is found, and described in one place

2026-12-04

The reader names an error and its place: `fail(NoSpaceAfterColon, line, from, to)`.
The code, the message and the help of every error are in one function,
`ErrorKind::describe`. A code of the SPEC has one kind or several.

`ErrorKind` is private. What is public, `Diagnostic` with its code, span, message and
help, did not change.

**Considered instead:** writing the message and the help where the error is found, as
before, and as kdl-rs and toml_parser do with a builder. The same message was written
up to four times, and the reading was hard to see between them.

**What others do:** ruff has `ParseErrorType` and one `Display` for all the messages;
the core `json` package has `ParseError` with a `Show`.

## The errors are listed by the letters of their codes

2026-12-04

The table of the SPEC, `ErrorCode`, the kinds, and the tests of how an error is shown
follow one order: by code, and by the name of the kind under a code. A shown error in
the tests is under a comment with the name of its kind.

**Considered instead:** the order of the sections of the SPEC. Several codes cover
rules of more than one section (`not-an-object`, `unclosed-quote`, `too-nested`), so no
order of codes follows the sections.

**What others do:** the HTML specification lists its named parse errors by letters,
and keeps kinds together by how it names them (`eof-in-comment`, `eof-in-tag`).
pycodestyle orders by what is checked, from the indentation inwards.

**Left for [#4](https://github.com/Project-Starlivia/argentum/issues/4):** the names of
the codes do not start alike for errors of one kind, except `inline-…`. Two codes each
cover two rules: `too-nested` (tabs, and brackets) and `after-bang` (text on the line,
and lines nested).

## The lex files are named after what they read

2026-12-04

`lex_*.mbt` has one file for each thing read: a line, an object, a list object, a pair,
a value, quotes, a plain value, a number, brackets, and characters. They tell things
apart, find where they end, and report what is wrong with them. The parser and the
writer put these together and hold the tree.

Three errors stay in the parser, because they are known only after the nested lines
are read: nothing nested in `name:`, two kinds of nested lines, and a line nested in
`name!`.

This follows the core `json` package (`lex_number`, `lex_string`, `lex_misc`, and
`parse`).

## How a value is told apart, on a line and inside brackets

2026-12-04

One type, `ValueForm`, says whether a value is quoted, in brackets, or plain, and where
it ends. Two functions give it:

- On a line, by the first and the last character together. The value goes to the end
  of the line, so all of it is known first. `say: "yes" he said` is plain.
- Inside brackets, by the first character, and then the end is found. A `,` or a
  closing bracket can be inside quotes, so the value cannot be cut out first.
  `["yes" he said]` is an error.

The same holds for a quoted name: `: ` can be inside its quotes, so the first `"`
decides.

**Considered instead:** one function for both, with the place given to it, as the
YAML parsers do (`flow_level`). There the two differ by a few lines; here they differ
in how the end is found, so one function would be two functions in one body.

## Only the first `- ` of a line makes a list object

2026-12-04

`- - a` has the value `- a`, and `- -` the value `-`. What follows the first `- ` is
read once, as an object or a value. This is how a name already works:
`hello : : x` has the name `hello` and the value `: x`.

**Considered instead:** an error, `list-object-in-list-object`, as before. YAML reads
`- - a` as a list in a list; Argentum does not, and the error was there to say so.

**Why not:** the first mark of a line is read and the rest is text, everywhere else in
the format. One place that reads a second mark, only to refuse it, is a rule more.

## Whitespace around `:` and before `!`

2026-12-04

| Place | Rule |
|---|---|
| before `:` | ignored |
| after `:` | one or more, spaces or tabs; all of it is left out of the value |
| before `!` | ignored |
| end of a line | ignored |

- More than one space after `:` has one use: writing values in a column. The writer
  writes one space.
- Whitespace before `!` was forbidden for a while and then allowed again. Forbidden,
  `closed !` is an error and `- Bravo !` a value; allowed, both are a name with the
  value null. It stays allowed so that whitespace is treated one way before both
  marks.

## What the MoonBit guides changed, and what they did not

2026-12-04

The official guides (`moonbitlang/skills`: `moonbit-agent-guide`,
`moonbit-refactoring`) were read and the code was gone over with them.

Followed:

- A character is asked about with a pattern: `c is ('0'..='9')`.
- A loop that only moves a position is a `for` that carries the position and goes on
  or stops in its body, as `lex_skip_whitespace` of the core `json` package does.
- Types that nothing outside has to make are `pub`, not `pub(all)`.
- Public functions have an example in their comment that runs as a test.
- A page made from other files is made by a `.mbtx` script (`tests/list_cases.mbtx`),
  not by a snapshot of a test.

Not followed:

- Filling the expected value of a test with `moon test --update`. An expected value is
  written by hand, so that it does not come from the parser it checks.

## What these changed in the sections above

2026-12-04

- "node" is "object" everywhere, and a "list item" is a "list object".
- `Inline::Object` is `Inline::Objects`.
- The SPEC says now what "What is on the line is a value" says.
- The data model of the SPEC has no line number.
- `name!` with nothing nested is what the writer writes for the value null;
  `name: null` is written when lines are nested in it.
- The first round is done: `parse`, `stringify`, and the first error.

## No tree with comments, and no list of every error

2026-12-04

`parse` is the only function that reads a file. It gives a tree without comments, or
the first error.

This takes back two earlier sections: "Two functions read a file: `parse` and
`parse_document`", and the plan to report every error of a file. Neither is needed for
what is built now, the grammars, the editor extensions and the playground.
[#15](https://github.com/Project-Starlivia/argentum/issues/15) and
[#22](https://github.com/Project-Starlivia/argentum/issues/22) are closed as not
planned. They can be opened again if the language server
([#28](https://github.com/Project-Starlivia/argentum/issues/28)) or a formatter needs
them.

## What cannot be written directly

2026-12-04

Control characters other than tab and line breaks (U+0000 to U+001F, U+007F to
U+009F), a CR without LF, U+FEFF anywhere but as the first character, and U+FFFE and
U+FFFF. They are written as `\u{…}` inside quotes, and the writer writes them so.

This is what YAML does not let be written, with two more: U+0085, which YAML lets be
written because YAML 1.1 had it as a line break, and U+FEFF after the first character,
which cannot be seen and cannot be told from a byte order mark.

**Considered instead:** every character that cannot be seen, by its Unicode category
(`Char::is_printable` of MoonBit core). The category of format characters holds
characters text needs: U+200D joins emoji, U+200C is in Persian spelling, and some of
the Arabic number signs in it can be seen. Private-use characters, which icon fonts
use, would be refused too.

**Left open:** the eleven characters that change the direction of text, which KDL v2
and the Rust compiler refuse
([#39](https://github.com/Project-Starlivia/argentum/issues/39)).

## The codes of the errors start with what they are about

2026-12-04

`indent-…` for the tabs of a line, `inline-…` for what is in brackets, `nested-…` for
the lines nested in a line, `quote-…` for quotes. Listed by letters, errors about one
thing are together.

`too-nested` and `after-bang` covered two rules each and are split: `indent-limit` and
`inline-limit`, `after-bang` and `nested-after-bang`.

Five codes about what a line is do not start alike yet
([#40](https://github.com/Project-Starlivia/argentum/issues/40)).

## One tree: an object has a name or none, a value, and children

2026-12-04

```
type Document = Array[Object]

struct Object:
  name: String?              // None for `- value`
  value: Value
  children: Array[Object]?   // the lines nested in a line that has its value on it

enum Value:
  String(String)
  Boolean(Bool)
  Number(Number)
  Null
  Objects(Array[Object])     // [a, b], {x: 1}, or the lines nested in `name:`
```

This replaces the tree of "The tree of `parse`". The tree holds what is written, not
how:

- `[…]`, `{…}` and the lines nested in `name:` are the same `Objects`.
- The `- ` before a name changes nothing: `- name: a` is the same object as `name: a`.
- An object with a name and one without can follow each other at any depth. The error
  `nested-mixed` is gone.

**Why:** the tree before had a type for every way of writing (`RootObject`,
`ListObject`, `Nested`, `Inline`, `InlinePair`). Reading it meant matching on how a
value was written before getting to the value, and the types of the top of a document and
of the lines below it were not the same. With one `Object`, the same code reads every
depth.

**What is lost:** the type no longer says that a list holds only list objects. There
is no "array" in the data model: a sequence is objects, some of them without a name.

**Considered instead:** keeping whether an object was written after `- ` as a field.
Nothing reads it, and the tree is simpler without it.

## Nothing converts to JSON or YAML

2026-12-04

"The shape of the data does not follow JSON or YAML" above left a conversion open,
with rules to choose. It is not made. A strict subset that does convert would be
another format, with another name, and is not part of this one: the two are not mixed.

The export to JSON ([#55](https://github.com/Project-Starlivia/argentum/issues/55)) was
closed for this.

## What is inside brackets

2026-12-04

- Inside `[…]`, each element is read as what follows `- `: `[color: blue]` holds the
  object `color`, and `[stop!]` the object `stop` with the value null.
- Inside `{…}`, each element is an object with a name. `{a, b}` and `{- a}` are errors.
- `[x: 1]` and `{x: 1}` are the same tree. The writer writes `[…]` when one of the
  objects has no name, and `{…}` when all have one.

**Considered instead:** making `[…]` and `{…}` mean the same in every case. `{a, b}`
would then be allowed, and the two brackets would say nothing. Kept apart, `{` says
"all of these have names".

## Brackets over lines

2026-12-04

A value that is only `[` or only `{` opens brackets. The lines one tab deeper are in
them, up to a line that deep with only `]` or `}`. After it, the lines one tab deeper
than the opener are its children.

```
name: {
	obj: ect
	}
	child: 1
```

**Why:** an object can have objects as its value and children too, and on lines that
could not be written: the lines nested in `name:` are the value, so there was no place
for the children. A multi-line string already works this way, with `"`.

`name: {` is no longer the string `{`; write `"{"`.

## An object has no attributes on its line

2026-12-04

KDL and XML let a line carry several values and named attributes. Argentum keeps one
value on a line. This is a weakness that is kept, as what sets the format apart.

## How the writer chooses

2026-12-04

- An object without a name is written after `- `, one with a name without it.
- Objects as a value are written in brackets on one line when the line is at most 80
  long, and when it has to be: when there are none, or past the depth a line can have.
- Otherwise they are nested lines below `name:`, when the object has a name and no
  children; and brackets over lines when it has none or has children.

The tree does not keep how a value was written, so the writer chooses again each time.

## `children` is an `Array` or nothing

2026-12-04

`children : Array[Object]?`, with `None` when there are none.

**Considered instead:** a plain `Array`, empty when there are none. A loop over the
children then needs no match, and "children with nothing in them" could not be made.
Measured on native, reading was 5% to 20% slower: nearly every object has no children,
and each would hold an empty array.

## No functions to look into the tree

2026-12-05

The tree is read with `match` and `is`, and with the functions an `Array` has
(`find_first`, `filter`). There is no `get`, no `[]`, no `as_string`, no `children()`.

**Why:** the json, toml and yaml libraries of MoonBit all work so. The `as_*`
functions of the core `json` package are deprecated, each with the `is` to write
instead. Those libraries hold a `Map`, which brings `get` with it; Argentum holds an
`Array`, because a name can appear more than once, but `find_first` does the same in
one line.

**Weighed and left out:**

- `document["server"]["port"]`, which gives an empty object for what is missing, as
  serde_json does. MoonBit has no `?` of Rust, so this is the only form that reads deep
  in one line. No use asked for it yet.
- `Object::children()`, empty when there are none. It was added and removed the same
  day: it is `object.children.unwrap_or([])`.
- A function that gives every object at every depth, as roxmltree has.
- Filling a type of the user (`req("name")`, as Kaida-Amethyst/toml.mbt has). A library
  cannot add a `derive` in MoonBit, so each type is written by hand. Left until a use
  asks for it.

## `Value` has one level

2026-12-04

`String(text)`, not `Raw(String(text))`. `RawValue` is removed.

**Why:** `RawValue` was from the tree that kept where a value was written. Nothing
took it on its own but one function of the writer. The json, toml and yaml libraries
of MoonBit all have one level. Reading on native became about 10% faster.

## Two functions make an object

2026-12-05

`Object::named(name, value, children?)` and `Object::unnamed(value, children?)`.

**Why:** made by hand, every object needs `children: None`. These are the only
functions on the types of the tree.

## Whether a text is well formed is not looked at

2026-12-05

Half of a surrogate pair is kept by `parse` where it is, and written by `stringify` as
it is. Before, both refused it.

**Why:** the SPEC has no rule on it. A file is UTF-8, which cannot hold one, so such a
string comes from whoever turned the bytes into text, and that is where it is looked
for. The json, toml and yaml parsers of MoonBit take such a string as it is. An escape
that is not a Unicode scalar value (`"\u{D800}"`) is still an error: that is written in
the file.

This changes "What cannot be written directly" above, which had it with the control
characters.

## `inf`, `-inf` and `nan` are numbers

2026-12-05

Written exactly so. `Inf`, `+inf`, `-nan`, `NaN` and `Infinity` are strings.

**Why:** a `Double` holds them, and the format had no way to write them, so a tree
made by hand could hold a number that no file can. TOML and YAML have them; JSON does
not, and its libraries each do something else with them (a string, `null`, an error).

**Considered instead:** `.inf` and `.nan`, as YAML has, or `Infinity` and `NaN`, as
JSON5 has. They would not be met by accident. `inf` and `nan` were chosen as the
shortest, next to `true`, `false` and `null`.

**What it costs:** a plain `inf` or `nan` was a string before. And a tree with `nan`
is not equal to itself, as a `Double` is not.

## A `Number` can be made by hand

2026-12-05

`Number` is `pub(all)`: `Number(Double(8080))`. `Number::from_double` is removed.

This changes "A number is a `Double`, or its text when a `Double` cannot hold it"
above, where a `Number` was made only by two functions.

**Why:** with `inf` and `nan`, every `Double` can be written, so nothing is left to
guard there. The other libraries of MoonBit hold the number types of the language
openly.

A `Text` is the text of a number a `Double` does not hold, as `Number::parse` gives
it. `stringify` refuses any other: one that is not the text of a number would be read
back as a string, and one a `Double` holds would be read back as that `Double`. So what
`stringify` writes is read back as the same tree.

**Considered instead:**

- `Number(Double)` and a second constructor of `Value` for the text. `Number(8080)`
  could then be written, but a reader has two constructors to look at for one kind of
  value.
- Functions that make a `Value` (`Value::number(8080)`), as the core `json` package
  has. An integer could be taken without a check, but there would be two ways to write
  every other value.

## In TypeScript a number is a `number`, with what was written beside it

2026-12-05

```ts
type AgValue = string | boolean | number | null | AgObject[];

{ name: "port", value: 8080 }
{ name: "id", value: 9007199254740992, exact: "9007199254740993" }
```

`value` is always a `number` of JavaScript. For a number it does not hold, `value` is
the nearest one and the object has the text in `exact`. `AgNumber` is removed.

`stringify` writes `exact` when it is the text of a number and `value` is the nearest
`number` to it, and `value` otherwise. So a file that is read and written keeps its
numbers, and an `exact` left behind after `object.value = 5` is not looked at.

This is the one place where the TypeScript tree is not the MoonBit one. "A number is a
`Double`, or its text when a `Double` cannot hold it" turned this shape down for
MoonBit, and still holds there.

**Why:** to read a number as a number. Nearly every library of JavaScript gives a
`number` and rounds (`JSON.parse`, kdljs, jsonc-parser, momoa, the floats of smol-toml).
The two reasons against a value with its text weigh less here: there is no `==` on a
tree in TypeScript, so nothing has to choose which one to compare, and when the two
disagree `value` is taken, as yaml does with its `source`.

**Considered instead:**

- `number | { number: "…" }`, as the MoonBit `Number` is. `value` is then an object
  now and then, and what reads a number has to say what it does with it.
- Every number wrapped, `{ type: "double", value: 8080 }`, or the `AgNumber` class
  that was there, as lossless-json has. A plain number takes two steps to read.
- Rounding, with nothing beside it. A file read and written would change.
- `bigint`. As in MoonBit, it holds one of the three kinds of number only.

**What others do:** yaml (`source`), @bgotink/kdl (`representation`) and
toml-eslint-parser (`number`) hold a `number` with its text beside it, on every value:
they keep how a thing was written, which Argentum does not. No tree of data that was
looked at holds the text only where it is needed.

**Not settled:** the name `exact`, and whether it stays. It is one piece of how a file
was written, in a tree that keeps nothing else of it: the quotes of a string are not
kept either. Whether a tree that keeps the writing is made, and whether `exact` moves
there, is [#85](https://github.com/Project-Starlivia/argentum/issues/85).

## A tree crosses to JavaScript as values, not as JSON text

2026-12-05

The MoonBit side of the TypeScript package makes the objects of JavaScript itself,
through `extern "js"` functions (`js/moonbit/js_value.mbt`), in the shape the package
gives: `{ name, value, exact, children }`. `stringify` reads the same values back.
Before, a tree was written as JSON text on one side and read on the other, both ways.

**Why:** on the cases of `tests/valid` joined (78,000 characters), `parse` went from
15.8 ms to 3.1 ms and `stringify` from 13.7 ms to 2.7 ms, and the built file from 503 KB
to 352 KB, without the JSON package. An infinity and NaN cross as they are, so nothing
in TypeScript knows how a number is spelled. mizchi/markdown.mbt builds its tree the
same way.

**Weighed and left out:** a second way in built for wasm-gc, as mizchi/markdown.mbt has
(`./wasm`). It was built and measured: the same tree and the same text, 10% to 20%
faster, 94 KB against 352 KB (47 KB against 57 KB with gzip). It needs Wasm GC and JS
String Builtins where it runs, and two ways in to test and to publish. It is one line
for each `extern "js"` function and a few in `moon.pkg`, so it can be added when a use
asks for it.

## In TypeScript a failure is a result, and an error is data

2026-12-05

```ts
type AgResult<T, E> = { ok: true; value: T } | { ok: false; error: E };

function parse(text: string): AgResult<AgDocument, AgDiagnostic>;
function stringify(document: AgDocument): AgResult<string, AgWriteError>;
function renderError(error: AgDiagnostic, text: string, options?: { path?: string }): string;

const r = parse(text);
if (r.ok) use(r.value);
else console.error(renderError(r.error, text, { path: "shop.ag" }));
```

`parse` and `stringify` do not throw for a text that is not read or a tree that is not
written. `AgDiagnostic` has what the MoonBit `Diagnostic` has, `{ code, span, message,
help }`, and `line`. `AgWriteError` is `{ message }`. Neither is an `Error`. The classes
`AgParseError` and `AgWriteError`, `error.render()`, and `error.start` and `error.end`
are removed.

MoonBit keeps `raise`. A `raise` is in the type and has to be handled, and `try?` makes
a `Result` of it, so it already gives what a result gives in TypeScript, where what is
thrown has no type. A MoonBit function that raises, exported to JavaScript, returns a
`Result` and does not throw.

- **One type for both results**, with `value`, and not `document` and `text` in two
  types.
- **An error is data.** The MoonBit `ParseError` only wraps a `Diagnostic`, so there is
  no wrapper in TypeScript. A value named `…Error` that is not an `Error` was weighed
  against this, and so the type has the name of the MoonBit one that holds the fields.
  The function stays `renderError`: it is what is in `r.error`.
- **`span`**, as MoonBit, and not `start` and `end` on the error.
- **No `toString()`.** One line is `message`.
- **`renderError` is a function, and takes the text.** The error keeps no text and
  nothing hidden, so one that was kept as JSON or sent to another thread is shown the
  same. The path is in an object, as the MoonBit `path~` is named.
- **What is not a tree is a `TypeError`**, as before: with the types kept it does not
  happen, and `AgWriteError` stays what the MoonBit `WriteError` is. What is not an
  error, given to `renderError`, is a `TypeError` too.

To show an error, the MoonBit side of the package reads the value of JavaScript back
into a `Diagnostic` and calls `Diagnostic::render`, as `stringify` reads a tree back. So
`Diagnostic`, `Span`, `Position` and `ErrorCode` are now `pub(all)`, as `Object` is: an
error can be made by hand in MoonBit too, to show one that was kept as data. The
showing is written once.

**Considered instead:**

- Throwing, as before, or `parse` beside a `tryParse`. Every `catch` has to ask what was
  caught, and two functions do one thing.
- An error that extends `Error`, in a result, as zod has. It can be thrown as it is, and
  takes a stack each time one is made.
- `error.render(path)`, with the text kept in the error. Three ways to get the
  `Diagnostic` back were weighed: reading the text again, keeping the MoonBit value
  beside the error (it was tried, and works), and writing the showing a second time, in
  TypeScript or in the MoonBit side of the package.
- Keeping only the line the error is on, as esbuild has (`lineText`).

**What others do:**

- A result: zod `{ success, data | error }`, valibot `{ success, output | issues }`,
  Standard Schema `{ value } | { issues }`, neverthrow a class with `isOk()`. There is
  no one shape, and none in the language. shina1024/jqx, in MoonBit, gives
  `{ ok, value | error }`.
- Returning the errors and not throwing: yaml (`parseDocument`), jsonc-parser, kdljs,
  all three to return more than one. Throwing only: `JSON.parse`, parse-json, js-yaml,
  smol-toml.
- An error as data: oxc, esbuild, biome, valibot, and mizchi/ts-mbt in MoonBit. As an
  `Error`: zod, yaml, smol-toml. No package made from MoonBit that was looked at has
  its own class of `Error`.
- A range under one name: ESTree `loc`, unist `position`, the Language Server Protocol
  `range`, peggy `location`, all `{ start, end }`. postcss has `line`, `column`,
  `endLine`, `endColumn` on the error.
- Showing by a function that is given the text: biome
  `printDiagnostics(diagnostics, { filePath, fileSource })`, peggy
  `format([{ source, text }])`. Kept in the error: esbuild the line, oxc and smol-toml
  the shown text, postcss and parse-json the whole text. Only zod and arktype have a
  `toString`.

**Left for [#15](https://github.com/Project-Starlivia/argentum/issues/15):** every
error and what could be read. `error` holds one error.

## What these changed in the sections above

2026-12-05

- "The tree of `parse`", "What is on the line is a value" and "A sequence is a plain
  `Array`" describe the tree before "One tree".
- "A list item can have children", "A line with a name can be an item" and "At the top
  level, lines with a name and lists can follow each other" still hold; they are now
  one rule, at every depth. One thing in the second does not: `- - a` is not an
  error, since "Only the first `- ` of a line makes a list object".
- "The lex files are named after what they read" lists "two kinds of nested lines"
  among the errors that stay in the parser. That error, `nested-mixed`, is gone.
- "No function looks a node up by its name" still holds, with more that was weighed.
- The writer has three errors left that the types do not rule out: children that are
  empty, lines or brackets more than 128 deep, and a `Text` that `Number::parse` would
  not give.

## The words after the tree became one

2026-12-05

The tree became one shape, and the words were still those of the shape before. Every
word the code and the documents use was listed, and these were settled. The SPEC has
them as a table, "Words".

- **object** is every object of the tree. It was also the word for a line with a name,
  as against a list object. That one is now "an object with a name".
- **An object without a name** is said so, as `Object::unnamed` says it. "value object"
  is not used.
- **What is inside `{…}`** is objects, each with a name. "pair" is not used.
- **"raw value" is not used.** The kinds are named: a string, a number, a boolean, null.
  The section of the SPEC is "Types", as in the README.
- **A run of objects is "objects"**, as `Value::Objects`. "sequence" is not used, and
  "list" is not a word for it.
- **nested**, not "below", for the lines one tab deeper, in the messages of the errors
  too. This changes "One name for each thing" above, where "below" stayed in the
  messages and the comments.
- **file, text, document** are three things: a file is bytes, its text is characters in
  lines, and the document is what the text says, its objects. `parse` takes a text.
  "source" and "input" are not used for it.

**Kept:**

- **list object**, for an object written after `- `. The code `empty-list-object` has
  the word.
- **inline list, inline objects, brackets**, as the names of how a value is written.
- The names of the symbols in the names of functions and of cases (bang, dash, colon),
  which no reader of a document meets.
- The codes of the errors. A message can now say another word than its code does
  (`inline-empty` says "empty object in inline objects").

The names inside the code that have the old words (`PairName`, `lex_pair.mbt`) are not
changed here.
## The playground reads with the TypeScript package

2026-12-05

The playground calls `parse` of `js/`, as any other user of the package does, and
shows the tree as `parse` gives it, written as JavaScript: `{ name: "port", value: 8080 }`.
It had a MoonBit package of its own (`playground/moonbit/`) that gave the tree as JSON
text in another shape, with a `kind` on each value and a number as its text.

**Why:** two ways from MoonBit to JavaScript were two shapes of one tree to keep the
same. And the page showed a shape that no library gives.

Nothing in `js/` was changed for it.

## Indentation is counted in columns

2026-12-07

A line is indented with spaces or tabs. A line that is deeper than the place of the
object before it is nested in it, by one column or more. The lines nested in an object are
at one column: the column of the first of them. A shallower line follows the object it is
nested in that has its column as its place; if none has it, the line is an error
(`indent-unmatched`). There is no unit, and no line is "too deep".

**Why:** a writer should be free in how a file is indented, and people who come from
YAML write spaces. And with columns the place of a word is where it is written, so what
is seen and what is read cannot differ.

**Considered instead:** levels of one unit for a file, set by the first indented line,
as Haml does. Every shifted line is then an error.

**Why not:** `- ` is two characters and a level may be four. The word after `- ` then
has one place by the rule and another on the screen, and the fix was to demand
`-   name`. The unit also needed rules of its own: which line sets it, what a multi-line
value before it does, what the first `-` does.

**What is given up:** a line one column too deep, right after a line that can have
children, is read as its child without an error. It was so with one tab too many. YAML
refuses it after `b: 2` only because a YAML value cannot have children.

The first object of a text may be indented; its column is the column of the text.

What others do, read in their sources and specifications on 2026-12-05 and 2026-12-07:

- Depth by columns: YAML 1.2.2; Python; Scala 3 ("Indentation widths are the
  indentation prefixes themselves, ordered by the string prefix relation").
- One unit for a file: Haml, Pug, Stylus, Sass, CoffeeScript, GDScript, LiveScript.
  Genie declares it (`[indent=4]`). None of them writes content on the line of a `- `.
- Shifted lines, tried with the YAML parser of Bun 1.3.14: `b: 2` then ` c: 3` is an
  error; `b:` then ` c: 3` is `{b: {c: 3}}`; `- b` then ` - c` is the string `b - c`.

## A tab is two columns

2026-12-07

In indentation a space is one column, and a tab goes to the next column that is a
multiple of 2. Tabs and spaces may be mixed.

**Why:** a tab, two spaces and `- ` are then the same step, and two spaces is what the
writer gives. A file of tabs reads as it did.

**Considered instead:**

- No tabs, as YAML, Nim, F# and Lean 4. The files of before were tabs.
- One of tabs or spaces for a file, as Haml, Pug, Sass and GDScript.
- The whitespace compared as text, as Scala 3. `- name` has a place that no whitespace
  of tabs can name.
- The width of a tab taken from the first indentation of the file. No language that was
  looked at does this.
- Another fixed width: Python and Haskell 8, CommonMark 4.

**What is given up:** with tabs shown another width than 2, a text that mixes tabs and
spaces may look otherwise than it is read. A text of tabs only, or of spaces only, shows
its nesting rightly at any width.

## An object after `- ` is nested in the list object

2026-12-07

`- ` followed by an object is an object without a name. Its value is that object, which
has its place where it is written, and the lines that follow it at its place.

```
steps:
  - name: build
    run: make
```

`steps` holds one object without a name, with the value `name` and `run`. It is the
shape YAML reads, with the same lines.

This takes back "`- color: blue` is the same object as `color: blue`" of 2026-12-01. An
object with a name in a list is written without `- `. `[color: blue]` still holds the
object `color` itself, so that every tree can be written in brackets; in YAML it is
`[{color: blue}]`.

**Why:** a list of records is the most common shape of YAML, and it needed brackets:
`- {name: build, run: make}`, or two more lines for each record. The `- ` before a name
had no meaning; now it has one. No tree stops being writable.

**What it costs:** texts written before change. `- a: 1` with or without lines below it
changes its tree without an error; `- g:` with its value one level deeper than the `-`
becomes `nested-none`.

## `- - a` is a list in a list

2026-12-07

What follows `- ` may be another `- `, which has its place at its column as an object
has. `- - a` is `[[a]]`, and `- -` is an error, as a `-` with nothing after it is
anywhere. The strings are written `- "- a"` and `- "-"`.

This takes back "Only the first `- ` of a line makes a list object" of 2026-12-04.
Inside `[`, on one line and over lines, a `- ` stays text.

**Why:** the rule for `- name` gives it with no word added, and YAML reads it so. As a
string it differed from YAML without an error.

## A closing line may be at any column

2026-12-07

A multi-line value ends at the first line that is whitespace and then only `"`. Every
line of the value starts with the whitespace of that line, which is removed. Brackets
over lines end at a line with only `]` or `}`. Neither closing line has to be at a
given column, and the lines inside may be shallower than the line that opened them.
Inside brackets over lines, the objects outside are not looked at.

**Why:** the writer of a file is free. Nothing else can be either line, so its column
says nothing that is needed. Swift and C# remove the whitespace before the closing
quotes in the same way; YAML takes the first line, and needs `|2` for a value whose
first line starts with spaces.

**What is given up:** a multi-line value whose closing line is forgotten goes on to the
closing line of the next one, and the error comes on a later line. Before, a line with
too few tabs stopped it at once.

## `|` and `>` of YAML are left out

2026-12-07

- `|` is one line shorter than a multi-line value, and `"` and `\` need no escape in it. But
  its lines end where the indentation goes back, so nothing can be nested in the object
  after it. There would be two ways to write a multi-line value, one of them without
  children. A value that is only `|` stays the string `|`.
- `>` makes line breaks into spaces by three rules. The value is not what is seen.
- A line that is only `-` stays an error. `- name: value` writes the same tree.

## The writer gives two spaces

2026-12-07

`stringify` indents the lines nested in an object with two spaces more. An object without
a name whose value is objects, and that is not written in brackets on one line, is written as `- `
with its first object, and the others below it. Brackets over lines are kept for an
object that has both a value of objects and children, and inside `[` over lines.

**Why:** `- ` is two columns, so with two spaces every line starts at a multiple of 2.
Nim, Scala, MoonBit and Prettier use 2; Python, Rust, Kotlin and C# use 4.

## No word for the objects at one column

2026-12-07

SPEC.md had the word "block" for objects that follow each other at one column. It is
taken out. What it said is said with "place", "nested" and "follows": a line is compared
with the object of the line before it, and is nested in it, follows it, or follows one of
the objects it is nested in. An object after `- ` is nested in the list object. The node
of the tree-sitter grammar for such objects is `nested`.

**Why:** fewer words to keep. The others were already there, and "open" and "closed",
which said what a parser holds and not what a text is, go with it. In YAML "block" is a
style, the other one being "flow": a reader who comes from YAML reads another meaning.

**What is given up:** the rule for a shallower line is longer, and the objects of a text,
which are nested in nothing, are named by themselves.

**Not made one with "nested":** the lines in brackets over lines. They may be shallower
than the object that opened the brackets, and a nested line is deeper. They are "in the
brackets". For the limit of 128 they count as nested in that object.

What others do, read on 2026-12-07:

- YAML 1.2.2 and NestedText have no noun for it. YAML says it with parent and sibling
  nodes; NestedText with "the same indentation level" and "nested object".
- Python has none either: a stack of indentation levels, and the tokens INDENT and
  DEDENT.
- Scala 3 has one: "indentation region".

## Nothing gives a value as a string

2026-12-15

A value that was read as a number or as `true` is sometimes wanted as text: a `title`
that happens to be `1984`. A user of the TypeScript package wrote this for it:

```ts
const str = (value: AgValue | undefined): string =>
  Array.isArray(value) ? "" : String(value ?? "");
```

It is not added to the package, for now.

**Why:** what it does for a number and a boolean is `String(value)`. The rest is three
choices that no one answer fits: what `null` is, what a value that is not there is
(and whether `undefined` is taken at all), and what a value that is objects is. And it
does not give what was written: `1.10` is `"1.1"`, since the tree does not keep the
writing ([#85](https://github.com/Project-Starlivia/argentum/issues/85)). A number that
a `number` does not hold is read with `object.exact ?? String(object.value)`.

**What others do:** no reader of a format for JavaScript that was looked at has one:
yaml, js-yaml, smol-toml, @iarna/toml, kdljs, @bgotink/kdl, jsonc-parser, json5. The
nearest is `Scalar#toString()` of yaml, which is `String(this.value)`. `_.toString` of
lodash gives `""` for `null` and `undefined`, and joins an array.

In other languages many have one, most often beside a strict one. All of them give a
number and a boolean as text, and they do not agree on the rest:

| | strict | as a string | null | not there | objects, lists |
|---|---|---|---|---|---|
| Jackson 2 | `textValue()` | `asText()` | `"null"` | `""` | `""` |
| Jackson 3 | `stringValue()` | `asString()` | `""` | `""` | throws |
| SwiftyJSON | `.string` | `.stringValue` | `""` | `""` | `""` |
| gjson | | `String()` | `""` | `""` | the JSON text |
| viper | | `GetString` | `""` | `""` | `""` |
| config-rs | | `get_string` | an error | an error | an error |
| Typesafe Config | | `getString` | throws | throws | throws |

Jackson changed its answer between 2 and 3. serde_json, toml, serde_yaml and kdl-rs
(`as_str`), nlohmann/json and the `json` package of MoonBit have the strict one only.

The function above is the one of SwiftyJSON and of viper. With it, a value that is not
there, a null, an empty string and objects cannot be told apart.

This is not closed for good. It is looked at again when a use asks for it, with the
three choices answered.
