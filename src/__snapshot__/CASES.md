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

## 004-same-name

```text
item: a
item: b

```

## 005-value-trim

```text
a:   b  

```

## 006-plain-symbols

```text
a: x # y "q" [z] \n

```

## 007-plain-starts-with-quote-or-bracket

```text
say: "yes" he said
link: [text](https://example.com)

```

## 008-empty-node

```text
closed!

```

## 009-container

```text
shop:
	open: 9:00

```

## 010-value-and-children

```text
item: apple
	count: 3

```

## 011-colon-space-container

```text
a: 
	b: 1

```

## 012-dedent

```text
a:
	b:
		c: 1
d: 2

```

## 013-comment-only

```text
# a

	# b

```

## 014-comment-before-child

```text
a: x
# c
	b: 1

```

## 015-comment-any-depth

```text
a:
			# deep
	b: 1
# c

```

## 016-trailing-whitespace

```text
a: x  
b!  
c: y 	

```

## 017-no-final-newline

```text
a: 1
```

## 018-crlf

```text
a: 1[U+000D]
b: x[U+000D]

```

## 019-bom

```text
[U+FEFF]a: 1

```

## 020-quoted

```text
sep: ", "
empty: ""
say: "he said \"yes\"\n"
t: "\t\\\u{41}\u{1F600}"

```

## 021-multiline

```text
text: "
	\"line 1\"
	line 2
	"

```

## 022-multiline-empty

```text
t: "
	"

```

## 023-multiline-blank

```text
t: "

	a

	"

```

## 024-multiline-indent-kept

```text
a: "
	x
	  y
		z
	"

```

## 025-multiline-trailing-whitespace

```text
a: "  
	x  
	y	
	" 	

```

## 026-multiline-escapes

```text
a: "
	x\ty
	\"
	\u{41}\\
	"

```

## 027-multiline-not-interpreted

```text
a: "
	# not a comment
	b: c
	- d
	[x]
	end!
	"

```

## 028-multiline-then-sibling

```text
a: "
	x
	"
b: y

```

## 029-multiline-children

```text
item: "
	line 1
	line 2
	"
	count: 3

```

## 030-multiline-nested

```text
shop:
	item: "
		a
		b
		"
		count: 3

```

## 031-multiline-crlf

```text
a: "[U+000D]
	x[U+000D]
[U+000D]
	y[U+000D]
	"[U+000D]

```

## 032-list

```text
tags:
	- red
	- blue

```

## 033-list-top-level

```text
- a
- b

```

## 034-list-under-value

```text
shop: x
	- a

```

## 035-list-item-extra-spaces

```text
-   a

```

## 036-list-item-quoted

```text
l:
	- "  a  "

```

## 037-list-item-not-named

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

## 038-list-item-named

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

## 039-list-item-named-values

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

## 040-multiline-list-item

```text
- "
	line 1
	line 2
	"
	note: x
- b

```

## 041-value-list

```text
tags: [red, blue]

```

## 042-value-list-empty

```text
none: []
x: [ ]

```

## 043-value-list-items

```text
mix: [New York, "Tokyo, Japan", "", say "hi"]

```

## 044-value-list-nested

```text
m: [[1, 2], [3, 4], []]

```

## 045-value-list-in-item

```text
m:
	- [1, 2]
	- x

```

## 046-value-list-not-named

```text
a: [color: blue, stop!, k:]
b:
	- [x: 1]

```

## 047-top-level-blocks

```text
abc: d
efg: c
- a
- b
def: g

```

## 048-top-level-blocks-list-first

```text
- a
x: 1
- b

```

## 049-top-level-blocks-with-children

```text
- a
	n: 1
x:
	- b
- c

```

## 050-top-level-blocks-blank-and-comment

```text
a: 1

- x
# c
- y

b: 2
# c

c: 3

```

## 051-sample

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

## 052-quoted-names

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

## 053-list-item-names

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

## 054-names-symbols

```text
runs-on: 1
depends_on: 2
$ref: 3
a.b: 4
-x: 5
a"b: 6

```

## 055-names-colon-inside

```text
a:b: 1
a:b:c: 2
a:b!

```

## 056-names-bang-inside

```text
a!b!
a!: 1
a!!

```

## 057-names-then-whitespace

```text
name  : value
closed !
"a b" : 1
"flag" !

```

## 058-names-dash

```text
-: 1
-!

```

## 059-quoted-names-empty

```text
"": 1
""!

```

## 060-tab-after-colon

```text
a:	b
c:	 	d

```

## 061-list-tab-after-dash

```text
-	a
- k:	v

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

## 013-not-a-node-quoted-name-no-colon

```text
"a"b: 1

```

## 014-not-a-node-space-in-name

```text
a b: c

```

## 015-not-a-node-star

```text
* item

```

## 016-no-space-after-colon

```text
a:1

```

## 018-no-space-after-dash

```text
-a

```

## 019-no-children

```text
title:
b: 1

```

## 020-no-children-eof

```text
a: 1
title:

```

## 021-item-named-no-children

```text
- group:
- b

```

## 022-text-after-bang

```text
a! x

```

## 023-child-of-bang

```text
a!
	b: 1

```

## 024-item-named-child-of-bang

```text
- stop!
	x: 1

```

## 025-empty-item

```text
-

```

## 027-item-in-item

```text
l:
	- a
	- - b

```

## 028-item-in-item-bare

```text
- -

```

## 029-mixed-name-then-item

```text
a: x
	b: 1
	- c

```

## 030-mixed-item-then-name

```text
a:
	- b
	c: 1

```

## 031-unclosed-quote-escaped

```text
a: "abc\"

```

## 032-unclosed-quote-eof

```text
a: "

```

## 033-unclosed-quote-eof-after-lines

```text
x: 1
a: "
	x


```

## 034-unclosed-quote-shallow-close

```text
a: "
	x
"

```

## 035-unclosed-quote-shallow-node

```text
a: "
	x
b: 1

```

## 036-unclosed-quote-shallow-comment

```text
a: "
	x
# c
	"

```

## 037-unclosed-quote-aligned-with-spaces

```text
a: "
   x
   "

```

## 038-unclosed-quote-nested

```text
s:
	a: "
	x
	"

```

## 039-item-named-unclosed-quote

```text
- text: "
	a
- b

```

## 040-bare-quote

```text
a: "yes" and "no"

```

## 041-bare-quote-multiline

```text
a: "
	say "hi"
	"

```

## 042-bare-quote-deeper-close

```text
a: "
	x
		"
	"

```

## 043-bad-escape

```text
a: "C:\Users"

```

## 044-bad-escape-empty

```text
a: "\u{}"

```

## 045-bad-escape-too-long

```text
a: "\u{0000041}"

```

## 046-bad-escape-too-large

```text
a: "\u{110000}"

```

## 047-bad-escape-surrogate

```text
a: "\u{D800}"

```

## 048-bad-escape-multiline

```text
a: "
	x
	C:\Users
	"

```

## 049-bad-escape-multiline-line-end

```text
a: "
	x\
	"

```

## 050-list-empty-item

```text
a: [x, , y]

```

## 051-list-trailing-comma

```text
a: [x, y,]

```

## 052-list-bracket-in-item

```text
a: [x[y, z]

```

## 053-list-bracket-unclosed

```text
a: [[x]

```

## 054-list-bracket

```text
a: [todo] later [done]

```

## 055-list-junk-after-quoted

```text
a: ["a" b]

```

## 056-list-junk-after-nested

```text
a: [[1] 2]

```

## 057-child-of-value-list

```text
a: [x]
	b: 1

```

## 058-item-named-child-of-value-list

```text
- tags: [a]
	x: 1

```

## 059-too-nested-tabs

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

## 060-too-nested-value-list

```text
a: [[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[x]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]

```

## 062-unclosed-quote-name

```text
"abc: 1

```

## 063-bad-escape-name

```text
"a\q": 1

```

## 064-no-space-after-quoted-name

```text
"a b":1

```

## 065-not-a-node-bracket-name

```text
[a]: 1

```

## 066-not-a-node-brace-name

```text
{a}: 1

```

## 067-not-a-node-empty-name

```text
: 1

```

## 068-not-a-node-space-before-bang

```text
a b!

```

## 069-not-a-node-text-after-quoted-name

```text
"a" x: 1

```

## 070-empty-item-tab

```text
-	

```

## 071-no-space-colon-inside

```text
http://example.com

```

## 072-after-bang-words

```text
Hello world! again

```

