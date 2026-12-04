// What `parse` keeps that the cases in tests/ do not say: where a thing was
// written, on the line or below. The expected trees are written by hand.

///|
fn number_one() -> @argentum.Value {
  Raw(Number(@argentum.Number::from_double(1).unwrap()))
}

///|
test "parse: named nodes on the line, and below" {
  let on_line : @argentum.Document = [
    Object(
      Value(
        name="pos",
        value=Inline(Object([{ name: "x", value: number_one(), }])),
        children=None,
      ),
    ),
  ]
  assert_eq(@argentum.parse("pos: {x: 1}"), on_line)
  let below : @argentum.Document = [
    Object(
      Nested(
        name="pos",
        value=Objects([Value(name="x", value=number_one(), children=None)]),
      ),
    ),
  ]
  assert_eq(@argentum.parse("pos:\n\tx: 1"), below)
}

///|
test "parse: a list on the line, and below" {
  let on_line : @argentum.Document = [
    Object(Value(name="l", value=Inline(List([number_one()])), children=None)),
  ]
  assert_eq(@argentum.parse("l: [1]"), on_line)
  let below : @argentum.Document = [
    Object(
      Nested(
        name="l",
        value=List([ValueObject(value=number_one(), children=None)]),
      ),
    ),
  ]
  assert_eq(@argentum.parse("l:\n\t- 1"), below)
}

///|
test "parse: null on the line with lines below, and `name:` with lines below" {
  let x : @argentum.Nested = Objects([
    Value(name="x", value=number_one(), children=None),
  ])
  let null_and_children : @argentum.Document = [
    Object(Value(name="a", value=Raw(Null), children=Some(x))),
  ]
  assert_eq(@argentum.parse("a: null\n\tx: 1"), null_and_children)
  let value_below : @argentum.Document = [Object(Nested(name="a", value=x))]
  assert_eq(@argentum.parse("a:\n\tx: 1"), value_below)
}

///|
test "parse: `name!` and `name: null` are the same" {
  assert_eq(@argentum.parse("a!"), @argentum.parse("a: null"))
  assert_eq(@argentum.parse("- a!"), @argentum.parse("- a: null"))
  assert_eq(@argentum.parse("a: {x!}"), @argentum.parse("a: {x: null}"))
}

///|
test "parse: the top level is the lines in order" {
  let document : @argentum.Document = [
    Object(Value(name="a", value=number_one(), children=None)),
    ListObject(ValueObject(value=Raw(String("b")), children=None)),
    ListObject(Object(Value(name="c", value=number_one(), children=None))),
    Object(Value(name="d", value=Raw(Boolean(true)), children=None)),
  ]
  assert_eq(@argentum.parse("a: 1\n- b\n- c: 1\nd: true"), document)
}

///|
test "parse: a quoted value is a string, and a plain one is read by its text" {
  let document : @argentum.Document = [
    Object(Value(name="a", value=Raw(String("1")), children=None)),
    Object(Value(name="b", value=number_one(), children=None)),
    Object(Value(name="c", value=Raw(String("true")), children=None)),
    Object(Value(name="d", value=Raw(Boolean(true)), children=None)),
    Object(Value(name="e", value=Raw(String("null")), children=None)),
    Object(Value(name="f", value=Raw(String("yes")), children=None)),
  ]
  assert_eq(
    @argentum.parse("a: \"1\"\nb: 1\nc: \"true\"\nd: true\ne: \"null\"\nf: yes"),
    document,
  )
}

///|
test "parse: the name of a line, wherever its value is" {
  let names = @argentum.parse("a: 1\nb:\n\tc!").map(root => {
    match root {
      Object(object) => object.name()
      ListObject(_) => "?"
    }
  })
  assert_eq(names, ["a", "b"])
}
