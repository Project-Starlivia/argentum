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

factum: "
	Cochlearia ex argento fiunt.
	Meum non est argenteum,
	sed cochlear ipsum errat.
	"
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

英字・数字・ASCII より上の文字で書く：`title`、`Title`、`2024`、`名前`。
それ以外の名前は引用符で囲む：`"a-b": 1`、`"a b": 1`。エスケープは引用符付きの value と同じ。
※一意ではない

### value

`: ` のあとから行末まで。前後の空白は取り除く。型はなく、いつも文字列。

- **通常の値**：そのまま書く。`#` も `\` も、途中の `"` や `[` も、そのままの文字。
- **引用符付き**：`"` で始まり `"` で終わる1行。前後の空白や、空文字列、複数行を書ける。
  - **エスケープ**: `\\`、`\"`、`\n`、`\t`、`\u{…}`

#### 複数行に置けるvalue

```
text: "
	1行目
	\"2行目\"
	"
```

- `"` だけの行で囲む。
- 中の行は、ノードよりタブ1つ深く書く。そのタブより先のタブやスペースは value の一部。
- 引用符付きなので、エスケープが効く。
- 子は、閉じの `"` のあとに書く。

#### list

```
tags:
	- 赤
	- 青
	- color: 緑
```

- `- ` で始まる行を並べる。
- `- ` のあとには、value か、名前つきの行（`name: value`、`name:`、`name!`）を書く。
- 子の中では、`- ` のある行とない行は混ぜられない。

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
| インデントはタブだけ | スペースで深くした行はエラー |
| 複数行の value は必ず引用符で囲む | `text: 1行目` の下の行で value を続けることはできない |
| 同じノードの下では、`- ` のある行とない行は混ぜられない | `tags:` の下で `- 赤` の隣に `name: 青` はエラー |

詳細: [SPEC.md](SPEC.md)。
