// The cases in tests/, which every implementation of Argentum reads the same
// way. A case is a folder: `tests/valid/NAME/input.ag` is read as the tree in
// `expected.json`, and `tests/invalid/NAME/input.ag` is an error on the line,
// and with the code, in `expected.json`. Paths are relative to the module
// root, where `moon test` runs.

///|
test "cases: tests/valid is read as the expected tree" {
  let names = case_names("valid")
  assert_true(names.length() > 0)
  let failures : Array[String] = []
  for name in names {
    let text = read("tests/valid/\{name}/input.ag")
    let expected = @json.parse(read("tests/valid/\{name}/expected.json"))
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
    let text = read("tests/invalid/\{name}/input.ag")
    let expected = @json.parse(read("tests/invalid/\{name}/expected.json"))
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

///|
test "cases: tests/valid, written and read again, is the same tree" {
  let failures : Array[String] = []
  for name in case_names("valid") {
    let first = @argentum.parse(read("tests/valid/\{name}/input.ag"))
    let written = @argentum.write(first)
    try @argentum.parse(written) catch {
      error => failures.push("valid/\{name}: \{error}\n\{written}")
    } noraise {
      second => {
        let (before, after) = (
          without_lines(file_json(first)),
          without_lines(file_json(second)),
        )
        if before != after {
          failures.push(
            "valid/\{name}:\n  read    \{before.stringify()}\n  reread  \{after.stringify()}",
          )
        }
      }
    }
  }
  report(failures)
}

///|
/// The same tree without its line numbers, which writing does not keep.
fn without_lines(json : Json) -> Json {
  match json {
    Array(items) => Json::array(items.map(without_lines))
    Object(fields) => {
      let kept : Map[String, Json] = Map([])
      for key, value in fields {
        if key != "line" {
          kept[key] = without_lines(value)
        }
      }
      Json::object(kept)
    }
    other => other
  }
}

///|
/// The names of the cases in tests/<dir>, in the order of their numbers.
fn case_names(dir : String) -> Array[String] raise {
  let names = @fs.read_dir("tests/\{dir}").to_owned()
  names.sort_by(by_letters)
  names
}

///|
/// The order of a dictionary. The order of `String` itself puts a shorter
/// string first.
fn by_letters(a : String, b : String) -> Int32 {
  for i in 0..<a.length() {
    if i >= b.length() {
      return 1
    }
    if a[i] != b[i] {
      return a[i].compare(b[i])
    }
  }
  a.length().compare(b.length())
}

///|
/// A file as text. The files are UTF-8, and a BOM is left in for the parser
/// to ignore.
fn read(path : String) -> String raise {
  @utf8.decode(@fs.read_file_to_bytes(path), ignore_bom=false)
}

///|
/// A file in the shape the .json files use: an array of blocks.
fn file_json(file : Array[@argentum.Block]) -> Json {
  Json::array(file.map(block => object_json({}, Some(block))))
}

///|
/// An object of the .json files: the fields, and the block as its `children`
/// or its `list`.
fn object_json(fields : Map[String, Json], block : @argentum.Block?) -> Json {
  match block {
    Some(Named(lines)) =>
      fields["children"] = Json::array(lines.map(named_json))
    Some(List(items)) => fields["list"] = Json::array(items.map(item_json))
    None => ()
  }
  Json::object(fields)
}

///|
fn named_json(named : @argentum.Named) -> Json {
  let fields : Map[String, Json] = {
    "name": Json::string(named.name()),
    "line": Json::number(named.line().to_double()),
  }
  if named.value() is Some(value) {
    fields["value"] = Json::string(value)
  }
  if named is InlineList(items~, line~, ..) {
    fields["list"] = Json::array(items.map(inline => inline_json(inline, line)))
  }
  object_json(fields, named.block())
}

///|
fn item_json(item : @argentum.ListItem) -> Json {
  match item {
    Named(named) => named_json(named)
    Unnamed(value, block~, line~) =>
      object_json(
        { "value": Json::string(value), "line": Json::number(line.to_double()) },
        block,
      )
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
