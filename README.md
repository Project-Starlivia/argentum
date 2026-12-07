<p align="center"><img src="logo.svg" alt="Argentum" height="160"></p>

[日本語](README_JA.md)

# About

Argentum is a simple structured data format that can be written without stumbling over syntax, and is easy for programs to use.
The file extension is `.ag`.

> [!WARNING]
> Argentum is in beta. Breaking changes may be made without notice.

## Sample

```
# Aequo animo audi.
titulus: Argentum me spectat
auctoritas!
notae: [argentum, argentum, [fortasse argentum]]
cochlear: {materia: lignum, numerus: 1, argenteum: false}

factum: "
  Cochlear meum non est argenteum,
  sed cochlear ipsum errat.
  "
  fons: C:\somnia\heri.ag
  hora: 3:17

factum: Glans argentea non exstat.
  deinde: Quid ergo erat illud heri?
    responsum: null
  deinde: "Noli eam \"glandem\" vocare"

testes:
  - luna: {plena: true, irata: true}
  - felis: Nihil vidit
    fides: 0
  # Noli quaerere cur.
  - cochlear!

agenda:
  - A luna veniam petere
  - Lac emere
  - cras:
      - Cochleari ignoscere
      - Glandem reddere
```

## `{name}: {value}`

A name and a value, separated by `:` and a space (a tab will do). Whitespace before the `:`, and more of it after, is ignored: `name  :  value`.

### name

Any characters without whitespace, symbols included: `title`, `Title`, `2024`, `名前`, `runs-on`, `$ref`.
A name with whitespace in it, or one that starts with `"`, `#`, `[`, or `{`, is quoted: `"a b": 1`. The escapes are those of a quoted value.
Names do not have to be unique. A name is always a string.

### value

Everything after `: ` up to the end of the line. Leading and trailing whitespace is removed.

- **Plain**: written as is. `#`, `\`, `*`, and a `"`, `[`, or `{` in the middle are ordinary characters.
- **Quoted**: starts with `"` and ends with `"`. Use it for leading or trailing whitespace, an empty string, or multiple lines.
  - **Escapes**: `\\`, `\"`, `\n`, `\t`, `\u{…}`

#### Types

```
host: example.com
port: 8080
debug: false
owner: null
```

- A plain value is a string, except these: `true` and `false` are booleans, `null` is null, and a value in the form of a JSON number (`1`, `-1.5`, `1e3`) is a number. So are `inf`, `-inf` and `nan`.
- Nothing else is read as a type: `yes`, `NO`, `010`, and `1.2.3` are strings.
- A quoted value is always a string: `"true"`, `"1"`.

#### Multi-line value

```
text: "
  line 1
  \"line 2\"
  "
```

- Wrap the lines in lines that contain only `"`.
- The lines inside start with the whitespace that the closing `"` line starts with. It is removed; what comes after it is part of the value.
- It is quoted, so the escapes apply.
- Children come after the closing `"`.

#### `- {value}`

```
tags:
  - red
  - blue
steps:
  - name: build
    run: make
  - name: test
```

- Write lines that start with `- `, one after another. Each is an object without a name.
- After `- ` comes a value.
- Or an object comes after it: `name: value`, `name:`, or `name!`. Then that object, and the lines below it that start
  where it starts, are the value. `steps` has two objects without a name; the first holds `name` and `run`.
- `- - a` is a list in a list.
- Lines with `- ` and lines without it can follow each other.

##### inline list

```
tags: [red, blue]
matrix: [[1, 2], [3, 4]]
```

- One line that starts with `[` and ends with `]`. Inside are values, `name: value` or `name!`, separated by `,`.
- Quote a value that contains `,`, `[`, `]`, `{`, or `}`.
- The same value as `- ` lines nested in `tags:`, one for each.
- Quote a value that looks like `name: value`: `["todo: buy milk"]`.

##### inline objects

```
pos: {x: 1, y: 2}
steps:
  - {name: build, run: make}
```

- One line that starts with `{` and ends with `}`. Inside are `name: value` or `name!`, separated by `,`.
- The same value as the objects nested in `pos:`, one on each line.
- Quote a value that contains `,`, `[`, `]`, `{`, or `}`.
- An inline list and inline objects are values: the line can have children nested in it.
- `- {name: build, run: make}` is the same as `- name: build` with `run: make` below `name`.
- A value that is only `[` or only `{` opens the brackets over several lines. Each line is what a `,`
  would separate, and a line of only `]` or `}` closes them.

## Nested

```
shop:
  open: 9:00
  item: apple
    count: 3
```

- Indentation is spaces or tabs. A line that starts deeper is nested in the line above it, and lines that start at the
  same column follow each other. How much deeper does not matter.
- Two spaces is what a writer gives. A tab counts as two columns.
- The lines nested in `name: value` are its children.
- The lines nested in `name:` are its value. There must be some.

## `{name}!`

```
closed!
```

The value null and no children: a short way to write `name: null`. Use it as a flag.
A line that ends with `name:` and has nothing nested in it is an error, treated as unfinished. When there is nothing, write `!`.

## `# {comment}`

```
# from a # at the start of the line to the end of the line
```

A comment cannot start in the middle of a line. In `name: value # x`, the `# x` is part of the value.

## Features

| Feature | Example |
|---|---|
| The same name can appear any number of times | `item: a`, then `item: b` on the next line |
| An object can have both a value and children | `count: 3` nested in `item: apple` |
| Only `true`, `false`, `null`, numbers, `inf`, `-inf`, and `nan` are not strings | `yes`, `NO`, `010`, `1.2.3`, and `NaN` are strings |
| Symbols are ordinary characters in a name | `runs-on: x`, `$ref: x`, `-x: 1` |
| A space or a tab is required after `:` | `name:value` is an error |
| Write `!` when there is nothing | ending with `title:` is an error; write `title!` |
| No comments in the middle of a line | in `name: value # x`, the `# x` is part of the value |
| Without quotes, symbols are written as is | `path: C:\Users`; quoting it as `"C:\Users"` is an error |
| Indentation is spaces or tabs: deeper is nested | a line at a column where no line above starts is an error |
| A multi-line value is always quoted | a line after `text: line 1` cannot continue the value |
| In `[…]`, `name: value` has a name | `[color: blue]` holds the object `color`; for the string, write `["color: blue"]` |
| `- name: value` is an object without a name | `- color: blue` is `[{color: blue}]`; for the object `color` itself, write `color: blue` |

Details: [SPEC.md](SPEC.md).

The library for MoonBit: [src/README.mbt.md](src/README.mbt.md).
