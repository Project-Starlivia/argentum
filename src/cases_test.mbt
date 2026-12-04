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
/// A document in the shape the .json files use: an array of runs. A run is
/// the lines of one kind that follow each other at the top level:
/// `{"objects": […]}` for objects and `{"list": […]}` for list objects.
///
/// The .json files say what a document means, not how it is written. An
/// object is `{"name": …, "value": …, "children": …}`, without `children`
/// when there are none; a value object is the same without `name`. A value
/// is a JSON string, number, boolean, or null, or `{"list": […]}` for a list
/// and `{"objects": […]}` for objects, whether they are inline (`[a, b]`,
/// `{x: 1}`) or nested. A number that a JSON number cannot hold is
/// `{"number": "…"}`, with its text.
fn document_json(document : @argentum.Document) -> Json {
  let runs : Array[Json] = []
  let mut run : Array[Json] = []
  let mut run_is_list = false
  for root in document {
    let (is_list, json) = match root {
      Object(object) => (false, object_json(object))
      ListObject(list_object) => (true, list_object_json(list_object))
    }
    if run.length() > 0 && is_list != run_is_list {
      runs.push(run_json(run_is_list, run))
      run = []
    }
    run_is_list = is_list
    run.push(json)
  }
  if run.length() > 0 {
    runs.push(run_json(run_is_list, run))
  }
  Json::array(runs)
}

///|
/// `{"list": […]}` or `{"objects": […]}`.
fn run_json(is_list : Bool, all : Array[Json]) -> Json {
  if is_list {
    { "list": Json::array(all) }
  } else {
    { "objects": Json::array(all) }
  }
}

///|
fn nested_json(nested : @argentum.Nested) -> Json {
  match nested {
    List(list_objects) => run_json(true, list_objects.map(list_object_json))
    Objects(objects) => run_json(false, objects.map(object_json))
  }
}

///|
fn object_json(object : @argentum.Object) -> Json {
  match object {
    Value(name~, value~, children~) =>
      fields_json(Some(name), value_json(value), children)
    Nested(name~, value~) => fields_json(Some(name), nested_json(value), None)
  }
}

///|
fn list_object_json(list_object : @argentum.ListObject) -> Json {
  match list_object {
    Object(object) => object_json(object)
    ValueObject(value~, children~) =>
      fields_json(None, value_json(value), children)
  }
}

///|
/// `{"name": …, "value": …, "children": …}`, with what there is.
fn fields_json(
  name : String?,
  value : Json,
  children : @argentum.Nested?,
) -> Json {
  let fields : Map[String, Json] = Map([])
  if name is Some(name) {
    fields["name"] = Json::string(name)
  }
  fields["value"] = value
  if children is Some(children) {
    fields["children"] = nested_json(children)
  }
  Json::object(fields)
}

///|
fn value_json(value : @argentum.Value) -> Json {
  match value {
    Raw(String(text)) => Json::string(text)
    Raw(Boolean(flag)) => Json::boolean(flag)
    Raw(Null) => Json::null()
    Raw(Number(Double(number))) => Json::number(number)
    Raw(Number(Text(text))) => { "number": Json::string(text) }
    Inline(List(values)) =>
      run_json(
        true,
        values.map(value => fields_json(None, value_json(value), None)),
      )
    Inline(Objects(pairs)) =>
      run_json(
        false,
        pairs.map(pair => {
          fields_json(Some(pair.name), value_json(pair.value), None)
        }),
      )
  }
}

///|
fn report(failures : Array[String]) -> Unit raise {
  if failures.length() > 0 {
    fail("\{failures.length()} failed:\n" + failures.join("\n"))
  }
}
