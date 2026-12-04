# Argentum Playground

A page to try Argentum on: an editor, the error of the parser where it is, the tree, and what `stringify` writes for the tree.

It runs the MoonBit parser of this repository, built for JavaScript. `moonbit/` is the MoonBit package the page calls; `src/` is the page.

```
pnpm install
pnpm dev      # builds the parser, then serves the page
pnpm build    # builds the parser and the page into dist/
```

It needs [MoonBit](https://www.moonbitlang.com/download/) and [pnpm](https://pnpm.io/).

The editor is [CodeMirror](https://codemirror.net/). It has no colours yet: they will come from the tree-sitter grammar, run in the page by `web-tree-sitter`.
