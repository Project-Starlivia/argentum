// Reading a `FlatDocument`: what its functions give for a text.

///|
/// The first object of a text.
fn first_object(text : String) -> @argentum.FlatObject raise {
  let objects = @argentum.parse_flat(text).objects()
  assert_false(objects.is_empty())
  objects.head()
}

///|
/// The objects, to look at each by its place.
fn all(objects : @argentum.FlatObjects) -> Array[@argentum.FlatObject] {
  objects.iter().collect()
}

///|
test "flat: a text without lines has no objects" {
  let objects = @argentum.parse_flat("").objects()
  assert_true(objects.is_empty())
  assert_true(objects.rest().is_empty())
  assert_eq(objects.iter().count(), 0)
}

///|
test "flat: the objects of a document follow each other" {
  let objects = @argentum.parse_flat("a: 1\nb:\n\tc: 2\n- d").objects()
  let names = objects.iter().map(object => object.name().to_owned()).collect()
  assert_eq(names, ["a", "b", ""])
  assert_eq(objects.head().name(), "a")
  assert_eq(objects.rest().head().name(), "b")
  assert_eq(objects.rest().rest().head().string(), "d")
  assert_true(objects.rest().rest().rest().is_empty())
}

///|
test "flat: each kind of value" {
  let word = first_object("a: two words")
  assert_eq(word.kind(), String)
  assert_eq(word.string(), "two words")
  let quoted = first_object("a: \"1\"")
  assert_eq(quoted.kind(), String)
  assert_eq(quoted.string(), "1")
  let yes = first_object("a: true")
  assert_eq(yes.kind(), Boolean)
  assert_true(yes.boolean())
  let no = first_object("a: false")
  assert_eq(no.kind(), Boolean)
  assert_false(no.boolean())
  assert_eq(first_object("a: null").kind(), Null)
  assert_eq(first_object("a!").kind(), Null)
  let number = first_object("a: -2e3")
  assert_eq(number.kind(), Number)
  assert_eq(number.double(), -2000)
  assert_true(number.number() is Some(Double(-2000)))
  assert_eq(number.string(), "-2e3")
  let large = first_object("a: 9007199254740993")
  assert_true(large.number() is Some(Text("9007199254740993")))
  assert_eq(large.double(), 9007199254740992)
  assert_eq(first_object("a: [b]").kind(), Objects)
  assert_eq(first_object("a:\n\tb: 1").kind(), Objects)
}

///|
test "flat: asking a value for what it is not" {
  let word = first_object("a: word")
  assert_false(word.boolean())
  assert_true(word.number() is None)
  assert_true(word.double().is_nan())
  assert_true(word.objects().is_empty())
  let yes = first_object("a: true")
  assert_eq(yes.string(), "")
  assert_true(yes.double().is_nan())
  let list = first_object("a: [b, c]\n\td: 1")
  assert_eq(list.string(), "")
  assert_true(list.number() is None)
  // The lines nested in a line are not its value.
  let nested = first_object("a: word\n\td: 1")
  assert_true(nested.objects().is_empty())
  assert_eq(nested.children().iter().count(), 1)
}

///|
test "flat: a string with an escape, and one over lines" {
  assert_eq(first_object("a: \"x\\ty\"").string(), "x\ty")
  assert_eq(first_object("a: \"\n\tone\n\ttwo\n\t\"").string(), "one\ntwo")
  let inside = first_object("- [\"x\\\\y\", \"z\"]").objects()
  assert_eq(inside.head().string(), "x\\y")
  assert_eq(inside.rest().head().string(), "z")
}

///|
test "flat: a name, plain, quoted, and with an escape" {
  assert_eq(first_object("a: 1").name(), "a")
  assert_eq(first_object("\"a b\": 1").name(), "a b")
  assert_eq(first_object("\"a\\nb\": 1").name(), "a\nb")
  assert_eq(first_object("- a: 1").name(), "a")
  assert_true(first_object("a: 1").has_name())
  assert_false(first_object("- 1").has_name())
  assert_eq(first_object("- 1").name(), "")
  // An empty name is a name.
  assert_true(first_object("\"\": 1").has_name())
  assert_eq(first_object("\"\": 1").name(), "")
}

///|
test "flat: the objects of a value, and the lines nested in a line" {
  let object = first_object("a: [x, n: 1, {k: v}]\n\tb: 2\n\tc: 3\nd: 4")
  let inside = all(object.objects())
  assert_eq(inside.length(), 3)
  assert_false(inside[0].has_name())
  assert_eq(inside[0].string(), "x")
  assert_eq(inside[1].name(), "n")
  assert_eq(inside[1].double(), 1)
  let pairs = all(inside[2].objects())
  assert_eq(pairs.length(), 1)
  assert_eq(pairs[0].name(), "k")
  assert_eq(pairs[0].string(), "v")
  let children = all(object.children())
  assert_eq(children.length(), 2)
  assert_eq(children[0].name(), "b")
  assert_eq(children[1].name(), "c")
  assert_true(children[1].children().is_empty())
}

///|
test "flat: the lines nested in `name:` are its value" {
  let object = first_object("a:\n\tb: 1\n\tc:\n\t\td: 2\ne: 3")
  assert_true(object.children().is_empty())
  let nested = all(object.objects())
  assert_eq(nested.length(), 2)
  assert_eq(nested[1].objects().iter().count(), 1)
  assert_eq(nested[1].objects().head().name(), "d")
}

///|
test "flat: empty brackets have no objects" {
  assert_eq(first_object("a: []").kind(), Objects)
  assert_true(first_object("a: []").objects().is_empty())
  assert_eq(first_object("a: {}").kind(), Objects)
  assert_true(first_object("a: {}").objects().is_empty())
}

///|
test "flat: a text much longer than its first array of nodes" {
  let text = StringBuilder()
  for _ in 0..<2000 {
    text.write_string("- [1, 2, 3, 4, 5, 6, 7, 8]\n")
  }
  let objects = @argentum.parse_flat(text.to_string()).objects()
  assert_eq(objects.iter().count(), 2000)
  let mut total = 0.0
  for object in objects {
    for number in object.objects() {
      total += number.double()
    }
  }
  assert_eq(total, 72000)
}
