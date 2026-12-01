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
  for _ in 0..<rng.below(7) {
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
  for _ in 0..<rng.below(6) {
    out.write_char(rest.at(rng.below(rest.length())).to_int().unsafe_to_char())
  }
  out.to_string()
}

///|
/// A block that can be written below a pair or an item: none, or one to
/// four named lines or items. `budget` bounds how deep the tree below can go.
fn random_below(rng : Rng, budget : Int32) -> @argentum.Block? {
  if budget <= 0 || rng.below(3) == 0 {
    None
  } else if rng.below(2) == 0 {
    Some(Named(random_named(rng, budget - 1)))
  } else {
    Some(List(random_items(rng, budget - 1)))
  }
}

///|
fn random_named(rng : Rng, budget : Int32) -> Array[@argentum.Named] {
  let lines : Array[@argentum.Named] = []
  for _ in 0..<=rng.below(4) {
    let name = random_name(rng)
    let block = random_below(rng, budget)
    let named : @argentum.Named = if rng.below(3) > 0 {
      match block {
        Some(block) =>
          ValueBlock(name~, value=random_value(rng), block~, line=0)
        None => Value(name~, value=random_value(rng), line=0)
      }
    } else if rng.below(6) == 0 {
      // `name: [a, b]`
      InlineList(name~, items=random_inline_list(rng, budget), line=0)
    } else {
      match block {
        Some(block) => Block(name~, block~, line=0)
        None => Flag(name~, line=0)
      }
    }
    lines.push(named)
  }
  lines
}

///|
fn random_items(rng : Rng, budget : Int32) -> Array[@argentum.ListItem] {
  let items : Array[@argentum.ListItem] = []
  for _ in 0..<=rng.below(4) {
    match rng.below(6) {
      0 => items.push(InlineList(random_inline_list(rng, budget), line=0))
      1 | 2 =>
        // `- name: value`, `- name:`, `- name!`
        for named in random_named(rng, budget)[0:1] {
          items.push(Named(named))
        }
      _ =>
        items.push(
          Unnamed(random_value(rng), block=random_below(rng, budget), line=0),
        )
    }
  }
  items
}

///|
fn random_inline_list(rng : Rng, budget : Int32) -> Array[@argentum.Inline] {
  let list : Array[@argentum.Inline] = []
  for _ in 0..<rng.below(4) {
    if budget > 0 && rng.below(4) == 0 {
      list.push(InlineList(random_inline_list(rng, budget - 1)))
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
    // Up to four blocks. Their kinds alternate: two runs of the same kind
    // that follow each other would be read as one.
    let tree : Array[@argentum.Block] = []
    let mut list = rng.below(2) == 0
    for _ in 0..<rng.below(5) {
      tree.push(
        if list {
          List(random_items(rng, 3))
        } else {
          Named(random_named(rng, 3))
        },
      )
      list = !list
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
  block : @argentum.Block?,
) -> @argentum.Named {
  match block {
    Some(block) => ValueBlock(name~, value~, block~, line=0)
    None => Value(name~, value~, line=0)
  }
}

///|
fn flag(name : String) -> @argentum.Named {
  Flag(name~, line=0)
}

///|
fn section(name : String, block : @argentum.Block) -> @argentum.Named {
  Block(name~, block~, line=0)
}

///|
fn item(value : String, block : @argentum.Block?) -> @argentum.ListItem {
  Unnamed(value, block~, line=0)
}

///|
test "write: the forms that are chosen" {
  let tree : Array[@argentum.Block] = [
    Named([
      pair("a", "x # y", None),
      pair("b", "", None),
      pair("c", " x", None),
      pair("d", "\"x\"", None),
      pair("e", "[x]", None),
      pair("f", "\"x\" y [z", None),
      pair("g", "C:\\Users", None),
      pair("h", "a\tb\u{1}", None),
      flag("i"),
      InlineList(name="j", items=[], line=0),
      InlineList(
        name="m",
        items=[Value("a b"), Value("x: y"), Value("z!")],
        line=0,
      ),
      pair("k", "l1\nl2 \n\n\tz\"\\", Some(Named([pair("n", "\n", None)]))),
      section(
        "l",
        List([
          item("x", None),
          item("a\nb", Some(List([item("- y", None)]))),
          InlineList(
            [Value("1"), Value("a,b"), Value(""), InlineList([])],
            line=0,
          ),
          Named(InlineList(name="tags", items=[Value("a")], line=0)),
          Named(pair("color", "blue", None)),
          Named(flag("stop")),
          Named(section("g", Named([pair("a", "1", None)]))),
          Named(pair("t", "p\nq", Some(Named([flag("u")])))),
          item("todo: x", None),
          item("done!", None),
          item("k:", None),
          item("-", None),
          item("http://x", None),
          item("9:00", None),
          item("Key: v", None),
          item("done! x", None),
          item("-5", None),
        ]),
      ),
    ]),
  ]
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
    #|m: [a b, x: y, z!]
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
    #|		- "- y"
    #|	- [1, "a,b", "", []]
    #|	- tags: [a]
    #|	- color: blue
    #|	- stop!
    #|	- g:
    #|		a: 1
    #|	- t: "
    #|		p
    #|		q
    #|		"
    #|		u!
    #|	- "todo: x"
    #|	- "done!"
    #|	- "k:"
    #|	- "-"
    #|	- http://x
    #|	- 9:00
    #|	- Key: v
    #|	- done! x
    #|	- -5
    #|
  assert_eq(@argentum.write(tree), expected)
  assert_true(round_trip(tree) is None)
  assert_eq(@argentum.write([]), "")
  // Blocks are written with a blank line between them.
  let blocks : Array[@argentum.Block] = [
    Named([pair("a", "1", None), flag("b")]),
    List([item("x", None), Named(pair("c", "2", None))]),
    Named([pair("d", "3", None)]),
  ]
  let expected =
    #|a: 1
    #|b!
    #|
    #|- x
    #|- c: 2
    #|
    #|d: 3
    #|
  assert_eq(@argentum.write(blocks), expected)
  assert_true(round_trip(blocks) is None)
}

///|
fn cannot_write(block : @argentum.Block) -> Bool {
  cannot_write_file([block])
}

///|
fn cannot_write_file(file : Array[@argentum.Block]) -> Bool {
  try @argentum.write(file) catch {
    _ => true
  } noraise {
    _ => false
  }
}

///|
test "write: what the types allow but no text reads back as is an error" {
  // Names
  assert_true(cannot_write(Named([flag("")])))
  assert_true(cannot_write(Named([flag("A")])))
  assert_true(cannot_write(Named([flag("1a")])))
  assert_true(cannot_write(Named([flag("a b")])))
  assert_true(cannot_write(Named([pair("a:", "x", None)])))
  assert_true(cannot_write(Named([InlineList(name="A", items=[], line=0)])))
  assert_true(cannot_write(Named([section("a", List([]))])))
  // Empty blocks
  assert_true(cannot_write(List([])))
  assert_true(cannot_write(Named([])))
  // Two blocks of the same kind in a row would be read back as one.
  assert_true(cannot_write_file([Named([flag("a")]), Named([flag("b")])]))
  assert_true(
    cannot_write_file([List([item("a", None)]), List([item("b", None)])]),
  )
  assert_true(cannot_write(Named([section("a", Named([]))])))
  assert_true(cannot_write(Named([pair("a", "x", Some(Named([])))])))
  assert_true(cannot_write(Named([pair("a", "x", Some(List([])))])))
  assert_true(cannot_write(List([item("x", Some(List([])))])))
  assert_true(cannot_write(List([item("x", Some(Named([])))])))
  // A lone surrogate
  let lone = StringBuilder()
  lone.write_string("a")
  lone.write_char((0xD800).unsafe_to_char())
  assert_true(cannot_write(Named([pair("a", lone.to_string(), None)])))
}
