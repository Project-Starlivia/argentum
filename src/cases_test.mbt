// The cases in tests/, which every implementation of Argentum reads the same
// way. `tests/valid/NAME.ag` is read as the tree in `NAME.json`, and
// `tests/invalid/NAME.ag` is an error on the line, and with the code, in
// `NAME.json`. Paths are relative to the module root, where `moon test` runs.

///|
/// The names of the cases in tests/<dir>, without extension. Every case has
/// both an .ag and a .json file.
fn case_names(dir : String) -> Array[String] raise {
  let names : Array[String] = []
  let files = @fs.read_dir("tests/\{dir}")
  for file in files {
    if file.strip_suffix(".ag") is Some(name) {
      if !files.contains("\{name}.json") {
        fail("tests/\{dir}/\{name}.ag has no .json")
      }
      names.push(name.to_owned())
    } else if file.strip_suffix(".json") is Some(name) {
      if !files.contains("\{name}.ag") {
        fail("tests/\{dir}/\{name}.json has no .ag")
      }
    }
  }
  names.sort()
  names
}

///|
/// The text of a case. Turning the bytes into text is not the parser's part:
/// the cases are UTF-8, and a BOM is left in for the parser to ignore.
fn case_text(dir : String, name : String) -> String raise {
  let bytes = @fs.read_file_to_bytes("tests/\{dir}/\{name}.ag")
  @utf8.decode(bytes, ignore_bom=false)
}

///|
/// What a case expects.
fn case_expected(dir : String, name : String) -> Json raise {
  let text = @fs.read_file_to_string("tests/\{dir}/\{name}.json")
  @json.parse(text)
}

///|
/// A file in the shape the .json files use: an array of blocks.
fn file_json(file : Array[@argentum.Block]) -> Json {
  Json::array(
    file.map(block => {
      let object : Map[String, Json] = Map([])
      put_block(object, block)
      Json::object(object)
    }),
  )
}

///|
/// A block is the `children` or the `list` of what holds it.
fn put_block(object : Map[String, Json], block : @argentum.Block) -> Unit {
  match block {
    Named(lines) => object["children"] = Json::array(lines.map(named_json))
    List(items) => object["list"] = Json::array(items.map(item_json))
  }
}

///|
fn named_json(named : @argentum.Named) -> Json {
  let object : Map[String, Json] = Map([])
  object["name"] = Json::string(named.name())
  if named.value() is Some(value) {
    object["value"] = Json::string(value)
  }
  if named.block() is Some(block) {
    put_block(object, block)
  }
  if named is InlineList(items~, line~, ..) {
    object["list"] = Json::array(items.map(inline => inline_json(inline, line)))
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
      if block is Some(block) {
        put_block(object, block)
      }
      object["line"] = Json::number(line.to_double())
      Json::object(object)
    }
    InlineList(items, line~) => inline_json(InlineList(items), line)
  }
}

///|
/// What a value list holds is all on the line of the list.
fn inline_json(inline : @argentum.Inline, line : Int32) -> Json {
  let object : Map[String, Json] = Map([])
  match inline {
    Value(value) => object["value"] = Json::string(value)
    InlineList(items) =>
      object["list"] = Json::array(items.map(inner => inline_json(inner, line)))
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

///|
test "cases: tests/valid is read as the expected tree" {
  let names = case_names("valid")
  assert_true(names.length() > 0)
  let failures : Array[String] = []
  for name in names {
    let text = case_text("valid", name)
    let expected = case_expected("valid", name)
    try @argentum.parse(text) catch {
      error => failures.push("valid/\{name}: \{error}")
    } noraise {
      file => {
        let actual = file_json(file)
        if actual != expected {
          failures.push(
            "valid/\{name}:\n  expected \{expected.stringify()}\n  actual   \{actual.stringify()}",
          )
        }
      }
    }
  }
  report(failures)
}

///|
test "cases: tests/invalid is an error on the expected line, with the expected code" {
  let names = case_names("invalid")
  assert_true(names.length() > 0)
  let failures : Array[String] = []
  for name in names {
    let text = case_text("invalid", name)
    let expected = case_expected("invalid", name)
    try @argentum.parse(text) catch {
      @argentum.ParseError(found) => {
        let actual : Json = {
          "line": Json::number(found.line().to_double()),
          "code": Json::string(found.code.to_string()),
        }
        if actual != expected {
          failures.push(
            "invalid/\{name}: expected \{expected.stringify()}, actual \{actual.stringify()}",
          )
        }
      }
    } noraise {
      file =>
        failures.push(
          "invalid/\{name}: expected \{expected.stringify()}, but it was read as \{file_json(file).stringify()}",
        )
    }
  }
  report(failures)
}
