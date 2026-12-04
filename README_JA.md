<p align="center"><img src="logo.svg" alt="Argentum" height="160"></p>

[English](README.md)

# About

Argentum は、構造の見通しに特化した、シンプルなデータ形式です。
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
空白を含む名前と、`"` `#` `[` `{` で始まる名前は、引用符で囲む：`"a b": 1`。エスケープは引用符付きの value と同じ。
※一意ではない。name はいつも文字列。

### value

`: ` のあとから行末まで。前後の空白は取り除く。

- **通常の値**：そのまま書く。`#` も `\` も `*` も、途中の `"` や `[` や `{` も、そのままの文字。
- **引用符付き**：`"` で始まり `"` で終わる1行。前後の空白や、空文字列、複数行を書ける。
  - **エスケープ**: `\\`、`\"`、`\n`、`\t`、`\u{…}`

#### 型

```
materia: lignum
numerus: 1
argenteum: false
responsum: null
```

- 通常の値は文字列。ただし `true` と `false` は真偽値、`null` は null、JSON の数値の形（`1`、`-1.5`、`1e3`）は数値。
- それ以外は型として読まない：`yes`、`NO`、`010`、`1.2.3` は文字列。
- 引用符付きの値は、いつも文字列：`"true"`、`"1"`。

#### 複数行に置けるvalue

```
factum: "
	Glans argentea non exstat.
	Noli eam \"glandem\" vocare.
	"
```

- `"` だけの行で囲む。
- 中の行は、開いた行よりタブ1つ深く書く。そのタブより先のタブやスペースは value の一部。
- 引用符付きなので、エスケープが効く。
- 子は、閉じの `"` のあとに書く。

#### list

```
testes:
	- luna
	- cochlear
	- felis: Nihil vidit
```

- `- ` で始まる行を並べる。
- `- ` のあとには、value か、名前つきの行（`name: value`、`name:`、`name!`）を書く。
- 同じ行の下では、`- ` のある行とない行は混ぜられない。

##### inline list

```
notae: [argentum, argentum]
tabula: [[1, 2], [3, 4]]
```

- `[` で始まり `]` で終わる1行。`,` で区切る。
- `,` や `[` `]` `{` `}` を含む value は、引用符で囲む。
- `notae:` の下に、`- ` の行で1つずつ書くのと同じ value。

##### inline objects

```
luna: {plena: true, irata: true}
testes:
	- {nomen: felis, fides: 0}
```

- `{` で始まり `}` で終わる1行。`name: value` か `name!` を、`,` で区切る。
- `luna:` の下に、1行に1つずつ書くのと同じ value。
- `,` や `[` `]` `{` `}` を含む value は、引用符で囲む。
- inline list も inline objects も value。その行の下に、子を書ける。

## インデント

```
somnium:
	hora: 3:17
	testis: felis
		fides: 0
```

- インデントはタブ。タブ1つ深い行は、上の行の下に入る。
- `name: value` の下の行は、子。
- `name:` の下の行は、value。1行以上が必須。

## `{name}!`

```
auctoritas!
```

value が null で、子はない。`name: null` の短い書き方。flag として使う。
`name:` で終わって下に何もない行は、書きかけとしてエラーになる。何もないときは `!` と書く。

## `# {comment}`

```
# 行頭の # から行末まで
```

行の途中からは書けない。`name: value # x` の `# x` は value の一部。

## 特徴

| Feature | Example |
|---|---|
| 同じ name を何回でも並べられる | `testis: luna` の次の行に `testis: felis` |
| value と子を両方持てる | `testis: felis` の下に `fides: 0` |
| 文字列でないのは `true`、`false`、`null`、数値だけ | `yes`、`NO`、`010`、`1.2.3` は文字列 |
| name では、記号もそのままの文字 | `runs-on: x`、`$ref: x`、`-x: 1` |
| `:` のあとは半角スペースが必須 | `name:value` はエラー |
| 何もないときは `!` と書く | `titulus:` で終わるとエラー。`titulus!` と書く |
| 行の途中から comment は書けない | `name: value # x` の `# x` は value の一部 |
| 引用符で囲まなければ、記号もそのまま書ける | `fons: C:\somnia`。`"C:\somnia"` と囲むとエラー |
| インデントはタブだけ | スペースで深くした行はエラー |
| 複数行の value は必ず引用符で囲む | `text: 1行目` の下の行で value を続けることはできない |
| 同じ行の下では、`- ` のある行とない行は混ぜられない | `testes:` の下で `- luna` の隣に `testis: felis` はエラー |

詳細: [SPEC.md](SPEC.md)。
