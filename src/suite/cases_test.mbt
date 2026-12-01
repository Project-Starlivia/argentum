// The language-independent cases in tests/. Paths are relative to the module
// root, which is where `moon test` runs.

///|
/// The names of the cases in tests/<dir>, without extension. Every case must
/// have both an .ag and a .json file.
fn case_names(dir : String) -> Array[String] raise {
  let names : Array[String] = []
  let files = @fs.read_dir("tests/\{dir}")
  for file in files {
    if file.strip_suffix(".ag") is Some(name) {
      let name = name.to_owned()
      if !files.contains("\{name}.json") {
        fail("tests/\{dir}/\{name}.ag has no .json")
      }
      names.push(name)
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
fn read_ag(dir : String, name : String) -> Bytes raise {
  @fs.read_file_to_bytes("tests/\{dir}/\{name}.ag")
}

///|
fn read_expected(dir : String, name : String) -> Json raise {
  @json.parse(@fs.read_file_to_string("tests/\{dir}/\{name}.json"))
}

///|
/// The tree in the shape the .json files use.
fn tree_json(root : @argentum.Children) -> Json {
  let object : Map[String, Json] = Map([])
  put_children(object, root)
  Json::object(object)
}

///|
fn put_children(
  object : Map[String, Json],
  children : @argentum.Children,
) -> Unit {
  match children {
    Absent => ()
    Named(nodes) => object["children"] = Json::array(nodes.map(node_json))
    List(items) => object["list"] = Json::array(items.map(node_json))
  }
}

///|
fn node_json(node : @argentum.Node) -> Json {
  let object : Map[String, Json] = Map([])
  if node.name is Some(name) {
    object["name"] = Json::string(name)
  }
  if node.value is Some(value) {
    object["value"] = Json::string(value)
  }
  put_children(object, node.children)
  object["line"] = Json::number(node.line.to_double())
  Json::object(object)
}

///|
fn report(failures : Array[String]) -> Unit raise {
  if failures.length() > 0 {
    fail("\{failures.length()} failed:\n" + failures.join("\n"))
  }
}

///|
test "cases: tests/valid gives the expected tree" {
  let names = case_names("valid")
  assert_true(names.length() > 0)
  let failures : Array[String] = []
  for name in names {
    let expected = read_expected("valid", name)
    let input = read_ag("valid", name)
    try @argentum.parse(input) catch {
      error => failures.push("valid/\{name}: \{error}")
    } noraise {
      tree => {
        let actual = tree_json(tree)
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
test "cases: tests/invalid gives the expected line and code" {
  let names = case_names("invalid")
  assert_true(names.length() > 0)
  let failures : Array[String] = []
  for name in names {
    let expected = read_expected("invalid", name)
    let input = read_ag("invalid", name)
    try @argentum.parse(input) catch {
      @argentum.ParseError(code~, line~, ..) => {
        let actual : Json = {
          "line": Json::number(line.to_double()),
          "code": Json::string(code.to_string()),
        }
        if actual != expected {
          failures.push(
            "invalid/\{name}: expected \{expected.stringify()}, actual \{actual.stringify()}",
          )
        }
      }
    } noraise {
      tree =>
        failures.push(
          "invalid/\{name}: expected \{expected.stringify()}, but it was read as \{tree_json(tree).stringify()}",
        )
    }
  }
  report(failures)
}
