// Writing a tree and reading it back gives the same tree, line numbers aside.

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
/// Children that can be written under a node or an item: none, or one to four
/// of them. `budget` bounds how deep the tree below can go.
fn random_children(rng : Rng, budget : Int32) -> @argentum.Children? {
  if budget <= 0 || rng.below(3) == 0 {
    None
  } else if rng.below(2) == 0 {
    Some(Named(random_nodes(rng, budget - 1)))
  } else {
    Some(List(random_items(rng, budget - 1)))
  }
}

///|
fn random_nodes(rng : Rng, budget : Int32) -> Array[@argentum.Node] {
  let nodes : Array[@argentum.Node] = []
  for i = 1 + rng.below(4); i > 0; i = i - 1 {
    let name = random_name(rng)
    let children = random_children(rng, budget)
    let node : @argentum.Node = if rng.below(3) > 0 {
      { name, value: Some(random_value(rng)), children, line: 0, }
    } else if rng.below(6) == 0 {
      // `name: []`
      { name, value: None, children: Some(List([])), line: 0, }
    } else {
      { name, value: None, children, line: 0, }
    }
    nodes.push(node)
  }
  nodes
}

///|
fn random_items(rng : Rng, budget : Int32) -> Array[@argentum.Item] {
  let items : Array[@argentum.Item] = []
  for i = 1 + rng.below(4); i > 0; i = i - 1 {
    if rng.below(4) == 0 {
      items.push(Nested(random_value_list(rng, budget), line=0))
    } else {
      items.push(
        Value(random_value(rng), children=random_children(rng, budget), line=0),
      )
    }
  }
  items
}

///|
fn random_value_list(rng : Rng, budget : Int32) -> Array[@argentum.Inline] {
  let list : Array[@argentum.Inline] = []
  for i = rng.below(4); i > 0; i = i - 1 {
    if budget > 0 && rng.below(4) == 0 {
      list.push(Nested(random_value_list(rng, budget - 1)))
    } else {
      list.push(Value(random_value(rng)))
    }
  }
  list
}

///|
test "round trip: random trees" {
  let rng = Rng::new(20261201)
  let failures : Array[String] = []
  for i = 0; i < 3000 && failures.length() < 5; i = i + 1 {
    let tree : @argentum.Children = match rng.below(8) {
      0 => Named([])
      1 | 2 | 3 => List(random_items(rng, 3))
      _ => Named(random_nodes(rng, 3))
    }
    if round_trip(tree) is Some(problem) {
      failures.push("tree \{i} \{tree_json(tree).stringify()}: \{problem}")
    }
  }
  report(failures)
}

///|
fn node(
  name : String,
  value : String?,
  children : @argentum.Children?,
) -> @argentum.Node {
  { name, value, children, line: 0, }
}

///|
fn item(value : String, children : @argentum.Children?) -> @argentum.Item {
  Value(value, children~, line=0)
}

///|
test "write: the forms that are chosen" {
  let tree : @argentum.Children = Named([
    node("a", Some("x # y"), None),
    node("b", Some(""), None),
    node("c", Some(" x"), None),
    node("d", Some("\"x\""), None),
    node("e", Some("[x]"), None),
    node("f", Some("\"x\" y [z"), None),
    node("g", Some("C:\\Users"), None),
    node("h", Some("a\tb\u{1}"), None),
    node("i", None, None),
    node("j", None, Some(List([]))),
    node(
      "k",
      Some("l1\nl2 \n\n\tz\"\\"),
      Some(Named([node("n", Some("\n"), None)])),
    ),
    node(
      "l",
      None,
      Some(
        List([
          item("x", None),
          item("a\nb", Some(List([item("- y", None)]))),
          Nested([Value("1"), Value("a,b"), Value(""), Nested([])], line=0),
        ]),
      ),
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
test "write: what the types allow but no text reads back as is an error" {
  // Names
  assert_true(cannot_write(Named([node("", None, None)])))
  assert_true(cannot_write(Named([node("A", None, None)])))
  assert_true(cannot_write(Named([node("1a", None, None)])))
  assert_true(cannot_write(Named([node("a b", None, None)])))
  assert_true(cannot_write(Named([node("a:", None, None)])))
  // Empty children
  assert_true(cannot_write(List([])))
  assert_true(cannot_write(Named([node("a", None, Some(Named([])))])))
  assert_true(cannot_write(Named([node("a", Some("x"), Some(Named([])))])))
  assert_true(cannot_write(Named([node("a", Some("x"), Some(List([])))])))
  assert_true(cannot_write(List([item("x", Some(List([])))])))
  assert_true(cannot_write(List([item("x", Some(Named([])))])))
  // A lone surrogate
  let lone = StringBuilder()
  lone.write_string("a")
  lone.write_char((0xD800).unsafe_to_char())
  assert_true(cannot_write(Named([node("a", Some(lone.to_string()), None)])))
}
