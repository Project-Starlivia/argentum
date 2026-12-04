// What each kind of error points at, shown the way a person sees it: the line
// and the marks under it.

///|
/// The error that reading `input` gives.
fn diagnostic(input : String) -> @argentum.Diagnostic raise {
  try @argentum.parse(input) catch {
    @argentum.ParseError(found) => found
  } noraise {
    _ => fail("expected an error")
  }
}

///|
/// The error that reading `input` gives, with the line it points at.
fn rendered(input : String) -> String raise {
  diagnostic(input).render(input)
}

///|
test "error: after-bang" {
  // TextAfterBang
  inspect(
    rendered("a! x"),
    content=(
      #|error[after-bang]: text after `name!`
      #| --> 1:4
      #|  |
      #|1 | a! x
      #|  |    ^
      #|  = help: `name!` has no value; write `name: value` to give one
      #|
    ),
  )
  inspect(
    rendered("Hello world! again"),
    content=(
      #|error[after-bang]: text after `name!`
      #| --> 1:14
      #|  |
      #|1 | Hello world! again
      #|  |              ^^^^^
      #|  = help: `name!` has no value; write `name: value` to give one
      #|
    ),
  )
  inspect(
    rendered("\"a\"! x"),
    content=(
      #|error[after-bang]: text after `name!`
      #| --> 1:6
      #|  |
      #|1 | "a"! x
      #|  |      ^
      #|  = help: `name!` has no value; write `name: value` to give one
      #|
    ),
  )
}

///|
test "error: bad-char" {
  assert_true(
    diagnostic("a: x\u{1}y")
    is {
      code: BadChar,
      span: { start: { line: 1, column: 5, }, end: { line: 1, column: 6, }, },
      ..
    },
  )
  assert_true(
    diagnostic("a\rb: 1")
    is {
      code: BadChar,
      span: { start: { line: 1, column: 2, }, end: { line: 1, column: 3, }, },
      ..
    },
  )
  // Half of a surrogate pair is not a character.
  let lone = StringBuilder()
  lone.write_string("a: 1\nb: ")
  lone.write_char((0xDC00).unsafe_to_char())
  assert_true(
    diagnostic(lone.to_string())
    is {
      code: BadChar,
      span: { start: { line: 2, column: 4, }, end: { line: 2, column: 5, }, },
      help: None,
      ..
    },
  )
  // The same at the start of a line, which once stopped the parser.
  let first = StringBuilder()
  first.write_string("a: 1\n")
  first.write_char((0xDC00).unsafe_to_char())
  first.write_string("b: 2")
  assert_true(
    diagnostic(first.to_string())
    is {
      code: BadChar,
      span: { start: { line: 2, column: 1, }, end: { line: 2, column: 2, }, },
      ..
    },
  )
}

///|
test "error: empty-list-object" {
  // NothingAfterDash
  inspect(
    rendered("-"),
    content=(
      #|error[empty-list-object]: nothing after `-`
      #| --> 1:1
      #|  |
      #|1 | -
      #|  | ^
      #|  = help: write `- value`; the empty string is `- ""`
      #|
    ),
  )
  inspect(
    rendered("-\t"),
    content=(
      #|error[empty-list-object]: nothing after `-`
      #| --> 1:1
      #|  |
      #|1 | -	
      #|  | ^
      #|  = help: write `- value`; the empty string is `- ""`
      #|
    ),
  )
}

///|
test "error: indent-deep" {
  // TabsTooDeep
  inspect(
    rendered("a:\n\t\t\tb: 1"),
    content=(
      #|error[indent-deep]: 2 tab(s) too deep
      #| --> 2:2
      #|  |
      #|2 | 			b: 1
      #|  | 	^^
      #|  = help: a line can be at most one tab deeper than the line before it
      #|
    ),
  )
  inspect(
    rendered("\ta: 1"),
    content=(
      #|error[indent-deep]: 1 tab(s) too deep
      #| --> 1:1
      #|  |
      #|1 | 	a: 1
      #|  | ^
      #|  = help: a line can be at most one tab deeper than the line before it
      #|
    ),
  )
}

///|
test "error: a line has at most 128 tabs" {
  assert_true(@argentum.parse(stairs(129)) is [_])
  assert_true(is_too_many_tabs(diagnostic(stairs(130))))
}

///|
test "error: an inline list is nested at most 128 deep" {
  assert_true(@argentum.parse(brackets(128)) is [_])
  assert_true(is_too_many_brackets(diagnostic(brackets(129))))
}

///|
test "error: far past the limit, it is the same error and not a crash" {
  assert_true(is_too_many_tabs(diagnostic(stairs(3000))))
  assert_true(is_too_many_brackets(diagnostic(brackets(100000))))
}

///|
test "error: tabs and inline lists are counted apart" {
  let both = StringBuilder()
  both.write_string(stairs(129))
  both.write_string("\t".repeat(128))
  both.write_string("b: ")
  both.write_string("[".repeat(128) + "]".repeat(128))
  assert_true(@argentum.parse(both.to_string()) is [_])
}

///|
test "error: inline objects are nested at most 128 deep" {
  assert_true(@argentum.parse(braces(128)) is [_])
  // The 129th `{`: each `{x: ` is four columns, after the three of `a: `.
  assert_true(
    diagnostic(braces(129))
    is {
      code: InlineLimit,
      span: {
        start: { line: 1, column: 516, },
        end: { line: 1, column: 517, },
      },
      ..
    },
  )
}

///|
test "error: indent-space" {
  // SpaceIndent
  inspect(
    rendered("a: 1\n  b: 2"),
    content=(
      #|error[indent-space]: a space in the indentation
      #| --> 2:1
      #|  |
      #|2 |   b: 2
      #|  | ^^
      #|  = help: indent with tabs
      #|
    ),
  )
  inspect(
    rendered("x:\n\t  y: 1"),
    content=(
      #|error[indent-space]: a space in the indentation
      #| --> 2:2
      #|  |
      #|2 | 	  y: 1
      #|  | 	^^
      #|  = help: indent with tabs
      #|
    ),
  )
  inspect(
    rendered("\u{FEFF}  a: 1"),
    content=(
      #|error[indent-space]: a space in the indentation
      #| --> 1:1
      #|  |
      #|1 |   a: 1
      #|  | ^^
      #|  = help: indent with tabs
      #|
    ),
  )
}

///|
test "error: inline-bracket" {
  // BracketInInlineListValue
  inspect(
    rendered("a: [x[y]]"),
    content=(
      #|error[inline-bracket]: `[` in a value of an inline list
      #| --> 1:6
      #|  |
      #|1 | a: [x[y]]
      #|  |      ^
      #|  = help: quote the value
      #|
    ),
  )
  // BracketInInlineObjectsValue
  inspect(
    rendered("a: {x: y{z}"),
    content=(
      #|error[inline-bracket]: `{` in a value of inline objects
      #| --> 1:9
      #|  |
      #|1 | a: {x: y{z}
      #|  |         ^
      #|  = help: quote the value
      #|
    ),
  )
  // BracketInPairName
  inspect(
    rendered("a: {[x]: 1}"),
    content=(
      #|error[inline-bracket]: `[` in a name of inline objects
      #| --> 1:5
      #|  |
      #|1 | a: {[x]: 1}
      #|  |     ^
      #|  = help: quote the name
      #|
    ),
  )
  // InlineListNotClosed
  inspect(
    rendered("a: [[x]"),
    content=(
      #|error[inline-bracket]: the inline list is not closed
      #| --> 1:4
      #|  |
      #|1 | a: [[x]
      #|  |    ^^^^
      #|  = help: add `]`, or quote the value if it is not an inline list
      #|
    ),
  )
  // InlineObjectsNotClosed
  inspect(
    rendered("a: {x: {y: 1}"),
    content=(
      #|error[inline-bracket]: the inline objects are not closed
      #| --> 1:4
      #|  |
      #|1 | a: {x: {y: 1}
      #|  |    ^^^^^^^^^^
      #|  = help: add `}`, or quote the value if it is not inline objects
      #|
    ),
  )
  // TextAfterInlineList
  inspect(
    rendered("a: [todo] later [done]"),
    content=(
      #|error[inline-bracket]: text after the inline list
      #| --> 1:11
      #|  |
      #|1 | a: [todo] later [done]
      #|  |           ^^^^^^^^^^^^
      #|  = help: quote the value if it is not an inline list
      #|
    ),
  )
  // TextAfterInlineObjects
  inspect(
    rendered("a: {x: 1} {y: 2}"),
    content=(
      #|error[inline-bracket]: text after the inline objects
      #| --> 1:11
      #|  |
      #|1 | a: {x: 1} {y: 2}
      #|  |           ^^^^^^
      #|  = help: quote the value if it is not inline objects
      #|
    ),
  )
}

///|
test "error: inline-empty" {
  // EmptyInlineValue
  inspect(
    rendered("a: [x, , y]"),
    content=(
      #|error[inline-empty]: empty value in an inline list
      #| --> 1:8
      #|  |
      #|1 | a: [x, , y]
      #|  |        ^
      #|  = help: write `""` for an empty string
      #|
    ),
  )
  inspect(
    rendered("a: [x,]"),
    content=(
      #|error[inline-empty]: empty value in an inline list
      #| --> 1:7
      #|  |
      #|1 | a: [x,]
      #|  |       ^
      #|  = help: write `""` for an empty string
      #|
    ),
  )
  // EmptyPair
  inspect(
    rendered("a: {x: 1, , y: 2}"),
    content=(
      #|error[inline-empty]: empty pair in inline objects
      #| --> 1:11
      #|  |
      #|1 | a: {x: 1, , y: 2}
      #|  |           ^
      #|  = help: write `name: value` or `name!` between the `,`
      #|
    ),
  )
}

///|
test "error: inline-junk" {
  // JunkInInlineList
  inspect(
    rendered("a: [\"x\" yz, w]"),
    content=(
      #|error[inline-junk]: text after a quoted value, an inline list, or inline objects
      #| --> 1:9
      #|  |
      #|1 | a: ["x" yz, w]
      #|  |         ^^
      #|  = help: only `,` or `]` can follow it
      #|
    ),
  )
  // JunkInInlineObjects
  inspect(
    rendered("a: {x: \"y\" z}"),
    content=(
      #|error[inline-junk]: text after a quoted value, an inline list, or inline objects
      #| --> 1:12
      #|  |
      #|1 | a: {x: "y" z}
      #|  |            ^
      #|  = help: only `,` or `}` can follow it
      #|
    ),
  )
}

///|
test "error: nested-after-bang" {
  // LineBelowBang
  inspect(
    rendered("a!\n\tb: 1"),
    content=(
      #|error[nested-after-bang]: a line below `name!`
      #| --> 2:2
      #|  |
      #|2 | 	b: 1
      #|  | 	^^^^
      #|  = help: `name!` has nothing below it; write `name:` to put lines below
      #|
    ),
  )
}

///|
test "error: nested-none" {
  // NothingNested
  inspect(
    rendered("x: 1\na:\nb: 2"),
    content=(
      #|error[nested-none]: `a:` has nothing below it
      #| --> 2:1
      #|  |
      #|2 | a:
      #|  | ^^
      #|  = help: write `a!` if there is nothing
      #|
    ),
  )
  inspect(
    rendered("x:\n\tab:"),
    content=(
      #|error[nested-none]: `ab:` has nothing below it
      #| --> 2:2
      #|  |
      #|2 | 	ab:
      #|  | 	^^^
      #|  = help: write `ab!` if there is nothing
      #|
    ),
  )
  inspect(
    rendered("- group:\n- b"),
    content=(
      #|error[nested-none]: `group:` has nothing below it
      #| --> 1:3
      #|  |
      #|1 | - group:
      #|  |   ^^^^^^
      #|  = help: write `group!` if there is nothing
      #|
    ),
  )
}

///|
test "error: no-space" {
  // NoSpaceAfterColon
  inspect(
    rendered("a:1"),
    content=(
      #|error[no-space]: no whitespace after `:`
      #| --> 1:3
      #|  |
      #|1 | a:1
      #|  |   ^
      #|  = help: write `name: value`
      #|
    ),
  )
  inspect(
    rendered("http://example.com"),
    content=(
      #|error[no-space]: no whitespace after `:`
      #| --> 1:6
      #|  |
      #|1 | http://example.com
      #|  |      ^
      #|  = help: write `name: value`
      #|
    ),
  )
  inspect(
    rendered("\"a b\":1"),
    content=(
      #|error[no-space]: no whitespace after `:`
      #| --> 1:7
      #|  |
      #|1 | "a b":1
      #|  |       ^
      #|  = help: write `name: value`
      #|
    ),
  )
  // NoSpaceAfterDash
  inspect(
    rendered("-red"),
    content=(
      #|error[no-space]: no whitespace after `-`
      #| --> 1:2
      #|  |
      #|1 | -red
      #|  |  ^
      #|  = help: write `- value`
      #|
    ),
  )
}

///|
test "error: not-an-object" {
  // NameStartsWith
  inspect(
    rendered("[a]: 1"),
    content=(
      #|error[not-an-object]: a name cannot start with `[`
      #| --> 1:1
      #|  |
      #|1 | [a]: 1
      #|  | ^
      #|  = help: quote the name, as in `"[x]": 1`
      #|
    ),
  )
  inspect(
    rendered("{a}: 1"),
    content=(
      #|error[not-an-object]: a name cannot start with `{`
      #| --> 1:1
      #|  |
      #|1 | {a}: 1
      #|  | ^
      #|  = help: quote the name, as in `"[x]": 1`
      #|
    ),
  )
  // NoColonOrBang
  inspect(
    rendered("abc"),
    content=(
      #|error[not-an-object]: no `:` or `!` after the name
      #| --> 1:1
      #|  |
      #|1 | abc
      #|  | ^^^
      #|  = help: write `name: value`, `name:`, or `name!`
      #|
    ),
  )
  inspect(
    rendered("* x"),
    content=(
      #|error[not-an-object]: no `:` or `!` after the name
      #| --> 1:1
      #|  |
      #|1 | * x
      #|  | ^^^
      #|  = help: write `name: value`, `name:`, or `name!`
      #|
    ),
  )
  inspect(
    rendered("\"a b\""),
    content=(
      #|error[not-an-object]: no `:` or `!` after the name
      #| --> 1:1
      #|  |
      #|1 | "a b"
      #|  | ^^^^^
      #|  = help: write `name: value`, `name:`, or `name!`
      #|
    ),
  )
  // NoColonOrBangAfterQuoted
  inspect(
    rendered("\"a b\" c"),
    content=(
      #|error[not-an-object]: no `:` or `!` after the name
      #| --> 1:7
      #|  |
      #|1 | "a b" c
      #|  |       ^
      #|  = help: only whitespace can be between the closing `"` and the `:` or `!`
      #|
    ),
  )
  inspect(
    rendered("\"a\" x: 1"),
    content=(
      #|error[not-an-object]: no `:` or `!` after the name
      #| --> 1:5
      #|  |
      #|1 | "a" x: 1
      #|  |     ^
      #|  = help: only whitespace can be between the closing `"` and the `:` or `!`
      #|
    ),
  )
  // NoColonOrBangInPair
  inspect(
    rendered("a: {x, y: 1}"),
    content=(
      #|error[not-an-object]: no `:` or `!` after the name
      #| --> 1:5
      #|  |
      #|1 | a: {x, y: 1}
      #|  |     ^
      #|  = help: in inline objects, write `name: value` or `name!`
      #|
    ),
  )
  // NoNameBefore
  inspect(
    rendered(": 1"),
    content=(
      #|error[not-an-object]: no name before `:`
      #| --> 1:1
      #|  |
      #|1 | : 1
      #|  | ^
      #|  = help: the empty name is written `""`
      #|
    ),
  )
  inspect(
    rendered("!"),
    content=(
      #|error[not-an-object]: no name before `!`
      #| --> 1:1
      #|  |
      #|1 | !
      #|  | ^
      #|  = help: the empty name is written `""`
      #|
    ),
  )
  // NoPairValue
  inspect(
    rendered("a: {x: }"),
    content=(
      #|error[not-an-object]: no value after `:`
      #| --> 1:5
      #|  |
      #|1 | a: {x: }
      #|  |     ^^
      #|  = help: inside brackets, a name without a value is written `name!`
      #|
    ),
  )
  // WhitespaceInName
  inspect(
    rendered("ab c: 1"),
    content=(
      #|error[not-an-object]: whitespace in the name
      #| --> 1:3
      #|  |
      #|1 | ab c: 1
      #|  |   ^
      #|  = help: quote the name, as in `"a b": 1`
      #|
    ),
  )
  inspect(
    rendered("a b!"),
    content=(
      #|error[not-an-object]: whitespace in the name
      #| --> 1:2
      #|  |
      #|1 | a b!
      #|  |  ^
      #|  = help: quote the name, as in `"a b": 1`
      #|
    ),
  )
}

///|
test "error: quote-bare" {
  // QuoteInsideQuotes
  inspect(
    rendered("a: \"a\"b\""),
    content=(
      #|error[quote-bare]: `"` inside quotes
      #| --> 1:6
      #|  |
      #|1 | a: "a"b"
      #|  |      ^
      #|  = help: write `\"`
      #|
    ),
  )
  inspect(
    rendered("a: \"\n\tsay \"hi\"\n\t\""),
    content=(
      #|error[quote-bare]: `"` inside quotes
      #| --> 2:6
      #|  |
      #|2 | 	say "hi"
      #|  | 	    ^
      #|  = help: write `\"`
      #|
    ),
  )
}

///|
test "error: quote-escape" {
  // NothingAfterBackslash
  inspect(
    rendered("a: \"\n\tx\\\n\t\""),
    content=(
      #|error[quote-escape]: nothing after `\`
      #| --> 2:3
      #|  |
      #|2 | 	x\
      #|  | 	 ^
      #|  = help: write `\\` for a `\`
      #|
    ),
  )
  // NotUnicodeEscape
  inspect(
    rendered("a: \"\\u{110000}\""),
    content=(
      #|error[quote-escape]: not a `\u{…}` escape
      #| --> 1:5
      #|  |
      #|1 | a: "\u{110000}"
      #|  |     ^^^^^^^^^^
      #|  = help: write 1 to 6 hex digits of a Unicode scalar value, as in `\u{1F600}`
      #|
    ),
  )
  inspect(
    rendered("a: \"\\u{}\""),
    content=(
      #|error[quote-escape]: not a `\u{…}` escape
      #| --> 1:5
      #|  |
      #|1 | a: "\u{}"
      #|  |     ^^^^
      #|  = help: write 1 to 6 hex digits of a Unicode scalar value, as in `\u{1F600}`
      #|
    ),
  )
  inspect(
    rendered("a: \"\\u12\""),
    content=(
      #|error[quote-escape]: not a `\u{…}` escape
      #| --> 1:5
      #|  |
      #|1 | a: "\u12"
      #|  |     ^^
      #|  = help: write 1 to 6 hex digits of a Unicode scalar value, as in `\u{1F600}`
      #|
    ),
  )
  // UnknownEscape
  inspect(
    rendered("\"a\\q\": 1"),
    content=(
      #|error[quote-escape]: unknown escape `\q`
      #| --> 1:3
      #|  |
      #|1 | "a\q": 1
      #|  |   ^^
      #|  = help: the escapes are `\\`, `\"`, `\n`, `\t`, and `\u{…}`
      #|
    ),
  )
  inspect(
    rendered("a: \"C:\\Users\""),
    content=(
      #|error[quote-escape]: unknown escape `\U`
      #| --> 1:7
      #|  |
      #|1 | a: "C:\Users"
      #|  |       ^^
      #|  = help: the escapes are `\\`, `\"`, `\n`, `\t`, and `\u{…}`
      #|
    ),
  )
}

///|
test "error: quote-unclosed" {
  // ClosingQuoteEscaped
  inspect(
    rendered("a: \"x\\\""),
    content=(
      #|error[quote-unclosed]: the closing `"` is escaped
      #| --> 1:6
      #|  |
      #|1 | a: "x\"
      #|  |      ^^
      #|  = help: write `\\` for a `\` at the end
      #|
    ),
  )
  // MultilineNotClosedAtEnd
  inspect(
    rendered("x: 1\na: \"\n\tx"),
    content=(
      #|error[quote-unclosed]: the multi-line value is not closed
      #| --> 2:4
      #|  |
      #|2 | a: "
      #|  |    ^
      #|  = help: close it with a line of only `"`, one tab deeper than this line
      #|
    ),
  )
  // MultilineNotClosedBy
  inspect(
    rendered("a: \"\n\tx\nb: 1"),
    content=(
      #|error[quote-unclosed]: the multi-line value is not closed
      #| --> 3:1
      #|  |
      #|3 | b: 1
      #|  | ^^^^
      #|  = help: its lines are at least 1 tab(s) deep, and it ends with a line of only `"`
      #|
    ),
  )
  // NameNotClosed
  inspect(
    rendered("\"abc: 1"),
    content=(
      #|error[quote-unclosed]: the name has no closing `"`
      #| --> 1:1
      #|  |
      #|1 | "abc: 1
      #|  | ^^^^^^^
      #|  = help: write `"name": value`
      #|
    ),
  )
  // QuoteInInlineListNotClosed
  inspect(
    rendered("a: [\"x]"),
    content=(
      #|error[quote-unclosed]: a quote in an inline list is not closed
      #| --> 1:5
      #|  |
      #|1 | a: ["x]
      #|  |     ^^^
      #|  = help: close it with `"`
      #|
    ),
  )
  // QuoteInInlineObjectsNotClosed
  inspect(
    rendered("a: {x: \"y}"),
    content=(
      #|error[quote-unclosed]: a quote in inline objects is not closed
      #| --> 1:8
      #|  |
      #|1 | a: {x: "y}
      #|  |        ^^^
      #|  = help: close it with `"`
      #|
    ),
  )
}

///|
test "error: lines can be below an inline list and below inline objects" {
  assert_true(@argentum.parse("a: [x]\n\tb: 1") is [{ children: Some(_), .. }])
  assert_true(
    @argentum.parse("a: {x: 1}\n\tb: 1") is [{ children: Some(_), .. }],
  )
}

///|
test "error: the earlier line is reported" {
  // `a:` has nothing below it, whatever line 2 is.
  inspect(
    rendered("a:\nB: 1"),
    content=(
      #|error[nested-none]: `a:` has nothing below it
      #| --> 1:1
      #|  |
      #|1 | a:
      #|  | ^^
      #|  = help: write `a!` if there is nothing
      #|
    ),
  )
  inspect(
    rendered("- a:\n- - b"),
    content=(
      #|error[nested-none]: `a:` has nothing below it
      #| --> 1:3
      #|  |
      #|1 | - a:
      #|  |   ^^
      #|  = help: write `a!` if there is nothing
      #|
    ),
  )
}

///|
test "error: shown as one line" {
  inspect(
    diagnostic("a: 1\n  b: 2"),
    content=(
      #|line 2, column 1: a space in the indentation (indent-space)
    ),
  )
}

// What follows cannot be shown as text: characters that are not printed, and
// lines too long to read. The place is given as numbers. A column counts
// UTF-16 code units from 1, and `end` is the first column after the error.

///|
test "error: an emoji is two columns" {
  assert_true(
    diagnostic("a: 😀\u{1}")
    is {
      code: BadChar,
      span: { start: { line: 1, column: 6, }, end: { line: 1, column: 7, }, },
      ..
    },
  )
  assert_true(
    diagnostic("a: \"\\😀\"")
    is {
      code: QuoteEscape,
      span: { start: { line: 1, column: 5, }, end: { line: 1, column: 8, }, },
      ..
    },
  )
}

///|
test "error: a jump of more than one tab is indent-deep, whatever the depth" {
  assert_true(
    diagnostic("a:\n" + "\t".repeat(200) + "b: 1")
    is {
      code: IndentDeep,
      span: { start: { line: 2, column: 2, }, end: { line: 2, column: 201, }, },
      ..
    },
  )
}

///|
test "error: shown with the path of the file, and as one line" {
  let input = "a: {x: }"
  inspect(
    diagnostic(input).render(input, path="shop.ag"),
    content=(
      #|error[not-an-object]: no value after `:`
      #| --> shop.ag:1:5
      #|  |
      #|1 | a: {x: }
      #|  |     ^^
      #|  = help: inside brackets, a name without a value is written `name!`
      #|
    ),
  )
  try @argentum.parse(input) catch {
    @argentum.ParseError(_) as error => {
      inspect(
        error,
        content="line 1, column 5: no value after `:` (not-an-object)",
      )
      inspect(
        error.render(input),
        content=(
          #|error[not-an-object]: no value after `:`
          #| --> 1:5
          #|  |
          #|1 | a: {x: }
          #|  |     ^^
          #|  = help: inside brackets, a name without a value is written `name!`
          #|
        ),
      )
    }
  } noraise {
    _ => fail("expected an error")
  }
}

///|
test "error: a tree that cannot be written says why" {
  let document : @argentum.Document = [
    { name: Some("a"), value: Raw(Null), children: Some([]), },
  ]
  try @argentum.stringify(document) catch {
    error => inspect(error, content="children with nothing in them")
  } noraise {
    _ => fail("expected an error")
  }
}

///|
/// `a: {x: {x: … 1}}` with `depth` braces.
fn braces(depth : Int32) -> String {
  "a: " + "{x: ".repeat(depth) + "1" + "}".repeat(depth)
}

///|
/// `lines` lines, each one tab deeper than the one before: the first has no
/// tab, the last has `lines - 1`.
fn stairs(lines : Int32) -> String {
  let out = StringBuilder()
  for i in 0..<lines {
    for _ in 0..<i {
      out.write_char('\t')
    }
    out.write_string(if i == lines - 1 { "a: 1\n" } else { "a:\n" })
  }
  out.to_string()
}

///|
/// `a: [[…]]` with `depth` brackets.
fn brackets(depth : Int32) -> String {
  "a: " + "[".repeat(depth) + "]".repeat(depth)
}

///|
/// The 130th line: all of its 129 tabs.
fn is_too_many_tabs(found : @argentum.Diagnostic) -> Bool {
  found
  is {
    code: IndentLimit,
    span: {
      start: { line: 130, column: 1, },
      end: { line: 130, column: 130, },
    },
    ..
  }
}

///|
/// The 129th `[`, which is at column 132.
fn is_too_many_brackets(found : @argentum.Diagnostic) -> Bool {
  found
  is {
    code: InlineLimit,
    span: { start: { line: 1, column: 132, }, end: { line: 1, column: 133, }, },
    ..
  }
}

///|
/// `before`, the character with the code `code`, and `after`.
fn with_code(before : String, code : Int32, after : String) -> String {
  let out = StringBuilder()
  out.write_string(before)
  out.write_char(code.unsafe_to_char())
  out.write_string(after)
  out.to_string()
}

///|
test "error: what cannot be written directly, shown as one line" {
  // ControlChar
  inspect(
    diagnostic(with_code("a: x", 0x01, "y")),
    content="line 1, column 5: control character U+0001 (bad-char)",
  )
  inspect(
    diagnostic(with_code("a: x", 0x85, "y")),
    content="line 1, column 5: control character U+0085 (bad-char)",
  )
  // HalfPair
  inspect(
    diagnostic(with_code("a: x", 0xDC00, "")),
    content="line 1, column 5: half of a surrogate pair, U+DC00 (bad-char)",
  )
  // LateByteOrderMark
  inspect(
    diagnostic(with_code("a: 1\n", 0xFEFF, "b: 2")),
    content="line 2, column 1: U+FEFF after the first character (bad-char)",
  )
  // NotACharacter
  inspect(
    diagnostic(with_code("a: x", 0xFFFE, "")),
    content="line 1, column 5: U+FFFE is not a character (bad-char)",
  )
  // The first character of a text is not counted, and is not an error.
  assert_true(@argentum.parse(with_code("", 0xFEFF, "a: 1")) is [_])
}

///|
test "error: brackets over lines" {
  // BracketsNotClosed, at the end of the document
  inspect(
    rendered("a: {\n\tx: 1"),
    content=(
      #|error[inline-bracket]: the `{` is not closed
      #| --> 1:4
      #|  |
      #|1 | a: {
      #|  |    ^
      #|  = help: close it with a line of only `}`, one tab deeper than the line that opened it
      #|
    ),
  )
  // BracketsNotClosed, before a line with fewer tabs
  inspect(
    rendered("a: [\n\tx\nb: 1"),
    content=(
      #|error[inline-bracket]: the `[` is not closed
      #| --> 3:1
      #|  |
      #|3 | b: 1
      #|  | ^^^^
      #|  = help: close it with a line of only `]`, one tab deeper than the line that opened it
      #|
    ),
  )
  // ListObjectInBraces
  inspect(
    rendered("a: {\n\t- y\n\t}"),
    content=(
      #|error[not-an-object]: a list object inside `{`
      #| --> 2:2
      #|  |
      #|2 | 	- y
      #|  | 	^^^
      #|  = help: inside `{`, every line has a name; open with `[` for a list
      #|
    ),
  )
  // The lines after the closing bracket can be one tab deeper than the line
  // that opened the brackets, and no more.
  inspect(
    diagnostic("a: {\n\t}\n\t\tb: 1"),
    content="line 3, column 2: 1 tab(s) too deep (indent-deep)",
  )
}
