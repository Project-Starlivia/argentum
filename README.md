<p align="center"><img src="logo.svg" alt="Argentum" height="160"></p>

[日本語](README_JA.md)

# About

Argentum is a simple data format built to make structure easy to see.
The file extension is `.ag`.


## Sample

```
# Aequo animo audi.
titulus: Argentum me spectat
auctoritas!
notae: [argentum, argentum, fortasse argentum]

factum: Cochlearia ex argento fiunt.
        Meum non est argenteum,
        sed cochlear ipsum errat.
	fons: somnium

factum: Glans argentea non exstat.
	deinde: Quid ergo erat illud heri?
	deinde: "Noli eam \"glandem\" vocare"

agenda:
	- A luna veniam petere
	- Lac emere
```

## `{name}: {value}`

A name and a value, separated by `:` and a space.

### name

Starts with a lowercase letter, followed by lowercase letters, digits, or `-`.
Names do not have to be unique.

### value

Everything after `: ` up to the end of the line. Leading and trailing whitespace is removed. There are no types; a value is always a string.

- **Plain**: written as is. `#`, `\`, and a `"` or `[` in the middle are ordinary characters.
- **Quoted**: one line that starts with `"` and ends with `"`. Use it for leading or trailing whitespace, or an empty string.
  - **Escapes**: `\\`, `\"`, `\n`, `\t`, `\u{…}`

#### Multi-line value

```
text: line 1
      line 2
```

From the second line on, align with spaces to where the value starts. The content is not interpreted.

To quote a multi-line value, wrap it in lines that contain only `"`.

```
text: "
      \"line 1\"
      line 2
      "
```

##### Alignment

Value lines are aligned with spaces; children go one tab deeper. Value lines come first.

```
item: apple
      more of the value
        an indented line
```
↓
```
apple
more of the value
  an indented line
```

- A value line has the same tabs as its node, then spaces.
- The width to align to is the length of `name: `. For a list item it is 2, the length of `- `.
- Extra spaces are part of the value. Too few is an error.

#### list

```
tags:
	- red
	- blue
```

- A list is a run of `- value` lines. Items have no name.
- List items and `name: value` cannot be mixed among the same siblings.

##### value list

```
tags: [red, blue]
matrix: [[1, 2], [3, 4]]
```

- One line that starts with `[` and ends with `]`. Items are separated by `,`.
- Quote an item that contains `,`, `[`, or `]`.

## Indent

```
shop:
	open: 9:00
	item: apple
		count: 3
```

- Indentation is tabs. A line one tab deeper is a child.
- A node with children but no value is written `name:`. It must have children.

## `{name}!`

```
closed!
```

No value and no children. Use it as a flag.
A line that ends with `name:` and has no children is an error, treated as unfinished. When there is nothing, write `!`.

## `# {comment}`

```
# from a # at the start of the line to the end of the line
```

A comment cannot start in the middle of a line. In `name: value # x`, the `# x` is part of the value.

## Features

| Feature | Example |
|---|---|
| The same name can appear any number of times | `item: a`, then `item: b` on the next line |
| A node can have both a value and children | `count: 3` under `item: apple` |
| No types | the value of `count: 3` is the string `3` |
| A space is required after `:` | `name:value` is an error |
| Write `!` when there is nothing | ending with `title:` is an error; write `title!` |
| No comments in the middle of a line | in `name: value # x`, the `# x` is part of the value |
| Without quotes, symbols are written as is | `path: C:\Users`; quoting it as `"C:\Users"` is an error |
| Tabs for depth, spaces for value lines | a child indented with spaces is an error |
| A list and `name: value` cannot be mixed | `name: blue` next to `- red` is an error |

Details: [SPEC.md](SPEC.md).

<sub>Logo typeface: [ERUP-type](https://suzumi-bato.booth.pm/) by すずみばと書林</sub>
