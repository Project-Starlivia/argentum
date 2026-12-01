// Shared by the tests: a small random number generator that gives the same
// sequence on every target, tree comparison, and reporting.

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
/// Whether two files are the same blocks, line numbers aside.
fn same_file(a : Array[@argentum.Block], b : Array[@argentum.Block]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i, block in a {
    if !same_tree(block, b[i]) {
      return false
    }
  }
  true
}

///|
/// Whether two blocks are the same, line numbers aside.
fn same_tree(a : @argentum.Block, b : @argentum.Block) -> Bool {
  match (a, b) {
    (Named(x), Named(y)) => {
      if x.length() != y.length() {
        return false
      }
      for i in 0..<x.length() {
        let same = match (x[i], y[i]) {
          (
            ValueBlock(name=m, value=v, block=s, ..),
            ValueBlock(name=n, value=w, block=t, ..),
          ) => m == n && v == w && same_tree(s, t)
          (Value(name=m, value=v, ..), Value(name=n, value=w, ..)) =>
            m == n && v == w
          (Flag(name=m, ..), Flag(name=n, ..)) => m == n
          (InlineList(name=m, items=v, ..), InlineList(name=n, items=w, ..)) =>
            m == n && v == w
          (Block(name=m, block=s, ..), Block(name=n, block=t, ..)) =>
            m == n && same_tree(s, t)
          _ => false
        }
        if !same {
          return false
        }
      }
      true
    }
    (List(x), List(y)) => {
      if x.length() != y.length() {
        return false
      }
      for i in 0..<x.length() {
        let same = match (x[i], y[i]) {
          (Unnamed(v, block=s, ..), Unnamed(w, block=t, ..)) =>
            v == w && same_below(s, t)
          (Named(m), Named(n)) => same_tree(Named([m]), Named([n]))
          (InlineList(v, ..), InlineList(w, ..)) => v == w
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
fn same_below(a : @argentum.Block?, b : @argentum.Block?) -> Bool {
  match (a, b) {
    (None, None) => true
    (Some(x), Some(y)) => same_tree(x, y)
    _ => false
  }
}

///|
/// Writes the tree and reads it back.
/// Returns what went wrong, if anything.
fn round_trip(tree : Array[@argentum.Block]) -> String? {
  let text = try @argentum.write(tree) catch {
    error => return Some("cannot be written: \{error}")
  } noraise {
    text => text
  }
  let shown = "\n--- written ---\n\{text}--- end ---"
  try @argentum.parse(text) catch {
    error => return Some("the written text is not read: \{error}\{shown}")
  } noraise {
    back =>
      if !same_file(tree, back) {
        return Some(
          "read back as another tree: \{tree_json(back).stringify()}\{shown}",
        )
      }
  }
  None
}

///|
/// The tree as JSON, in the shape of the .json files in tests/: every line is
/// an object with `name`, `value`, `children` or `list`, and `line`.
fn tree_json(file : Array[@argentum.Block]) -> Json {
  Json::array(
    file.map(block => {
      let object : Map[String, Json] = Map([])
      put_block(object, Some(block))
      Json::object(object)
    }),
  )
}

///|
fn put_block(object : Map[String, Json], block : @argentum.Block?) -> Unit {
  match block {
    None => ()
    Some(Named(lines)) =>
      object["children"] = Json::array(lines.map(named_json))
    Some(List(items)) => object["list"] = Json::array(items.map(item_json))
  }
}

///|
fn named_json(named : @argentum.Named) -> Json {
  let object : Map[String, Json] = Map([])
  object["name"] = Json::string(named.name())
  match named {
    ValueBlock(value~, block~, ..) => {
      object["value"] = Json::string(value)
      put_block(object, Some(block))
    }
    Value(value~, ..) => object["value"] = Json::string(value)
    Flag(..) => ()
    InlineList(items~, ..) =>
      object["list"] = Json::array(
        items.map(inner => inline_json(inner, named.line())),
      )
    Block(block~, ..) => put_block(object, Some(block))
  }
  object["line"] = Json::number(named.line().to_double())
  Json::object(object)
}

///|
fn item_json(item : @argentum.ListItem) -> Json {
  match item {
    Named(named) => named_json(named)
    Unnamed(value, block~, line~) => {
      let object : Map[String, Json] = Map([])
      object["value"] = Json::string(value)
      put_block(object, block)
      object["line"] = Json::number(line.to_double())
      Json::object(object)
    }
    InlineList(list, line~) => inline_json(InlineList(list), line)
  }
}

///|
fn inline_json(inline : @argentum.Inline, line : Int32) -> Json {
  let object : Map[String, Json] = Map([])
  match inline {
    Value(value) => object["value"] = Json::string(value)
    InlineList(list) =>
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
