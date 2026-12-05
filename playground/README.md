# Argentum Playground

A page to try Argentum on: an editor, the error of the parser where it is, and the tree.

It reads with the TypeScript package of this repository, [`js/`](../js), as any other user of it does. The tree is shown as `parse` gives it.

```
pnpm -C ../js install
pnpm install
pnpm dev      # builds the package and the grammar, then serves the page
pnpm build    # builds the package, the grammar and the page into dist/
```

It needs [MoonBit](https://www.moonbitlang.com/download/), [pnpm](https://pnpm.io/) and npm. The first build of the grammar downloads the wasi-sdk, which is large.

The page at <https://project-starlivia.github.io/argentum/> is what `main` is: every push to `main` publishes it, once the tests have passed.

The editor is [CodeMirror](https://codemirror.net/). Its colours come from the tree-sitter grammar in [`tree-sitter-argentum/`](../tree-sitter-argentum), run in the page by `web-tree-sitter`: what `queries/highlights.scm` captures is marked in the editor.
