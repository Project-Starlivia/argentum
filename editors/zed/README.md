# Argentum for Zed

Colors, the outline, brackets and indentation for Argentum (`.ag`) files in [Zed](https://zed.dev).
The grammar is [tree-sitter-argentum](../../tree-sitter-argentum), in this repository.

## Installing it from this folder

1. In Zed, run `zed: install dev extension` from the command palette.
2. Choose this folder, `editors/zed`.

Zed fetches the grammar at the `rev` of `extension.toml` and builds it. It needs `git` for that, and downloads a compiler the first time.

## The file icon

A language extension cannot give its files an icon in Zed. Only an icon theme can.
So this extension has an icon theme, `Argentum Icons`: the icons of Zed, and the Argentum logo for `.ag` files.

To use it, run `icon theme selector: toggle` from the command palette and choose `Argentum Icons`.
With another icon theme, `.ag` files have the icon that theme gives to a file it does not know.

## Changing the grammar

Zed takes the grammar from the commit named by `rev` in `extension.toml`, and the queries from this folder.
After a change to `tree-sitter-argentum/src`, commit it, and then set `rev` to that commit in a second commit.

To try a grammar that is not pushed yet, point `repository` at a local clone (`file:///path/to/argentum`) and `rev` at a local commit. Do not commit that.
