// Shared by the tests: a small random number generator that gives the same
// sequence on every target, tree comparison, UTF-8 encoding, and reporting.

///|
/// xorshift32
priv struct Rng {
  mut state : UInt32
}

///|
fn Rng::new(seed : UInt32) -> Rng {
  { state: if seed == 0 { 1 } else { seed }, }
}

///|
fn Rng::next(self : Rng) -> UInt32 {
  let mut x = self.state
  x = x ^ (x << 13)
  x = x ^ (x >> 17)
  x = x ^ (x << 5)
  self.state = x
  x
}

///|
/// A number from 0 to n - 1.
fn Rng::below(self : Rng, n : Int32) -> Int32 {
  (self.next() % n.reinterpret_as_uint()).reinterpret_as_int()
}

///|
fn[T] Rng::pick(self : Rng, from : Array[T]) -> T {
  from[self.below(from.length())]
}

///|
/// Whether two trees are the same, line numbers aside.
fn same_tree(a : @argentum.Children, b : @argentum.Children) -> Bool {
  match (a, b) {
    (Named(x), Named(y)) => {
      if x.length() != y.length() {
        return false
      }
      for i = 0; i < x.length(); i = i + 1 {
        if x[i].name != y[i].name ||
          x[i].value != y[i].value ||
          !same_children(x[i].children, y[i].children) {
          return false
        }
      }
      true
    }
    (List(x), List(y)) => {
      if x.length() != y.length() {
        return false
      }
      for i = 0; i < x.length(); i = i + 1 {
        let same = match (x[i], y[i]) {
          (Value(v, children=c, ..), Value(w, children=d, ..)) =>
            v == w && same_children(c, d)
          (Nested(v, ..), Nested(w, ..)) => v == w
          _ => false
        }
        if !same {
          return false
        }
      }
      true
    }
    _ => false
  }
}

///|
fn same_children(a : @argentum.Children?, b : @argentum.Children?) -> Bool {
  match (a, b) {
    (None, None) => true
    (Some(x), Some(y)) => same_tree(x, y)
    _ => false
  }
}

///|
/// The UTF-8 bytes of a string without lone surrogates.
fn utf8(text : String) -> Bytes {
  let out : Array[Byte] = []
  for char in text {
    let c = char.to_int()
    if c < 0x80 {
      out.push(c.to_byte())
    } else if c < 0x800 {
      out.push((0xC0 | (c >> 6)).to_byte())
      out.push((0x80 | (c & 0x3F)).to_byte())
    } else if c < 0x10000 {
      out.push((0xE0 | (c >> 12)).to_byte())
      out.push((0x80 | ((c >> 6) & 0x3F)).to_byte())
      out.push((0x80 | (c & 0x3F)).to_byte())
    } else {
      out.push((0xF0 | (c >> 18)).to_byte())
      out.push((0x80 | ((c >> 12) & 0x3F)).to_byte())
      out.push((0x80 | ((c >> 6) & 0x3F)).to_byte())
      out.push((0x80 | (c & 0x3F)).to_byte())
    }
  }
  Bytes::from_array(out)
}

///|
/// Writes the tree and reads it back, as a string and as bytes.
/// Returns what went wrong, if anything.
fn round_trip(tree : @argentum.Children) -> String? {
  let text = try @argentum.write(tree) catch {
    error => return Some("cannot be written: \{error}")
  } noraise {
    text => text
  }
  let shown = "\n--- written ---\n\{text}--- end ---"
  try @argentum.parse_string(text) catch {
    error => return Some("the written text is not read: \{error}\{shown}")
  } noraise {
    back =>
      if !same_tree(tree, back) {
        return Some(
          "read back as another tree: \{tree_json(back).stringify()}\{shown}",
        )
      }
  }
  try @argentum.parse(utf8(text)) catch {
    error =>
      return Some("the written text is not read as bytes: \{error}\{shown}")
  } noraise {
    back =>
      if !same_tree(tree, back) {
        return Some("read back from bytes as another tree\{shown}")
      }
  }
  None
}

///|
/// The tree as JSON, in the shape of the .json files in tests/: every node is
/// an object with `name`, `value`, `children` or `list`, and `line`.
fn tree_json(root : @argentum.Children) -> Json {
  let object : Map[String, Json] = Map([])
  put_children(object, Some(root))
  Json::object(object)
}

///|
fn put_children(
  object : Map[String, Json],
  children : @argentum.Children?,
) -> Unit {
  match children {
    None => ()
    Some(Named(nodes)) => object["children"] = Json::array(nodes.map(node_json))
    Some(List(items)) => object["list"] = Json::array(items.map(item_json))
  }
}

///|
fn node_json(node : @argentum.Node) -> Json {
  let object : Map[String, Json] = Map([])
  object["name"] = Json::string(node.name)
  if node.value is Some(value) {
    object["value"] = Json::string(value)
  }
  put_children(object, node.children)
  object["line"] = Json::number(node.line.to_double())
  Json::object(object)
}

///|
fn item_json(item : @argentum.Item) -> Json {
  match item {
    Value(value, children~, line~) => {
      let object : Map[String, Json] = Map([])
      object["value"] = Json::string(value)
      put_children(object, children)
      object["line"] = Json::number(line.to_double())
      Json::object(object)
    }
    Nested(list, line~) => inline_json(Nested(list), line)
  }
}

///|
fn inline_json(inline : @argentum.Inline, line : Int32) -> Json {
  let object : Map[String, Json] = Map([])
  match inline {
    Value(value) => object["value"] = Json::string(value)
    Nested(list) =>
      object["list"] = Json::array(list.map(inner => inline_json(inner, line)))
  }
  object["line"] = Json::number(line.to_double())
  Json::object(object)
}

///|
fn report(failures : Array[String]) -> Unit raise {
  if failures.length() > 0 {
    fail("\{failures.length()} failed:\n" + failures.join("\n"))
  }
}
