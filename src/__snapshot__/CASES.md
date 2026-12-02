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

## 014-empty-node

```text
closed!

```

## 015-container

```text
shop:
	open: 9:00

```

## 016-value-and-children

```text
item: apple
	count: 3

```

## 017-colon-space-container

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

## 040-list-under-value

```text
shop: x
	- a

```

## 041-list-item-extra-spaces

```text
-   a

```

## 042-list-tab-after-dash

```text
-	a
- k:	v

```

## 043-list-item-quoted

```text
l:
	- "  a  "

```

## 044-list-item-not-named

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

## 045-list-item-named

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

## 046-list-item-named-values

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

## 047-multiline-list-item

```text
- "
	line 1
	line 2
	"
	note: x
- b

```

## 048-value-list

```text
tags: [red, blue]

```

## 049-value-list-empty

```text
none: []
x: [ ]

```

## 050-value-list-items

```text
mix: [New York, "Tokyo, Japan", "", say "hi"]

```

## 051-value-list-nested

```text
m: [[1, 2], [3, 4], []]

```

## 052-value-list-in-item

```text
m:
	- [1, 2]
	- x

```

## 053-value-list-not-named

```text
a: [color: blue, stop!, k:]
b:
	- [x: 1]

```

## 054-top-level-blocks

```text
abc: d
efg: c
- a
- b
def: g

```

## 055-top-level-blocks-list-first

```text
- a
x: 1
- b

```

## 056-top-level-blocks-with-children

```text
- a
	n: 1
x:
	- b
- c

```

## 057-top-level-blocks-blank-and-comment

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

## 061-list-item-names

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

## 003-space-indent

```text
  a: 1

```

## 004-space-indent-child

```text
a:
  b: 1

```

## 005-space-after-child

```text
a: x
	b: 1
   y

```

## 006-space-after-comment

```text
a: 1
# c
   x

```

## 007-space-aligned-value-line

```text
a: 1
   b

```

## 008-too-deep

```text
a: 1
		b: 2

```

## 009-too-deep-first-line

```text
	a: 1

```

## 010-not-a-node-no-colon

```text
title

```

## 011-not-a-node-quoted-name-no-colon

```text
"a"b: 1

```

## 012-not-a-node-space-in-name

```text
a b: c

```

## 013-not-a-node-star

```text
* item

```

## 014-not-a-node-bracket-name

```text
[a]: 1

```

## 015-not-a-node-brace-name

```text
{a}: 1

```

## 016-not-a-node-empty-name

```text
: 1

```

## 017-not-a-node-space-before-bang

```text
a b!

```

## 018-not-a-node-text-after-quoted-name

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

## 022-no-children

```text
title:
b: 1

```

## 023-no-children-eof

```text
a: 1
title:

```

## 024-item-named-no-children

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

## 027-child-of-bang

```text
a!
	b: 1

```

## 028-item-named-child-of-bang

```text
- stop!
	x: 1

```

## 029-empty-item

```text
-

```

## 030-empty-item-tab

```text
-	

```

## 031-item-in-item

```text
l:
	- a
	- - b

```

## 032-item-in-item-bare

```text
- -

```

## 033-mixed-name-then-item

```text
a: x
	b: 1
	- c

```

## 034-mixed-item-then-name

```text
a:
	- b
	c: 1

```

## 035-unclosed-quote-escaped

```text
a: "abc\"

```

## 036-unclosed-quote-eof

```text
a: "

```

## 037-unclosed-quote-eof-after-lines

```text
x: 1
a: "
	x


```

## 038-unclosed-quote-shallow-close

```text
a: "
	x
"

```

## 039-unclosed-quote-shallow-node

```text
a: "
	x
b: 1

```

## 040-unclosed-quote-shallow-comment

```text
a: "
	x
# c
	"

```

## 041-unclosed-quote-aligned-with-spaces

```text
a: "
   x
   "

```

## 042-unclosed-quote-nested

```text
s:
	a: "
	x
	"

```

## 043-item-named-unclosed-quote

```text
- text: "
	a
- b

```

## 044-bare-quote

```text
a: "yes" and "no"

```

## 045-bare-quote-multiline

```text
a: "
	say "hi"
	"

```

## 046-bare-quote-deeper-close

```text
a: "
	x
		"
	"

```

## 047-bad-escape

```text
a: "C:\Users"

```

## 048-bad-escape-empty

```text
a: "\u{}"

```

## 049-bad-escape-too-long

```text
a: "\u{0000041}"

```

## 050-bad-escape-too-large

```text
a: "\u{110000}"

```

## 051-bad-escape-surrogate

```text
a: "\u{D800}"

```

## 052-bad-escape-multiline

```text
a: "
	x
	C:\Users
	"

```

## 053-bad-escape-multiline-line-end

```text
a: "
	x\
	"

```

## 054-list-empty-item

```text
a: [x, , y]

```

## 055-list-trailing-comma

```text
a: [x, y,]

```

## 056-list-bracket-in-item

```text
a: [x[y, z]

```

## 057-list-bracket-unclosed

```text
a: [[x]

```

## 058-list-bracket

```text
a: [todo] later [done]

```

## 059-list-junk-after-quoted

```text
a: ["a" b]

```

## 060-list-junk-after-nested

```text
a: [[1] 2]

```

## 061-child-of-value-list

```text
a: [x]
	b: 1

```

## 062-item-named-child-of-value-list

```text
- tags: [a]
	x: 1

```

## 063-too-nested-tabs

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

## 064-too-nested-value-list

```text
a: [[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[x]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]

```

## 065-unclosed-quote-name

```text
"abc: 1

```

## 066-bad-escape-name

```text
"a\q": 1

```

## 067-no-space-after-quoted-name

```text
"a b":1

```

