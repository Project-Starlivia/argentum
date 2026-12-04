// What `parse` gives that the cases in tests/ do not say directly: which
// texts are the same tree. The expected trees are written by hand.

///|
fn number_one() -> @argentum.Value {
  Raw(Number(@argentum.Number::from_double(1).unwrap()))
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
test "parse: a list in brackets and nested are the same tree" {
  let l : @argentum.Document = [
    {
      name: Some("l"),
      value: Objects([
        { name: None, value: number_one(), children: None, },
        { name: None, value: Raw(String("a")), children: None, },
      ]),
      children: None,
    },
  ]
  assert_eq(@argentum.parse("l: [1, a]"), l)
  assert_eq(@argentum.parse("l:\n\t- 1\n\t- a"), l)
}

///|
test "parse: the `- ` before a name changes nothing" {
  assert_eq(@argentum.parse("- a: 1"), [one("a")])
  assert_eq(@argentum.parse("- a: 1"), @argentum.parse("a: 1"))
  assert_eq(@argentum.parse("l: [x: 1]"), @argentum.parse("l: {x: 1}"))
  assert_eq(@argentum.parse("l:\n\t- x: 1"), @argentum.parse("l:\n\tx: 1"))
}

///|
test "parse: an object in an inline list is read as after `- `" {
  let l : @argentum.Document = [
    {
      name: Some("l"),
      value: Objects([
        { name: None, value: Raw(String("a")), children: None, },
        one("x"),
        { name: Some("y"), value: Raw(Null), children: None, },
        { name: Some("z"), value: Objects([one("w")]), children: None, },
      ]),
      children: None,
    },
  ]
  assert_eq(@argentum.parse("l: [a, x: 1, y!, z: {w: 1}]"), l)
  assert_eq(@argentum.parse("l:\n\t- a\n\t- x: 1\n\t- y!\n\t- z: {w: 1}"), l)
  assert_eq(
    @argentum.parse("l: [\"x\": 1, \"y\" !]"),
    @argentum.parse("l: [x: 1, y!]"),
  )
}

///|
test "parse: null on the line with nested lines, and `name:` with nested lines" {
  let x = [one("x")]
  let null_and_children : @argentum.Document = [
    { name: Some("a"), value: Raw(Null), children: Some(x), },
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
    { name: None, value: Raw(String("b")), children: None, },
    one("c"),
    { name: Some("d"), value: Raw(Boolean(true)), children: None, },
  ]
  assert_eq(@argentum.parse("a: 1\n- b\n- c: 1\nd: true"), lines)
  let nested : @argentum.Document = [
    { name: Some("top"), value: Objects(lines), children: None, },
  ]
  assert_eq(@argentum.parse("top:\n\ta: 1\n\t- b\n\t- c: 1\n\td: true"), nested)
}

///|
test "parse: a quoted value is a string, and a plain one is read by its text" {
  let line = fn(name : String, value : @argentum.Value) -> @argentum.Object {
    { name: Some(name), value, children: None, }
  }
  let document : @argentum.Document = [
    line("a", Raw(String("1"))),
    line("b", number_one()),
    line("c", Raw(String("true"))),
    line("d", Raw(Boolean(true))),
    line("e", Raw(String("null"))),
    line("f", Raw(String("yes"))),
  ]
  assert_eq(
    @argentum.parse("a: \"1\"\nb: 1\nc: \"true\"\nd: true\ne: \"null\"\nf: yes"),
    document,
  )
}
