// The cases in tests/, which every implementation of Argentum reads the same
// way. A case is a folder: `tests/valid/NAME/input.ag` is read as what
// `expected.json` says, and `tests/invalid/NAME/input.ag` is an error on the line,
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
        let actual = document_json(file)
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
          "invalid/\{name}: expected \{expected.stringify()}, but it was read as \{document_json(file).stringify()}",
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
    let written = @argentum.stringify(first)
    try @argentum.parse(written) catch {
      error => failures.push("valid/\{name}: \{error}\n\{written}")
    } noraise {
      second =>
        if first != second {
          failures.push(
            "valid/\{name}:\n  read    \{document_json(first).stringify()}\n  reread  \{document_json(second).stringify()}\n\{written}",
          )
        }
    }
  }
  report(failures)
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
/// A document in the shape the .json files use: an array of its objects.
///
/// An object is `{"name": …, "value": …, "children": […]}`, without `name`
/// when it has none (`- a`) and without `children` when there are none. A
/// value is a JSON string, number, boolean, or null, or an array of objects.
/// A number that a JSON number cannot hold is `{"number": "…"}`, with its
/// text.
fn document_json(document : @argentum.Document) -> Json {
  Json::array(document.map(object_json))
}

///|
fn object_json(object : @argentum.Object) -> Json {
  let fields : Map[String, Json] = Map([])
  if object.name is Some(name) {
    fields["name"] = Json::string(name)
  }
  fields["value"] = value_json(object.value)
  if object.children is Some(children) {
    fields["children"] = document_json(children)
  }
  Json::object(fields)
}

///|
fn value_json(value : @argentum.Value) -> Json {
  match value {
    String(text) => Json::string(text)
    Boolean(flag) => Json::boolean(flag)
    Null => Json::null()
    Number(Double(number)) => Json::number(number)
    Number(Text(text)) => { "number": Json::string(text) }
    Objects(objects) => document_json(objects)
  }
}

///|
fn report(failures : Array[String]) -> Unit raise {
  if failures.length() > 0 {
    fail("\{failures.length()} failed:\n" + failures.join("\n"))
  }
}

///|
test "cases: parse_flat reads tests/valid as the same tree as parse" {
  let names = case_names("valid")
  assert_true(names.length() > 0)
  let failures : Array[String] = []
  for name in names {
    let text = read("tests/valid/\{name}/input.ag")
    let expected = @json.parse(read("tests/valid/\{name}/expected.json"))
    try @argentum.parse_flat(text) catch {
      error => failures.push("valid/\{name}: \{error}")
    } noraise {
      flat => {
        let actual = document_json(flat.to_document())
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
test "cases: parse_flat gives the same error as parse for tests/invalid" {
  let names = case_names("invalid")
  assert_true(names.length() > 0)
  let failures : Array[String] = []
  for name in names {
    let text = read("tests/invalid/\{name}/input.ag")
    let expected = try @argentum.parse(text) catch {
      error => "\{error}"
    } noraise {
      _ => "read"
    }
    let actual = try @argentum.parse_flat(text) catch {
      error => "\{error}"
    } noraise {
      _ => "read"
    }
    if actual != expected {
      failures.push(
        "invalid/\{name}:\n  parse      \{expected}\n  parse_flat \{actual}",
      )
    }
  }
  report(failures)
}

///|
/// What `parse` and `parse_flat` make of a text, each as one string: the
/// tree, or the error.
fn both_read(text : String) -> (String, String) {
  let tree = try @argentum.parse(text) catch {
    error => "\{error}"
  } noraise {
    document => document_json(document).stringify()
  }
  let flat = try @argentum.parse_flat(text) catch {
    error => "\{error}"
  } noraise {
    document => document_json(document.to_document()).stringify()
  }
  (tree, flat)
}

///|
test "cases: parse_flat and parse agree on every case, cut off at every place" {
  let failures : Array[String] = []
  for dir in ["valid", "invalid"] {
    for name in case_names(dir) {
      let text = read("tests/\{dir}/\{name}/input.ag")
      for cut in 0..<=text.length() {
        let (tree, flat) = both_read(text.unsafe_substring(start=0, end=cut))
        if tree != flat {
          failures.push(
            "\{dir}/\{name}, cut at \{cut}:\n  parse      \{tree}\n  parse_flat \{flat}",
          )
          break
        }
      }
    }
  }
  report(failures)
}
