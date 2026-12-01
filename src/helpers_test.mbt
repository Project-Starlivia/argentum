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
fn same_tree(a : @argentum.Block, b : @argentum.Block) -> Bool {
  match (a, b) {
    (Named(x), Named(y)) => {
      if x.length() != y.length() {
        return false
      }
      for i = 0; i < x.length(); i = i + 1 {
        let same = match (x[i], y[i]) {
          (
            Pair(name=m, value=v, block=s, ..),
            Pair(name=n, value=w, block=t, ..),
          ) => m == n && v == w && same_below(s, t)
          (Flag(name=m, ..), Flag(name=n, ..)) => m == n
          (InlineList(name=m, items=v, ..), InlineList(name=n, items=w, ..)) =>
            m == n && v == w
          (Section(name=m, block=s, ..), Section(name=n, block=t, ..)) =>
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
      for i = 0; i < x.length(); i = i + 1 {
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
fn round_trip(tree : @argentum.Block) -> String? {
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
/// The tree as JSON, in the shape of the .json files in tests/: every line is
/// an object with `name`, `value`, `children` or `list`, and `line`.
fn tree_json(root : @argentum.Block) -> Json {
  let object : Map[String, Json] = Map([])
  put_block(object, Some(root))
  Json::object(object)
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
    Pair(value~, block~, ..) => {
      object["value"] = Json::string(value)
      put_block(object, block)
    }
    Flag(..) => ()
    InlineList(items~, ..) =>
      object["list"] = Json::array(
        items.map(inner => inline_json(inner, named.line())),
      )
    Section(block~, ..) => put_block(object, Some(block))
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
