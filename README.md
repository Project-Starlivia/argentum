<p align="center"><img src="logo.svg" alt="Argentum" height="160"></p>

[日本語](README_JA.md)

# About

Argentum is a simple data format built to make structure easy to see.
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
- **Quoted**: one line that starts with `"` and ends with `"`. Use it for leading or trailing whitespace, an empty string, or multiple lines.
  - **Escapes**: `\\`, `\"`, `\n`, `\t`, `\u{…}`

#### Types

```
materia: lignum
numerus: 1
argenteum: false
responsum: null
```

- A plain value is a string, except these: `true` and `false` are booleans, `null` is null, and a value in the form of a JSON number (`1`, `-1.5`, `1e3`) is a number.
- Nothing else is read as a type: `yes`, `NO`, `010`, and `1.2.3` are strings.
- A quoted value is always a string: `"true"`, `"1"`.

#### Multi-line value

```
factum: "
	Glans argentea non exstat.
	Noli eam \"glandem\" vocare.
	"
```

- Wrap the lines in lines that contain only `"`.
- The lines inside are one tab deeper than the line that opens them. Tabs and spaces after that tab are part of the value.
- It is quoted, so the escapes apply.
- Children come after the closing `"`.

#### list

```
testes:
	- luna
	- cochlear
	- felis: Nihil vidit
```

- A list is a run of lines that start with `- `.
- After `- ` comes a value, or an object: `name: value`, `name:`, or `name!`.
- Under one line, lines with `- ` and lines without it cannot be mixed.

##### inline list

```
notae: [argentum, argentum]
tabula: [[1, 2], [3, 4]]
```

- One line that starts with `[` and ends with `]`. Values are separated by `,`.
- Quote a value that contains `,`, `[`, `]`, `{`, or `}`.
- The same value as a list nested in `notae:`, one `- ` line each.

##### inline objects

```
luna: {plena: true, irata: true}
testes:
	- {nomen: felis, fides: 0}
```

- One line that starts with `{` and ends with `}`. Pairs are `name: value` or `name!`, separated by `,`.
- The same value as the objects nested in `luna:`, one on each line.
- Quote a value that contains `,`, `[`, `]`, `{`, or `}`.
- An inline list and inline objects are values: the line can have children below it.

## Indent

```
somnium:
	hora: 3:17
	testis: felis
		fides: 0
```

- Indentation is tabs. A line one tab deeper is nested in the line above it.
- Below `name: value`, the lines are its children.
- Below `name:`, the lines are its value. There must be some.

## `{name}!`

```
auctoritas!
```

The value null and no children: a short way to write `name: null`. Use it as a flag.
A line that ends with `name:` and has nothing below it is an error, treated as unfinished. When there is nothing, write `!`.

## `# {comment}`

```
# from a # at the start of the line to the end of the line
```

A comment cannot start in the middle of a line. In `name: value # x`, the `# x` is part of the value.

## Features

| Feature | Example |
|---|---|
| The same name can appear any number of times | `testis: luna`, then `testis: felis` on the next line |
| An object can have both a value and children | `fides: 0` under `testis: felis` |
| Only `true`, `false`, `null`, and numbers are not strings | `yes`, `NO`, `010`, and `1.2.3` are strings |
| Symbols are ordinary characters in a name | `runs-on: x`, `$ref: x`, `-x: 1` |
| A space is required after `:` | `name:value` is an error |
| Write `!` when there is nothing | ending with `titulus:` is an error; write `titulus!` |
| No comments in the middle of a line | in `name: value # x`, the `# x` is part of the value |
| Without quotes, symbols are written as is | `fons: C:\somnia`; quoting it as `"C:\somnia"` is an error |
| Indentation is tabs only | a line indented with spaces is an error |
| A multi-line value is always quoted | a line under `text: line 1` cannot continue the value |
| Under one line, lines with `- ` and lines without it cannot be mixed | `testis: felis` next to `- luna` under `testes:` is an error |

Details: [SPEC.md](SPEC.md).
