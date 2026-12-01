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
/// A structure that can be written below a pair or an item: none, or one to
/// four entries or items. `budget` bounds how deep the tree below can go.
fn random_below(rng : Rng, budget : Int32) -> @argentum.Structure? {
  if budget <= 0 || rng.below(3) == 0 {
    None
  } else if rng.below(2) == 0 {
    Some(Entries(random_entries(rng, budget - 1)))
  } else {
    Some(List(random_items(rng, budget - 1)))
  }
}

///|
fn random_entries(rng : Rng, budget : Int32) -> Array[@argentum.Entry] {
  let entries : Array[@argentum.Entry] = []
  for i = 1 + rng.below(4); i > 0; i = i - 1 {
    let name = random_name(rng)
    let structure = random_below(rng, budget)
    let entry : @argentum.Entry = if rng.below(3) > 0 {
      Pair(name~, value=random_value(rng), structure~, line=0)
    } else if rng.below(6) == 0 {
      // `name: []`
      Group(name~, structure=List([]), line=0)
    } else {
      match structure {
        Some(structure) => Group(name~, structure~, line=0)
        None => Flag(name~, line=0)
      }
    }
    entries.push(entry)
  }
  entries
}

///|
fn random_items(rng : Rng, budget : Int32) -> Array[@argentum.Item] {
  let items : Array[@argentum.Item] = []
  for i = 1 + rng.below(4); i > 0; i = i - 1 {
    if rng.below(4) == 0 {
      items.push(Nested(random_inline_list(rng, budget), line=0))
    } else {
      items.push(
        Value(random_value(rng), structure=random_below(rng, budget), line=0),
      )
    }
  }
  items
}

///|
fn random_inline_list(rng : Rng, budget : Int32) -> Array[@argentum.Inline] {
  let list : Array[@argentum.Inline] = []
  for i = rng.below(4); i > 0; i = i - 1 {
    if budget > 0 && rng.below(4) == 0 {
      list.push(Nested(random_inline_list(rng, budget - 1)))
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
    let tree : @argentum.Structure = match rng.below(8) {
      0 => Entries([])
      1 | 2 | 3 => List(random_items(rng, 3))
      _ => Entries(random_entries(rng, 3))
    }
    if round_trip(tree) is Some(problem) {
      failures.push("tree \{i} \{tree_json(tree).stringify()}: \{problem}")
    }
  }
  report(failures)
}

///|
fn pair(
  name : String,
  value : String,
  structure : @argentum.Structure?,
) -> @argentum.Entry {
  Pair(name~, value~, structure~, line=0)
}

///|
fn flag(name : String) -> @argentum.Entry {
  Flag(name~, line=0)
}

///|
fn group(name : String, structure : @argentum.Structure) -> @argentum.Entry {
  Group(name~, structure~, line=0)
}

///|
fn item(value : String, structure : @argentum.Structure?) -> @argentum.Item {
  Value(value, structure~, line=0)
}

///|
test "write: the forms that are chosen" {
  let tree : @argentum.Structure = Entries([
    pair("a", "x # y", None),
    pair("b", "", None),
    pair("c", " x", None),
    pair("d", "\"x\"", None),
    pair("e", "[x]", None),
    pair("f", "\"x\" y [z", None),
    pair("g", "C:\\Users", None),
    pair("h", "a\tb\u{1}", None),
    flag("i"),
    group("j", List([])),
    pair("k", "l1\nl2 \n\n\tz\"\\", Some(Entries([pair("n", "\n", None)]))),
    group(
      "l",
      List([
        item("x", None),
        item("a\nb", Some(List([item("- y", None)]))),
        Nested([Value("1"), Value("a,b"), Value(""), Nested([])], line=0),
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
  assert_eq(@argentum.write(Entries([])), "")
}

///|
fn cannot_write(tree : @argentum.Structure) -> Bool {
  try @argentum.write(tree) catch {
    _ => true
  } noraise {
    _ => false
  }
}

///|
test "write: what the types allow but no text reads back as is an error" {
  // Names
  assert_true(cannot_write(Entries([flag("")])))
  assert_true(cannot_write(Entries([flag("A")])))
  assert_true(cannot_write(Entries([flag("1a")])))
  assert_true(cannot_write(Entries([flag("a b")])))
  assert_true(cannot_write(Entries([pair("a:", "x", None)])))
  assert_true(cannot_write(Entries([group("A", List([]))])))
  // Empty structures
  assert_true(cannot_write(List([])))
  assert_true(cannot_write(Entries([group("a", Entries([]))])))
  assert_true(cannot_write(Entries([pair("a", "x", Some(Entries([])))])))
  assert_true(cannot_write(Entries([pair("a", "x", Some(List([])))])))
  assert_true(cannot_write(List([item("x", Some(List([])))])))
  assert_true(cannot_write(List([item("x", Some(Entries([])))])))
  // A lone surrogate
  let lone = StringBuilder()
  lone.write_string("a")
  lone.write_char((0xD800).unsafe_to_char())
  assert_true(cannot_write(Entries([pair("a", lone.to_string(), None)])))
}
