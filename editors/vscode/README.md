# Argentum for VS Code

Colors, comments, brackets, folding and indentation for Argentum (`.ag`) files in [VS Code](https://code.visualstudio.com/).

It has no code of its own, only a grammar and settings, so it also runs in VS Code for the Web.
It does not report errors: that is the work of the language server, which is not written yet.

## Installing it from this folder

It is not on the Marketplace yet.

```
npm install
npm run package                              # writes argentum-0.1.0.vsix
code --install-extension argentum-0.1.0.vsix
```

To try a change without installing it, open this folder in VS Code and run it with `F1`, `Debug: Start Debugging`, `VS Code Extension Development`.

## What it sets

- `.ag` files are the language `argentum`.
- `#` is the line comment, `[]` and `{}` are brackets, and `"` closes itself.
- Folding follows the indentation.
- The line after `name:`, and after a line that opens a value over lines (`name: "`, `name: [`, `name: {`, `- "`, …), is one step deeper.
- Indentation is written with two spaces, and a tab is shown two columns wide (`editor.insertSpaces` is `true` and `editor.tabSize` is `2` for `argentum`):
  it is what a writer gives, and a tab is two columns in Argentum.

## The grammar

`syntaxes/argentum.tmLanguage.json` is a TextMate grammar, written from [SPEC.md](../../SPEC.md). Besides VS Code, a TextMate grammar is what [Shiki](https://shiki.style/) and GitHub color a file with.

It is generated from `grammar.mjs`, where the patterns are built from named parts, and it is committed.

A TextMate grammar reads one line at a time with regular expressions. Each line is told by a pattern that looks at the whole line: what the line is, where its name ends, and how its value is written. The only things kept from one line to the next are an open multi-line quoted value, and `[` open over lines with the line of the list that is being read.

| What | Scope |
|---|---|
| a name, plain or quoted | `support.type.property-name.argentum` |
| a plain value read as a string | `string.unquoted.argentum` |
| a quoted value | `string.quoted.double.argentum` |
| a multi-line quoted value | `string.quoted.double.multi-line.argentum` |
| an escape | `constant.character.escape.argentum` |
| a number | `constant.numeric.argentum` |
| `true`, `false` | `constant.language.boolean.argentum` |
| `null` | `constant.language.null.argentum` |
| a comment | `comment.line.number-sign.argentum` |
| `:` | `punctuation.separator.key-value.argentum` |
| `!` of `name!` | `keyword.operator.null.argentum` |
| `- ` | `punctuation.definition.list-object.argentum` |
| `[` `]`, `{` `}` on one line | `punctuation.definition.inline-list.begin.argentum`, … |
| `[` `]`, `{` `}` over lines | `punctuation.definition.bracket-list.begin.argentum`, … |
| `,` | `punctuation.separator.inline-list.argentum`, `….inline-objects.argentum` |
| an unknown escape, or a code point that is not a Unicode scalar value | `invalid.illegal.escape.argentum` |

The names are those of the grammars of JSON, YAML and TOML that VS Code has, so the common themes color them.

### What the grammar does not see

It only colors. A line that is not an object, a list object or a comment has no color, and no other error is marked, except an escape that is unknown, or that is not a Unicode scalar value.
It does not look at the column of a line. In `[` over lines, a line is nested in a line of the list when it starts with the whitespace of that line and more:
where tabs and spaces are mixed, that is not always what the columns say.
A `}` alone on a line is colored as the bracket that closes `{` over lines, wherever it is.

## Working on it

```
npm install
npm run generate   # after a change to grammar.mjs; commit syntaxes/
npm run grammar    # builds the tree-sitter grammar for the web, for the tests
npm test
```

The tests read a text with the grammar by `vscode-textmate`, the library VS Code uses.

- `test/cases.test.mjs` reads every valid case in [`tests/`](../../tests) with this grammar and with the [tree-sitter grammar](../../tree-sitter-argentum), and every character has to be the same thing in both.
- `test/grammar.test.mjs` has the names of the scopes, and texts with an error in them.

`npm run grammar` needs what `tree-sitter build --wasm` needs. The first time, it downloads the wasi-sdk, which is large.
