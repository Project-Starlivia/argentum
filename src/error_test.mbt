// Where an error points, and how it is shown. The expected places are counted
// by hand from the input: `column` and `length` are in UTF-16 code units, from
// 1. A tab is one unit.

///|
/// The place of the error that reading `input` gives, as
/// "code line:column+length".
fn place(input : String) -> String {
  try @argentum.parse(input) catch {
    @argentum.ParseError(found) => placed(found)
  } noraise {
    _ => "no error"
  }
}

///|
/// "code line:column+length". Every span is inside one line.
fn placed(found : @argentum.Diagnostic) -> String {
  let { start, end, } = found.span
  if start.line != end.line {
    return "\{found.code} from line \{start.line} to line \{end.line}"
  }
  "\{found.code} \{start.line}:\{start.column}+\{end.column - start.column}"
}

///|
test "error: the place of each kind of error" {
  // bad-char: the character
  assert_eq(place("a: x\u{1}y"), "bad-char 1:5+1")
  assert_eq(place("a\rb: 1"), "bad-char 1:2+1")
  // space: the spaces in the indentation
  assert_eq(place("a: 1\n  b: 2"), "space 2:1+2")
  assert_eq(place("x:\n\t  y: 1"), "space 2:2+2")
  assert_eq(place("\u{FEFF}  a: 1"), "space 1:1+2")
  // too-deep: the tabs that are too many
  assert_eq(place("a:\n\t\t\tb: 1"), "too-deep 2:2+2")
  assert_eq(place("\ta: 1"), "too-deep 1:1+1")
  // not-a-node: what cannot start a line, or the name that nothing follows
  assert_eq(place("Abc: 1"), "not-a-node 1:1+1")
  assert_eq(place("ab c: 1"), "not-a-node 1:3+1")
  assert_eq(place("abc"), "not-a-node 1:1+3")
  // no-space: what comes right after `:` or `-`
  assert_eq(place("a:1"), "no-space 1:3+1")
  assert_eq(place("-red"), "no-space 1:2+1")
  // no-children: the name and its `:`
  assert_eq(place("x: 1\na:\nb: 2"), "no-children 2:1+2")
  assert_eq(place("x:\n\tab:"), "no-children 2:2+3")
  assert_eq(place("- group:\n- b"), "no-children 1:3+6")
  // after-bang: the text after `!`, or the line below
  assert_eq(place("a! x"), "after-bang 1:4+1")
  assert_eq(place("a!xy"), "after-bang 1:3+2")
  assert_eq(place("a!\n\tb: 1"), "after-bang 2:2+4")
  // empty-item: the `-`
  assert_eq(place("-"), "empty-item 1:1+1")
  assert_eq(place("-!"), "empty-item 1:1+2")
  // item-in-item: the second `-`
  assert_eq(place("- - a"), "item-in-item 1:3+1")
  assert_eq(place("x:\n\t- -"), "item-in-item 2:4+1")
  // mixed: the line that does not fit
  assert_eq(place("x:\n\ta: 1\n\t- b"), "mixed 3:2+3")
  // At the top level the two kinds can follow each other.
  assert_eq(place("a: 1\n- b\nc: 2"), "no error")
  assert_eq(place("x:\n\t- b\n\ta: 1"), "mixed 3:2+4")
  // unclosed-quote: the escaped `"`, the line that is not deep enough, or the
  // opening `"` when the file ends
  assert_eq(place("a: \"x\\\""), "unclosed-quote 1:6+2")
  assert_eq(place("a: \"\n\tx\nb: 1"), "unclosed-quote 3:1+4")
  assert_eq(place("x: 1\na: \"\n\tx"), "unclosed-quote 2:4+1")
  assert_eq(place("a: [\"x]"), "unclosed-quote 1:5+3")
  // bare-quote: the `"`
  assert_eq(place("a: \"a\"b\""), "bare-quote 1:6+1")
  assert_eq(place("a: \"\n\tsay \"hi\"\n\t\""), "bare-quote 2:6+1")
  // bad-escape: the escape
  assert_eq(place("a: \"C:\\Users\""), "bad-escape 1:7+2")
  assert_eq(place("a: \"\\u{110000}\""), "bad-escape 1:5+10")
  assert_eq(place("a: \"\\u{}\""), "bad-escape 1:5+4")
  assert_eq(place("a: \"\\u12\""), "bad-escape 1:5+2")
  assert_eq(place("a: \"\n\tx\\\n\t\""), "bad-escape 2:3+1")
  // list-empty-item: where the item should be
  assert_eq(place("a: [x, , y]"), "list-empty-item 1:8+1")
  assert_eq(place("a: [x,]"), "list-empty-item 1:7+1")
  // list-bracket: the `[`, the text after the list, or the list that is not closed
  assert_eq(place("a: [x[y]]"), "list-bracket 1:6+1")
  assert_eq(place("a: [todo] later [done]"), "list-bracket 1:11+12")
  assert_eq(place("a: [[x]"), "list-bracket 1:4+4")
  // list-junk: the text up to the next `,` or `]`
  assert_eq(place("a: [\"x\" yz, w]"), "list-junk 1:9+2")
  // child-of-list: the line below
  assert_eq(place("a: [x]\n\tb: 1"), "child-of-list 2:2+4")
  // The earlier line is reported: `a:` has nothing below it, whatever line 2 is.
  assert_eq(place("a:\nB: 1"), "no-children 1:1+2")
  assert_eq(place("- a:\n- - b"), "no-children 1:3+2")
  // A column counts UTF-16 code units: an emoji is two.
  assert_eq(place("a: 😀\u{1}"), "bad-char 1:6+1")
  assert_eq(place("a: \"\\😀\""), "bad-escape 1:5+3")
  // bad-char: half of a surrogate pair, which is not a character
  let lone = StringBuilder()
  lone.write_string("a: 1\nb: ")
  lone.write_char((0xDC00).unsafe_to_char())
  assert_eq(place(lone.to_string()), "bad-char 2:4+1")
  // The same at the start of a line, which once stopped the parser.
  let first = StringBuilder()
  first.write_string("a: 1\n")
  first.write_char((0xDC00).unsafe_to_char())
  first.write_string("b: 2")
  assert_eq(place(first.to_string()), "bad-char 2:1+1")
}

///|
test "error: what is wrong and how to write it are separate" {
  let error = try @argentum.parse("a: \"C:\\Users\"") catch {
    error => Some(error)
  } noraise {
    _ => None
  }
  guard error
    is Some(
      @argentum.ParseError({ code: BadEscape, message, help: Some(help), .. }),
    ) else {
    fail("expected a bad-escape error with help")
  }
  assert_eq(message, "unknown escape `\\U`")
  assert_true(help.contains("\\\\"))
  // Nothing to suggest for half of a character.
  let lone = StringBuilder()
  lone.write_char((0xD800).unsafe_to_char())
  let bad = try @argentum.parse(lone.to_string()) catch {
    error => Some(error)
  } noraise {
    _ => None
  }
  assert_true(
    bad is Some(@argentum.ParseError({ code: BadChar, help: None, .. })),
  )
}

///|
test "error: shown as one line" {
  let shown = try @argentum.parse("a: 1\n  b: 2") catch {
    error => "\{error}"
  } noraise {
    _ => ""
  }
  assert_eq(shown, "line 2, column 1: a space in the indentation (space)")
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
test "error: a line has at most 128 tabs" {
  assert_true(@argentum.parse(stairs(129)) is [Named(_)])
  assert_eq(place(stairs(130)), "too-nested 130:1+129")
}

///|
test "error: a value list is nested at most 128 deep" {
  assert_true(@argentum.parse(brackets(128)) is [Named(_)])
  // The 129th `[` is at column 132.
  assert_eq(place(brackets(129)), "too-nested 1:132+1")
}

///|
test "error: far past the limit, it is the same error and not a crash" {
  assert_eq(place(stairs(3000)), "too-nested 130:1+129")
  assert_eq(place(brackets(100000)), "too-nested 1:132+1")
}

///|
test "error: tabs and value lists are counted apart" {
  let both = StringBuilder()
  both.write_string(stairs(129))
  both.write_string("\t".repeat(128))
  both.write_string("b: ")
  both.write_string("[".repeat(128) + "]".repeat(128))
  assert_true(@argentum.parse(both.to_string()) is [Named(_)])
}

///|
test "error: a jump of more than one tab is too-deep, whatever the depth" {
  assert_eq(place("a:\n" + "\t".repeat(200) + "b: 1"), "too-deep 2:2+199")
}
