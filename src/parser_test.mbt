// What `parse` gives that the cases in tests/ do not say directly: which
// texts are the same tree. The expected trees are written by hand.

///|
fn number_one() -> @argentum.Value {
  Number(Double(1))
}

///|
test "parse: objects in brackets and nested are the same tree" {
  let pos : @argentum.Document = [
    { name: Some("pos"), value: Objects([one("x")]), children: None, },
  ]
  assert_eq(@argentum.parse("pos: {x: 1}"), pos)
  assert_eq(@argentum.parse("pos:\n\tx: 1"), pos)
}

///|
test "parse: objects without a name, in brackets and nested, are the same tree" {
  let l : @argentum.Document = [
    {
      name: Some("l"),
      value: Objects([
        { name: None, value: number_one(), children: None, },
        { name: None, value: String("a"), children: None, },
      ]),
      children: None,
    },
  ]
  assert_eq(@argentum.parse("l: [1, a]"), l)
  assert_eq(@argentum.parse("l:\n\t- 1\n\t- a"), l)
}

///|
test "parse: `- ` before a name is an object without a name that holds it" {
  assert_eq(@argentum.parse("- a: 1"), @argentum.parse("- {a: 1}"))
  assert_eq(
    @argentum.parse("- a: 1\n  b: 1"),
    @argentum.parse("- {a: 1, b: 1}"),
  )
  assert_eq(@argentum.parse("l: [x: 1]"), @argentum.parse("l: {x: 1}"))
  assert_eq(@argentum.parse("l:\n\t- x: 1"), @argentum.parse("l: [{x: 1}]"))
  assert_eq(@argentum.parse("- - a\n  - b"), @argentum.parse("- [a, b]"))
}

///|
test "parse: an object in an inline list is read as after `- `" {
  let l : @argentum.Document = [
    {
      name: Some("l"),
      value: Objects([
        { name: None, value: String("a"), children: None, },
        one("x"),
        { name: Some("y"), value: Null, children: None, },
        { name: Some("z"), value: Objects([one("w")]), children: None, },
      ]),
      children: None,
    },
  ]
  assert_eq(@argentum.parse("l: [a, x: 1, y!, z: {w: 1}]"), l)
  assert_eq(@argentum.parse("l:\n\t- a\n\tx: 1\n\ty!\n\tz: {w: 1}"), l)
  assert_eq(
    @argentum.parse("l: [\"x\": 1, \"y\" !]"),
    @argentum.parse("l: [x: 1, y!]"),
  )
}

///|
test "parse: null on the line with nested lines, and `name:` with nested lines" {
  let x = [one("x")]
  let null_and_children : @argentum.Document = [
    { name: Some("a"), value: Null, children: Some(x), },
  ]
  assert_eq(@argentum.parse("a: null\n\tx: 1"), null_and_children)
  let value_nested : @argentum.Document = [
    { name: Some("a"), value: Objects(x), children: None, },
  ]
  assert_eq(@argentum.parse("a:\n\tx: 1"), value_nested)
}

///|
test "parse: `name!` and `name: null` are the same" {
  assert_eq(@argentum.parse("a!"), @argentum.parse("a: null"))
  assert_eq(@argentum.parse("- a!"), @argentum.parse("- a: null"))
  assert_eq(@argentum.parse("a: {x!}"), @argentum.parse("a: {x: null}"))
  assert_eq(@argentum.parse("a: [x!]"), @argentum.parse("a: [x: null]"))
}

///|
test "parse: objects with and without a name follow each other, at any depth" {
  let lines : Array[@argentum.Object] = [
    one("a"),
    { name: None, value: String("b"), children: None, },
    one("c"),
    { name: Some("d"), value: Boolean(true), children: None, },
  ]
  assert_eq(@argentum.parse("a: 1\n- b\nc: 1\nd: true"), lines)
  let nested : @argentum.Document = [
    { name: Some("top"), value: Objects(lines), children: None, },
  ]
  assert_eq(@argentum.parse("top:\n\ta: 1\n\t- b\n\tc: 1\n\td: true"), nested)
}

///|
test "parse: a quoted value is a string, and a plain one is read by its text" {
  let line = fn(name : String, value : @argentum.Value) -> @argentum.Object {
    { name: Some(name), value, children: None, }
  }
  let document : @argentum.Document = [
    line("a", String("1")),
    line("b", number_one()),
    line("c", String("true")),
    line("d", Boolean(true)),
    line("e", String("null")),
    line("f", String("yes")),
  ]
  assert_eq(
    @argentum.parse("a: \"1\"\nb: 1\nc: \"true\"\nd: true\ne: \"null\"\nf: yes"),
    document,
  )
}

///|
/// One UTF-16 unit as a string: half of a surrogate pair, when `code` is one.
fn unit(code : Int32) -> String {
  let out = StringBuilder()
  out.write_char(code.unsafe_to_char())
  out.to_string()
}

///|
test "parse: half of a surrogate pair is kept as it is" {
  // Whether the text is well formed is not looked at: that is for whoever
  // turns the bytes of a file into text.
  let low = unit(0xDC00)
  let high = unit(0xD83D)
  // In a value, in a name, and at the start of a line.
  assert_eq(@argentum.parse("a: x" + low), [line("a", String("x" + low))])
  assert_eq(@argentum.parse(low + "b: x"), [line(low + "b", String("x"))])
  assert_eq(@argentum.parse("a: " + high), [line("a", String(high))])
  // In quotes, in brackets, after `- `, and in a multi-line value.
  assert_eq(@argentum.parse("a: \"" + low + " b\""), [
    line("a", String(low + " b")),
  ])
  assert_eq(@argentum.parse("a: [" + high + ", c]"), [
    line(
      "a",
      Objects([
        { name: None, value: String(high), children: None, },
        { name: None, value: String("c"), children: None, },
      ]),
    ),
  ])
  assert_eq(@argentum.parse("- " + low), [
    { name: None, value: String(low), children: None, },
  ])
  assert_eq(@argentum.parse("a: \"\n\t" + high + "\n\t\""), [
    line("a", String(high)),
  ])
  // In a comment.
  assert_eq(@argentum.parse("# " + low + "\na: 1"), [line("a", number_one())])
  // Read back from what is written.
  let document = @argentum.parse("a: x" + low + "\n" + high + ": [" + low + "]")
  assert_eq(@argentum.parse(@argentum.stringify(document)), document)
}

///|
test "parse: CRLF, with a multi-line value closed by its line" {
  let document = @argentum.parse("a: \"\r\n  x\r\n  \"\r\nb: 1\r\n")
  assert_true(
    document
    is [
      { name: Some("a"), value: String("x"), children: None, },
      { name: Some("b"), value: Number(_), children: None, },
    ],
  )
}
