# valid

## 001-empty

```text

```

## 002-simple

```text
a: 1
b: two words

```

## 003-names

```text
abc: 1
Title: 2
aB3: 3
2024: 4
1a: 5
名前: 6
é: 7

```

## 004-names-symbols

```text
runs-on: 1
depends_on: 2
$ref: 3
a.b: 4
-x: 5
a"b: 6

```

## 005-names-colon-inside

```text
a:b: 1
a:b:c: 2
a:b!

```

## 006-names-bang-inside

```text
a!b!
a!: 1
a!!

```

## 007-names-then-whitespace

```text
name  : value
closed !
"a b" : 1
"flag" !

```

## 008-names-dash

```text
-: 1
-!

```

## 009-same-name

```text
item: a
item: b

```

## 010-value-trim

```text
a:   b  

```

## 011-tab-after-colon

```text
a:	b
c:	 	d

```

## 012-plain-symbols

```text
a: x # y "q" [z] \n

```

## 013-plain-starts-with-quote-or-bracket

```text
say: "yes" he said
link: [text](https://example.com)

```

## 014-empty-object

```text
closed!

```

## 015-nested-value

```text
shop:
	open: 9:00

```

## 016-value-and-children

```text
item: apple
	count: 3

```

## 017-colon-space-nested-value

```text
a: 
	b: 1

```

## 018-dedent

```text
a:
	b:
		c: 1
d: 2

```

## 019-comment-only

```text
# a

	# b

```

## 020-comment-before-child

```text
a: x
# c
	b: 1

```

## 021-comment-any-depth

```text
a:
			# deep
	b: 1
# c

```

## 022-trailing-whitespace

```text
a: x  
b!  
c: y 	

```

## 023-no-final-newline

```text
a: 1
```

## 024-crlf

```text
a: 1[U+000D]
b: x[U+000D]

```

## 025-bom

```text
[U+FEFF]a: 1

```

## 026-quoted

```text
sep: ", "
empty: ""
say: "he said \"yes\"\n"
t: "\t\\\u{41}\u{1F600}"

```

## 027-multiline

```text
text: "
	\"line 1\"
	line 2
	"

```

## 028-multiline-empty

```text
t: "
	"

```

## 029-multiline-blank

```text
t: "

	a

	"

```

## 030-multiline-indent-kept

```text
a: "
	x
	  y
		z
	"

```

## 031-multiline-trailing-whitespace

```text
a: "  
	x  
	y	
	" 	

```

## 032-multiline-escapes

```text
a: "
	x\ty
	\"
	\u{41}\\
	"

```

## 033-multiline-not-interpreted

```text
a: "
	# not a comment
	b: c
	- d
	[x]
	end!
	"

```

## 034-multiline-then-sibling

```text
a: "
	x
	"
b: y

```

## 035-multiline-children

```text
item: "
	line 1
	line 2
	"
	count: 3

```

## 036-multiline-nested

```text
shop:
	item: "
		a
		b
		"
		count: 3

```

## 037-multiline-crlf

```text
a: "[U+000D]
	x[U+000D]
[U+000D]
	y[U+000D]
	"[U+000D]

```

## 038-list

```text
tags:
	- red
	- blue

```

## 039-list-top-level

```text
- a
- b

```

## 040-list-objects-nested-in-value

```text
shop: x
	- a

```

## 041-list-object-extra-spaces

```text
-   a

```

## 042-list-tab-after-dash

```text
-	a
- k:	v

```

## 043-list-object-quoted

```text
l:
	- "  a  "

```

## 044-list-object-without-name

```text
- http://example.com
- 9:00
- done!x
- a b: c
- "a b":c
- -5
- : x
- !
- "todo: buy milk"
- "- a"
- Hello world!
- [a]: 1

```

## 045-list-object-with-name

```text
l:
	- red
	- color: blue
	- stop!
	- group:
			a: 1
	- size: large
			unit: cm

```

## 046-list-object-named-values

```text
- text: "
	a
	b
	"
	note: x
- tags: [a, b]
- q: " x "
- sub:
		- y

```

## 047-multiline-list-object

```text
- "
	line 1
	line 2
	"
	note: x
- b

```

## 048-inline-list

```text
tags: [red, blue]

```

## 049-inline-list-empty

```text
none: []
x: [ ]

```

## 050-inline-list-values

```text
mix: [New York, "Tokyo, Japan", "", say "hi"]

```

## 051-inline-list-nested

```text
m: [[1, 2], [3, 4], []]

```

## 052-inline-list-in-list-object

```text
m:
	- [1, 2]
	- x

```

## 053-inline-list-objects

```text
a: [color: blue, stop!, 9:00, done!x, Hello world!, "todo: buy milk", - x]
b:
	- [x: 1]

```

## 054-top-level-with-and-without-dash

```text
abc: d
efg: c
- a
- b
def: g

```

## 055-top-level-dash-first

```text
- a
x: 1
- b

```

## 056-top-level-with-and-without-dash-children

```text
- a
	n: 1
x:
	- b
- c

```

## 057-top-level-with-and-without-dash-blank-and-comment

```text
a: 1

- x
# c
- y

b: 2
# c

c: 3

```

## 058-sample

```text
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

## 059-quoted-names

```text
"a-b": 1
"a b": 2
"-x": 3
"c++": 4
"abc": 5
"a\"b\\c\n\t\u{41}": 6
"k: v": 7
"flag"!
"box":
	"in side": 8

```

## 060-quoted-names-empty

```text
"": 1
""!

```

## 061-list-object-names

```text
- Key: v
- 2024: x
- 名前: y
- "a b": 1
- "stop it"!
- "group 1":
		a: 1
- a-b: 1
- $ref: x
- -x: 1
- closed !

```

## 062-types

```text
a: true
b: false
c: null
d: 0
e: -1
f: 1.5
g: 1e3
h: -0.5E-2
i: "true"
j: "null"
k: "1"

```

## 063-types-not-read

```text
a: True
b: yes
c: NO
d: ~
e: 010
f: +1
g: .5
h: 1.
i: 0x10
j: 1_000
k: 12:30
l: 2026-12-02
m: 1.2.3
n: NaN
o: 1e
p: -
q: Null
r: -01
s: 1e+
t: 1.e3

```

## 064-types-after-dash

```text
- 1
- true
- null
- "1"
- yes
- -2.5

```

## 065-types-inline

```text
a: [1, true, null, "1", yes, -2.5]
b: {n: 1, t: false, z: null, s: "0", w: 1 2}

```

## 066-numbers-same-value

```text
a: 1
b: 1.0
c: 1e0
d: 10e-1
e: 0.10
f: 1E+2
g: 100

```

## 067-numbers-beyond-double

```text
a: 9007199254740992
b: 9007199254740993
c: 0.1000000000000000000001
d: 1e400
e: -1e400
f: 1e-400

```

## 068-null

```text
a!
b: null
c: null
	x: 1
d:
	x: 1
e: "null"
- null
- f!

```

## 069-inline-objects

```text
pos: {x: 1, y: 2}
empty: {}
flags: {on!, name: a b, "k 1": v}
same: {a: 1, a: 2}
spaces: {  a :   1  ,  b !  }

```

## 070-inline-objects-nested

```text
a: {p: {x: 1}, l: [1, {y: 2}], q: "x, y", e: {}, n: []}

```

## 071-inline-objects-in-list

```text
steps:
	- {name: build, run: make}
	- {name: test}
all: [{a: 1}, {}]

```

## 072-inline-objects-names

```text
a: {a:b: 1, c!d!, -x: 2, 1: 3, e!: 4, f: g: h}

```

## 073-children-nested-in-inline

```text
a: [x]
	b: 1
p: {x: 1}
	- c
- [y]
	d: 2
- {k: v}
	e: 3
- n: [z]
		f: 4

```

## 074-plain-braces

```text
a: {x} y
b: x {y}
c: "{a: 1}"
d: { x
- {a
- a}

```

## 075-escape-hex-case

```text
a: "\u{1f600}\u{1F600}\u{e9}\u{E9}"

```

## 076-list-object-dash-after-dash

```text
- - a
- - b: c
- -  d
l:
	- a
	- - b

```

## 077-escape-unwritable

```text
a: "x\u{85}y"
"b\u{FEFF}": "\u{FFFE}\u{FFFF}\u{9F}"

```

## 078-nested-object-then-list-object

```text
a: x
	b: 1
	- c

```

## 079-nested-list-object-then-object

```text
a:
	- b
	c: 1
	- d: 2

```

## 080-nested-both-in-inline-list

```text
a: [x]
	b: 1
	- c

```

## 081-brackets-over-lines-objects

```text
pos: {
	x: 1
	y: 2
	}
last: a

```

## 082-brackets-over-lines-list

```text
tags: [
	red
	color: blue
	stop!
	- a
	"x: y"
	Hello world!
	]

```

## 083-brackets-over-lines-children

```text
item: {
	kind: fruit
		note: sweet
	}
	count: 3
- [
	a
	]
	b: 1

```

## 084-brackets-over-lines-nested

```text
m: [
	[
		1
		2
		]
	x: {
		y: [a, b]
		}
	{}
	]
e: {
	}
f: [
	# a comment

	]

```

## 085-brackets-over-lines-quoted

```text
a: "{"
b: "["
c: [
	"]"
	}
	]
d: [a

```

## 086-numbers-inf-nan

```text
a: inf
b: -inf
c: nan
d: "inf"
e: Inf
f: +inf
g: -nan
h: Infinity
i: [inf, -inf, nan, NaN]
inf: 1
- nan

```

## 087-spaces-two

```text
a:
  b: 1
  c:
    d: 2

```

## 088-spaces-any-width

```text
a:
 b: 1
 c:
        d: 2
e: 3

```

## 089-child-one-column

```text
a: 1
b: 2
 c: 3
d: 4

```

## 090-tabs-and-spaces

```text
a:
	b: 1
  c: 2
 	d: 3

```

## 091-first-line-indented

```text
  a: 1
  b: 2
    c: 3

```

## 092-comment-any-column

```text
a:
     # x

  b: 1
# y
  c: [
 # z
    d

    ]

```

## 093-multiline-closing-line

```text
text: "
    line 1
  line 2
  "

```

## 094-multiline-closing-column-0

```text
a:
  text: "
  line 1
"
  b: 1

```

## 095-multiline-shallow-lines

```text
  text: "
x

y
"

```

## 096-multiline-children

```text
text: "
    x
    "
 note: y

```

## 097-multiline-tab-prefix

```text
a: "
	x
	  y
	"

```

## 098-brackets-closing-any-column

```text
item: {
  kind: fruit
}
  count: 3

```

## 099-brackets-shallow-lines

```text
  item: {
kind: fruit
  note: sweet
      }
    count: 3

```

## 100-brackets-empty

```text
a: [
]
b: {
    }

```

## 101-list-object-record

```text
steps:
  - name: build
    run: make
      shell: bash
  - name: test

```

## 102-list-object-wide-dash

```text
-   name: build
    run: make

```

## 103-list-object-children-of-first

```text
- size: large
    unit: cm
  color: red

```

## 104-list-in-list

```text
- - a
  - b
- - c

```

## 105-list-in-list-mixed

```text
- - a
  x: 1
- - - b

```

## 106-list-object-nested-value

```text
- g:
    a: 1
  h!

```

## 107-list-object-multiline

```text
- text: "
    x
    "
  n: 1

```

## 108-list-object-tab-after-dash

```text
-	a: 1
	b: 2

```

## 109-list-object-quoted-dash

```text
- "- a"
- "-"

```

## 110-list-object-value-children

```text
- red
 shade: dark

```

# invalid

## 001-control-char

```text
a: 1
b: x[U+0000]y

```

## 002-lone-cr

```text
a: x[U+000D]b

```

## 010-not-an-object-no-colon

```text
title

```

## 011-not-an-object-quoted-name-no-colon

```text
"a"b: 1

```

## 012-not-an-object-space-in-name

```text
a b: c

```

## 013-not-an-object-star

```text
* item

```

## 014-not-an-object-bracket-name

```text
[a]: 1

```

## 015-not-an-object-brace-name

```text
{a}: 1

```

## 016-not-an-object-empty-name

```text
: 1

```

## 017-not-an-object-space-in-name-bang

```text
a b!

```

## 018-not-an-object-text-after-quoted-name

```text
"a" x: 1

```

## 019-no-space-after-colon

```text
a:1

```

## 020-no-space-colon-inside

```text
http://example.com

```

## 021-no-space-after-dash

```text
-a

```

## 022-nested-none

```text
title:
b: 1

```

## 023-nested-none-eof

```text
a: 1
title:

```

## 024-list-object-named-nested-none

```text
- group:
- b

```

## 025-text-after-bang

```text
a! x

```

## 026-after-bang-words

```text
Hello world! again

```

## 027-nested-after-bang

```text
a!
	b: 1

```

## 029-empty-list-object

```text
-

```

## 030-empty-list-object-tab

```text
-	

```

## 035-quote-unclosed-escaped

```text
a: "abc\"

```

## 036-quote-unclosed-eof

```text
a: "

```

## 037-quote-unclosed-eof-after-lines

```text
x: 1
a: "
	x


```

## 039-quote-unclosed-reads-on

```text
a: "
	x
b: 1

```

## 040-quote-indent-comment-in-value

```text
a: "
	x
# c
	"

```

## 043-list-object-named-quote-unclosed

```text
- text: "
	a
- b

```

## 044-quote-bare

```text
a: "yes" and "no"

```

## 045-quote-bare-multiline

```text
a: "
	say "hi"
	"

```

## 046-quote-indent-deeper-close

```text
a: "
	x
		"
	"

```

## 047-quote-escape

```text
a: "C:\Users"

```

## 048-quote-escape-empty

```text
a: "\u{}"

```

## 049-quote-escape-too-long

```text
a: "\u{0000041}"

```

## 050-quote-escape-too-large

```text
a: "\u{110000}"

```

## 051-quote-escape-surrogate

```text
a: "\u{D800}"

```

## 052-quote-escape-multiline

```text
a: "
	x
	C:\Users
	"

```

## 053-quote-escape-multiline-line-end

```text
a: "
	x\
	"

```

## 054-inline-empty

```text
a: [x, , y]

```

## 055-inline-list-trailing-comma

```text
a: [x, y,]

```

## 056-inline-bracket-in-value

```text
a: [x[y, z]

```

## 057-inline-bracket-unclosed

```text
a: [[x]

```

## 058-inline-bracket

```text
a: [todo] later [done]

```

## 059-inline-junk-after-quoted

```text
a: ["a" b]

```

## 060-inline-junk-after-nested

```text
a: [[1] 2]

```

## 061-inline-objects-empty-object

```text
a: {x: 1, , y: 2}

```

## 062-inline-trailing-comma

```text
a: {x: 1,}

```

## 063-indent-limit

```text
a:
	a:
		a:
			a:
				a:
					a:
						a:
							a:
								a:
									a:
										a:
											a:
												a:
													a:
														a:
															a:
																a:
																	a:
																		a:
																			a:
																				a:
																					a:
																						a:
																							a:
																								a:
																									a:
																										a:
																											a:
																												a:
																													a:
																														a:
																															a:
																																a:
																																	a:
																																		a:
																																			a:
																																				a:
																																					a:
																																						a:
																																							a:
																																								a:
																																									a:
																																										a:
																																											a:
																																												a:
																																													a:
																																														a:
																																															a:
																																																a:
																																																	a:
																																																		a:
																																																			a:
																																																				a:
																																																					a:
																																																						a:
																																																							a:
																																																								a:
																																																									a:
																																																										a:
																																																											a:
																																																												a:
																																																													a:
																																																														a:
																																																															a:
																																																																a:
																																																																	a:
																																																																		a:
																																																																			a:
																																																																				a:
																																																																					a:
																																																																						a:
																																																																							a:
																																																																								a:
																																																																									a:
																																																																										a:
																																																																											a:
																																																																												a:
																																																																													a:
																																																																														a:
																																																																															a:
																																																																																a:
																																																																																	a:
																																																																																		a:
																																																																																			a:
																																																																																				a:
																																																																																					a:
																																																																																						a:
																																																																																							a:
																																																																																								a:
																																																																																									a:
																																																																																										a:
																																																																																											a:
																																																																																												a:
																																																																																													a:
																																																																																														a:
																																																																																															a:
																																																																																																a:
																																																																																																	a:
																																																																																																		a:
																																																																																																			a:
																																																																																																				a:
																																																																																																					a:
																																																																																																						a:
																																																																																																							a:
																																																																																																								a:
																																																																																																									a:
																																																																																																										a:
																																																																																																											a:
																																																																																																												a:
																																																																																																													a:
																																																																																																														a:
																																																																																																															a:
																																																																																																																a:
																																																																																																																	a:
																																																																																																																		a:
																																																																																																																			a:
																																																																																																																				a:
																																																																																																																					a:
																																																																																																																						a:
																																																																																																																							a:
																																																																																																																								a:
																																																																																																																									a:
																																																																																																																										a:
																																																																																																																											a:
																																																																																																																												a:
																																																																																																																													a:
																																																																																																																														a:
																																																																																																																															a:
																																																																																																																																a:
																																																																																																																																	a: 1

```

## 064-inline-limit-list

```text
a: [[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[x]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]

```

## 065-quote-unclosed-name

```text
"abc: 1

```

## 066-quote-escape-name

```text
"a\q": 1

```

## 067-no-space-after-quoted-name

```text
"a b":1

```

## 068-inline-no-colon

```text
a: {x, y: 1}

```

## 069-inline-no-value

```text
a: {x: }

```

## 070-inline-space-in-name

```text
a: {x y: 1}

```

## 071-inline-no-space-after-colon

```text
a: {x:1}

```

## 072-inline-text-after-bang

```text
a: {x! y}

```

## 073-inline-bracket-in-value

```text
a: {x: y{z}

```

## 074-inline-unclosed

```text
a: {x: {y: 1}

```

## 075-inline-text-after

```text
a: {x: 1} {y: 2}

```

## 076-inline-junk-after-quoted

```text
a: {x: "y" z}

```

## 077-inline-junk-after-list

```text
a: {x: [y] z}

```

## 078-inline-quote-unclosed-name

```text
a: {"x: 1}

```

## 079-inline-text-after-quoted-name

```text
a: {"x" y: 1}

```

## 080-inline-quote-escape

```text
a: {x: "\q"}

```

## 081-inline-limit-objects

```text
a: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: {x: 1}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}}

```

## 082-inline-limit-list-and-objects

```text
a: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [{x: [1]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]}]

```

## 084-inline-brace-in-inline-list

```text
a: [x}y]

```

## 085-inline-bracket-in-name

```text
a: {[x]: 1}

```

## 086-inline-colon-at-end

```text
a: {x:}

```

## 087-inline-quoted-name-no-value

```text
a: {"x":}

```

## 088-inline-quoted-name-no-space

```text
a: {"x":1}

```

## 089-inline-text-after-quoted-bang

```text
a: {"x"! y}

```

## 090-inline-quote-unclosed-value

```text
a: {x: "y}

```

## 091-quote-escape-unclosed-brace

```text
a: "\u{12"

```

## 092-inline-junk-then-whitespace

```text
a: ["x" y ]

```

## 093-bad-char-c1-control

```text
a: xy

```

## 094-bad-char-c1-control-last

```text
a: 1
b: 

```

## 095-bad-char-bom-in-value

```text
a: x[U+FEFF]

```

## 096-bad-char-bom-second-line

```text
a: 1
[U+FEFF]b: 2

```

## 097-bad-char-bom-twice

```text
[U+FEFF][U+FEFF]a: 1

```

## 098-bad-char-not-a-character

```text
a: x￾

```

## 099-bad-char-not-a-character-ffff

```text
a: ￿

```

## 100-inline-list-object-without-value

```text
a: [b, k:]

```

## 101-inline-objects-list-object

```text
a: 1
b: {x: 1, - y}

```

## 102-brackets-not-closed-at-end

```text
a: 1
b: {
	x: 1

```

## 103-indent-unmatched-shallower-line-in-brackets

```text
a: [
	x
b: 1

```

## 104-brackets-objects-list-object

```text
a: {
	x: 1
	- y
	}

```

## 105-brackets-objects-value

```text
a: {
	x
	}

```

## 106-brackets-closed-with-the-other

```text
a: {
	x: 1
	]

```

## 107-indent-unmatched

```text
a:
  x: 1
 c: 3

```

## 108-indent-unmatched-top

```text
  a: 1
b: 2

```

## 109-indent-unmatched-in-brackets

```text
a: {
    x: 1
  y: 2
    }

```

## 110-quote-indent

```text
a: "
  x
    "

```

## 111-quote-indent-tab-for-spaces

```text
a: "
  x
	"

```

## 112-empty-list-object-after-dash

```text
- -

```

## 113-indent-unmatched-under-dash

```text
-   a: 1
  b: 2

```

## 114-nested-none-at-the-name

```text
- g:
  a: 1

```

