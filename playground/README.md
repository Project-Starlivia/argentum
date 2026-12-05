# Argentum Playground

A page to try Argentum on: an editor, the error of the parser where it is, and the tree as JSON.

It runs the MoonBit parser of this repository, built for JavaScript. `moonbit/` is the MoonBit package the page calls; `src/` is the page.

```
pnpm install
pnpm dev      # builds the parser and the grammar, then serves the page
pnpm build    # builds the parser, the grammar and the page into dist/
```

It needs [MoonBit](https://www.moonbitlang.com/download/), [pnpm](https://pnpm.io/) and npm. The first build of the grammar downloads the wasi-sdk, which is large.

The page at <https://project-starlivia.github.io/argentum/> is what `main` is: every push to `main` publishes it, once the tests have passed.

The editor is [CodeMirror](https://codemirror.net/). Its colours come from the tree-sitter grammar in [`tree-sitter-argentum/`](../tree-sitter-argentum), run in the page by `web-tree-sitter`: what `queries/highlights.scm` captures is marked in the editor.
