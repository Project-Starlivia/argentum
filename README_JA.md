<p align="center"><img src="logo.svg" alt="Argentum" height="160"></p>

[English](README.md)

# About

Argentum は、構造の見通しに特化した、シンプルなデータ形式です。
拡張子は `.ag`。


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

name と value を、`:` と半角スペースで区切る。

### name

英小文字で始まり、英小文字・数字・`-` が続く。
※一意ではない

### value

`: ` のあとから行末まで。前後の空白は取り除く。型はなく、いつも文字列。

- **通常の値**：そのまま書く。`#` も `\` も、途中の `"` や `[` も、そのままの文字。
- **引用符付き**：`"` で始まり `"` で終わる1行。前後の空白や、空文字列を書ける。
  - **エスケープ**: `\\`、`\"`、`\n`、`\t`、`\u{…}`

#### 複数行に置けるvalue

```
text: 1行目
      2行目
```

2行目からは、スペースで value の始まりの位置にそろえる。中は解釈しない。

引用符付きを複数行にするときは、`"` だけの行で囲む。

```
text: "
      \"1行目\"
      2行目
      "
```

##### 特殊インデント

value の続きはスペースでそろえ、子はタブで1つ深くする。value の続きを先に書く。

```
item: りんご
      value の続き
        字下げした行
```
↓
```
りんご
value の続き
  字下げした行
```

- value の続きは、ノードと同じ数のタブのあとに、スペースを置く。
- そろえる幅は、`name: ` の文字数。list の項目は `- ` の2。
- それより多いスペースは value の一部。少なければエラー。

#### list

```
tags:
	- 赤
	- 青
```

- `- value` を並べる。項目に name はない。
- 同じ並びに、list の項目と `name: value` は混ぜられない。

##### value list

```
tags: [赤, 青]
matrix: [[1, 2], [3, 4]]
```

- `[` で始まり `]` で終わる1行。`,` で区切る。
- `,` や `[` `]` を含む項目は、引用符で囲む。

## インデント

```
shop:
	open: 9:00
	item: りんご
		count: 3
```

- インデントはタブ。タブ1つ深い行が、子。
- value がなく子だけを持つときは、`name:` と書く。子は必須。

## `{name}!`

```
closed!
```

value も子もない。flag として使う。
`name:` で終わって子もない行は、書きかけとしてエラーになる。何もないときは `!` と書く。

## `# {comment}`

```
# 行頭の # から行末まで
```

行の途中からは書けない。`name: value # x` の `# x` は value の一部。

## 特徴

| Feature | Example |
|---|---|
| 同じ name を何回でも並べられる | `item: a` の次の行に `item: b` |
| value と子を両方持てる | `item: りんご` の下に `count: 3` |
| 型がない | `count: 3` の value は、文字列の `3` |
| `:` のあとは半角スペースが必須 | `name:value` はエラー |
| 何もないときは `!` と書く | `title:` で終わるとエラー。`title!` と書く |
| 行の途中から comment は書けない | `name: value # x` の `# x` は value の一部 |
| 引用符で囲まなければ、記号もそのまま書ける | `path: C:\Users`。`"C:\Users"` と囲むとエラー |
| 深さはタブ、value の続きはスペース | スペースで深くした子はエラー |
| list と `name: value` は混ぜられない | `- 赤` の隣に `name: 青` はエラー |

詳細: [SPEC.md](SPEC.md)。

<sub>ロゴの書体: [ERUP-type](https://suzumi-bato.booth.pm/)（すずみばと書林）</sub>
