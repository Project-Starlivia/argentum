<p align="center"><img src="logo.svg" alt="Argentum" height="160"></p>

[English](README.md)

# About

Argentum は、記法に引っかからずに書けて、プログラムから扱いやすい、シンプルな構造化データ形式です。
拡張子は `.ag`。

> [!WARNING]
> Argentum はまだベータ版です。予告なく破壊的な変更が入ることがあります。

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

name と value を、`:` と半角スペースで区切る（タブでもよい）。`:` の前の空白と、後ろの2つ目からの空白は無視する：`name  :  value`。

### name

空白を含まなければ、記号も含めてどんな文字でも書ける：`title`、`Title`、`2024`、`名前`、`runs-on`、`$ref`。
空白を含む name と、`"` `#` `[` `{` で始まる name は、引用符で囲む：`"a b": 1`。エスケープは引用符付きの値と同じ。
※一意ではない。name はいつも文字列。

### value

`: ` のあとから行末まで。前後の空白は取り除く。

- **通常の値**：そのまま書く。`#` も `\` も `*` も、途中の `"` や `[` や `{` も、そのままの文字。
- **引用符付き**：`"` で始まり `"` で終わる。前後の空白や、空文字列、複数行を書ける。
  - **エスケープ**：`\\`、`\"`、`\n`、`\t`、`\u{…}`

#### 型

```
host: example.com
port: 8080
debug: false
owner: null
```

- 通常の値は文字列。ただし `true` と `false` は真偽値、`null` は null、JSON の数値の形（`1`、`-1.5`、`1e3`）は数値。`inf`、`-inf`、`nan` も数値。
- それ以外は型として読まない：`yes`、`NO`、`010`、`1.2.3` は文字列。
- 引用符付きの値は、いつも文字列：`"true"`、`"1"`。

#### 複数行に置けるvalue

```
text: "
  1行目
  \"2行目\"
  "
```

- `"` だけの行で囲む。
- 中の行は、閉じの `"` の行と同じ空白で始める。その空白は取り除かれ、その先は value の一部。
- 引用符付きなので、エスケープが効く。
- 子は、閉じの `"` のあとに書く。

#### `- {value}`

```
tags:
  - 赤
  - 青
steps:
  - name: build
    run: make
  - name: test
```

- `- ` で始まる行を並べる。1行が、name のない object 1つ。
- `- ` のあとには、value を書く。
- または object（`name: value`、`name:`、`name!`）を書く。そのときは、その object と、その下で同じ桁から始まる行が value になる。`steps` には name のない object が2つあり、1つ目は `name` と `run` を持つ。
- `- - a` は、リストの中のリスト。
- `- ` のある行とない行は、続けて書ける。

##### inline list

```
tags: [赤, 青]
matrix: [[1, 2], [3, 4]]
```

- `[` で始まり `]` で終わる1行。value か、`name: value`、`name!` を、`,` で区切る。
- `,` や `[` `]` `{` `}` を含む value は、引用符で囲む。
- `tags:` の下に、`- ` の行で1つずつ書くのと同じ value。
- `name: value` に見える value は、引用符で囲む：`["todo: 牛乳を買う"]`。

##### inline objects

```
pos: {x: 1, y: 2}
steps:
  - {name: build, run: make}
```

- `{` で始まり `}` で終わる1行。`name: value` か `name!` を、`,` で区切る。
- `pos:` の下に、1行に1つずつ書くのと同じ value。
- `,` や `[` `]` `{` `}` を含む value は、引用符で囲む。
- inline list も inline objects も value。その行の下に、子を書ける。
- `- {name: build, run: make}` は、`- name: build` の下に `run: make` を `name` と揃えて書くのと同じ。
- `[` だけ、`{` だけの value は、括弧を複数行に開く。`,` で区切るものを1行ずつ書き、`]` だけ、`}` だけの行で閉じる。

## ネスト

```
shop:
  open: 9:00
  item: りんご
    count: 3
```

- インデントはスペースかタブ。上の行より深く始まる行は、その行の下に入る。同じ桁から始まる行は、続けて並ぶ。どれだけ深いかは問わない。
- ライターはスペース2つで書く。タブは2桁と数える。
- `name: value` の下の行は、子。
- `name:` の下の行は、value。1行以上が必須。

## `{name}!`

```
closed!
```

value が null で、子はない。`name: null` の短い書き方。flag として使う。
`name:` で終わって下に何もない行は、書きかけとしてエラーになる。何もないときは `!` と書く。

## `# {comment}`

```
# 行頭の # から行末まで
```

行の途中からは書けない。`name: value # x` の `# x` は value の一部。

## 特徴

| 特徴 | 例 |
|---|---|
| 同じ name を何回でも並べられる | `item: a` の次の行に `item: b` |
| value と子を両方持てる | `item: りんご` の下に `count: 3` |
| 文字列でないのは `true`、`false`、`null`、数値、`inf`、`-inf`、`nan` だけ | `yes`、`NO`、`010`、`1.2.3`、`NaN` は文字列 |
| name では、記号もそのままの文字 | `runs-on: x`、`$ref: x`、`-x: 1` |
| `:` のあとは半角スペースかタブが必須 | `name:value` はエラー |
| 何もないときは `!` と書く | `title:` で終わるとエラー。`title!` と書く |
| 行の途中から comment は書けない | `name: value # x` の `# x` は value の一部 |
| 引用符で囲まなければ、記号もそのまま書ける | `path: C:\Users`。`"C:\Users"` と囲むとエラー |
| インデントはスペースかタブ。深い行は下に入る | 上のどの行とも桁が合わない行はエラー |
| 複数行の value は必ず引用符で囲む | `text: 1行目` の下の行で value を続けることはできない |
| `[…]` の中の `name: value` は name を持つ | `[color: 青]` は object `color` を持つ。文字列にするなら `["color: 青"]` |
| `- name: value` は name のない object | `- color: 青` は `[{color: 青}]`。object `color` そのものは `color: 青` と書く |

詳細: [SPEC.md](SPEC.md)。

MoonBit のライブラリ: [src/README.mbt.md](src/README.mbt.md)（英語）。
