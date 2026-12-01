// Writing a tree and reading it back gives the same tree, line numbers aside.

///|
test "round trip: every case in tests/valid" {
  let failures : Array[String] = []
  for name in case_names("valid") {
    let tree = @argentum.parse(read_ag("valid", name))
    if round_trip(tree) is Some(problem) {
      failures.push("valid/\{name}: \{problem}")
    }
  }
  report(failures)
}

///|
/// Pieces that values are made of: mostly the characters that mean something.
let value_pieces : Array[String] = [
  "a", "b", "z", "0", "9", "x y", " ", " ", "  ", "\t", "\n", "\n", "\n\n", "\r",
  "\r\n", "\"", "\"", "\\", "[", "]", ",", "-", "- ", ":", ": ", "!", "#", "{", "}",
  "\\n", "\\u{41}", "name: value", "[a, b]", "é", "日本", "😀", "\u{FEFF}",
  "\u{0}", "\u{1}", "\u{1B}", "\u{7F}", "\u{85}", "\u{2028}",
]

///|
fn random_value(rng : Rng) -> String {
  let out = StringBuilder()
  for i = rng.below(7); i > 0; i = i - 1 {
    out.write_string(rng.pick(value_pieces))
  }
  out.to_string()
}

///|
fn random_name(rng : Rng) -> String {
  let first = "abcdefghijklmnopqrstuvwxyz"
  let rest = "abcxyz0189--"
  let out = StringBuilder()
  out.write_char(first.at(rng.below(first.length())).to_int().unsafe_to_char())
  for i = rng.below(6); i > 0; i = i - 1 {
    out.write_char(rest.at(rng.below(rest.length())).to_int().unsafe_to_char())
  }
  out.to_string()
}

///|
/// One to four nodes. `budget` bounds how deep the tree below them can go.
fn random_nodes(
  rng : Rng,
  budget : Int32,
  named : Bool,
) -> Array[@argentum.Node] {
  let nodes : Array[@argentum.Node] = []
  for i = 1 + rng.below(4); i > 0; i = i - 1 {
    nodes.push(random_node(rng, budget, named))
  }
  nodes
}

///|
/// A node that can be written: see the list at `@argentum.write`.
fn random_node(rng : Rng, budget : Int32, named : Bool) -> @argentum.Node {
  let name = if named { Some(random_name(rng)) } else { None }
  let leaf = budget <= 0 || rng.below(3) == 0
  let below : @argentum.Children = if leaf {
    Absent
  } else if rng.below(2) == 0 {
    Named(random_nodes(rng, budget - 1, true))
  } else {
    List(random_nodes(rng, budget - 1, false))
  }
  if rng.below(3) > 0 {
    return { name, value: Some(random_value(rng)), children: below, line: 0, }
  }
  // Without a value.
  if named {
    let children : @argentum.Children = if rng.below(6) == 0 {
      List([])
    } else {
      below
    }
    return { name, value: None, children, line: 0, }
  }
  {
    name,
    value: None,
    children: List(random_value_list(rng, budget)),
    line: 0,
  }
}

///|
/// Items that a value list can hold: values, and such lists.
fn random_value_list(rng : Rng, budget : Int32) -> Array[@argentum.Node] {
  let items : Array[@argentum.Node] = []
  for i = rng.below(4); i > 0; i = i - 1 {
    if budget > 0 && rng.below(4) == 0 {
      items.push({
        name: None,
        value: None,
        children: List(random_value_list(rng, budget - 1)),
        line: 0,
      })
    } else {
      items.push({
        name: None,
        value: Some(random_value(rng)),
        children: Absent,
        line: 0,
      })
    }
  }
  items
}

///|
test "round trip: random trees" {
  let rng = Rng::new(20261201)
  let failures : Array[String] = []
  for i = 0; i < 3000 && failures.length() < 5; i = i + 1 {
    let tree : @argentum.Children = match rng.below(8) {
      0 => Named([])
      1 | 2 | 3 => List(random_nodes(rng, 3, false))
      _ => Named(random_nodes(rng, 3, true))
    }
    if round_trip(tree) is Some(problem) {
      failures.push("tree \{i} \{tree_json(tree).stringify()}: \{problem}")
    }
  }
  report(failures)
}

///|
fn named(
  name : String,
  value : String?,
  children : @argentum.Children,
) -> @argentum.Node {
  { name: Some(name), value, children, line: 0, }
}

///|
fn item(value : String?, children : @argentum.Children) -> @argentum.Node {
  { name: None, value, children, line: 0, }
}

///|
test "write: the forms that are chosen" {
  let tree : @argentum.Children = Named([
    named("a", Some("x # y"), Absent),
    named("b", Some(""), Absent),
    named("c", Some(" x"), Absent),
    named("d", Some("\"x\""), Absent),
    named("e", Some("[x]"), Absent),
    named("f", Some("\"x\" y [z"), Absent),
    named("g", Some("C:\\Users"), Absent),
    named("h", Some("a\tb\u{1}"), Absent),
    named("i", None, Absent),
    named("j", None, List([])),
    named(
      "k",
      Some("l1\nl2 \n\n\tz\"\\"),
      Named([named("n", Some("\n"), Absent)]),
    ),
    named(
      "l",
      None,
      List([
        item(Some("x"), Absent),
        item(Some("a\nb"), List([item(Some("- y"), Absent)])),
        item(
          None,
          List([
            item(Some("1"), Absent),
            item(Some("a,b"), Absent),
            item(Some(""), Absent),
            item(None, List([])),
          ]),
        ),
      ]),
    ),
  ])
  let expected =
    #|a: x # y
    #|b: ""
    #|c: " x"
    #|d: "\"x\""
    #|e: "[x]"
    #|f: "x" y [z
    #|g: C:\Users
    #|h: "a\tb\u{1}"
    #|i!
    #|j: []
    #|k: "
    #|	l1
    #|	l2\u{20}
    #|
    #|	\tz\"\\
    #|	"
    #|	n: "
    #|
    #|
    #|		"
    #|l:
    #|	- x
    #|	- "
    #|		a
    #|		b
    #|		"
    #|		- - y
    #|	- [1, "a,b", "", []]
    #|
  assert_eq(@argentum.write(tree), expected)
  assert_true(round_trip(tree) is None)
  assert_eq(@argentum.write(Named([])), "")
}

///|
fn cannot_write(tree : @argentum.Children) -> Bool {
  try @argentum.write(tree) catch {
    _ => true
  } noraise {
    _ => false
  }
}

///|
test "write: a tree that no text reads back as is an error" {
  let leaf = item(Some("x"), Absent)
  // The top level
  assert_true(cannot_write(Absent))
  assert_true(cannot_write(List([])))
  // Names
  assert_true(cannot_write(Named([named("", None, Absent)])))
  assert_true(cannot_write(Named([named("A", None, Absent)])))
  assert_true(cannot_write(Named([named("1a", None, Absent)])))
  assert_true(cannot_write(Named([named("a b", None, Absent)])))
  assert_true(cannot_write(Named([named("a:", None, Absent)])))
  assert_true(cannot_write(Named([leaf])))
  assert_true(cannot_write(List([named("a", Some("x"), Absent)])))
  assert_true(
    cannot_write(Named([named("a", None, List([named("b", None, Absent)]))])),
  )
  // Empty children
  assert_true(cannot_write(Named([named("a", None, Named([]))])))
  assert_true(cannot_write(Named([named("a", Some("x"), Named([]))])))
  assert_true(cannot_write(Named([named("a", Some("x"), List([]))])))
  assert_true(cannot_write(List([item(Some("x"), List([]))])))
  // Items without a value
  assert_true(cannot_write(List([item(None, Absent)])))
  assert_true(
    cannot_write(List([item(None, Named([named("a", None, Absent)]))])),
  )
  assert_true(
    cannot_write(List([item(None, List([item(Some("x"), List([leaf]))]))])),
  )
  // A lone surrogate
  let lone = StringBuilder()
  lone.write_string("a")
  lone.write_char((0xD800).unsafe_to_char())
  assert_true(cannot_write(Named([named("a", Some(lone.to_string()), Absent)])))
}
