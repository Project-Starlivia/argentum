// Reading the same data, written in Argentum, YAML, TOML and JSON, with the
// parsers of each. The texts are made here, as close to each other as the
// formats allow. Run from this folder:
//
//     moon bench --release --target native

///|
/// A list of records: numbers, strings, a boolean, a list on one line, and
/// nested fields. `tab` is what one level of indentation is written with.
fn records(count : Int32, tab : String) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    out.write_string("- id: \{i}\n")
    out.write_string("\{tab}name: item-\{i}\n")
    out.write_string("\{tab}price: \{i}.125\n")
    out.write_string("\{tab}ratio: 0.457\n")
    out.write_string("\{tab}active: true\n")
    out.write_string("\{tab}note: null\n")
    out.write_string("\{tab}tags: [alpha, beta, gamma]\n")
    out.write_string("\{tab}meta:\n")
    out.write_string("\{tab}\{tab}count: \{i * 3}\n")
    out.write_string("\{tab}\{tab}label: \"quoted label \{i}\"\n")
  }
  out.to_string()
}

///|
/// The same records in TOML, which has no null.
fn records_toml(count : Int32) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    out.write_string("[[item]]\n")
    out.write_string("id = \{i}\n")
    out.write_string("name = \"item-\{i}\"\n")
    out.write_string("price = \{i}.125\n")
    out.write_string("ratio = 0.457\n")
    out.write_string("active = true\n")
    out.write_string("tags = [\"alpha\", \"beta\", \"gamma\"]\n")
    out.write_string("[item.meta]\n")
    out.write_string("count = \{i * 3}\n")
    out.write_string("label = \"quoted label \{i}\"\n")
  }
  out.to_string()
}

///|
/// The same records in JSON.
fn records_json(count : Int32) -> String {
  let out = StringBuilder()
  out.write_char('[')
  for i in 0..<count {
    if i > 0 {
      out.write_char(',')
    }
    out.write_string(
      "{\"id\":\{i},\"name\":\"item-\{i}\",\"price\":\{i}.125,\"ratio\":0.457,\"active\":true,\"note\":null,\"tags\":[\"alpha\",\"beta\",\"gamma\"],\"meta\":{\"count\":\{i * 3},\"label\":\"quoted label \{i}\"}}",
    )
  }
  out.write_char(']')
  out.to_string()
}

///|
/// Names with plain strings, one on each line. `mark` is what is between a
/// name and its value, and `quote` what is around the value.
fn strings(count : Int32, mark : String, quote : String) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    out.write_string(
      "key\{i}\{mark}\{quote}the value of line \{i}, with some words\{quote}\n",
    )
  }
  out.to_string()
}

///|
/// Names with numbers, one on each line.
fn numbers(count : Int32, mark : String) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    out.write_string("n\{i}\{mark}\{i}\n")
    out.write_string("f\{i}\{mark}\{i}.5\n")
    out.write_string("e\{i}\{mark}\{i}e3\n")
  }
  out.to_string()
}

///|
let records_argentum : String = records(1000, "\t")

///|
let records_yaml : String = records(1000, "  ")

///|
let records_toml_text : String = records_toml(1000)

///|
let records_json_text : String = records_json(1000)

///|
test "records 1000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(records_argentum)))
}

///|
test "records 1000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(records_yaml))
  })
}

///|
test "records 1000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(records_yaml)))
}

///|
test "records 1000: toml (moonbit-community)" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(records_toml_text)))
}

///|
test "records 1000: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(records_json_text)))
}

///|
let strings_plain : String = strings(5000, ": ", "")

///|
let strings_toml : String = strings(5000, " = ", "\"")

///|
test "strings 5000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(strings_plain)))
}

///|
test "strings 5000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(strings_plain))
  })
}

///|
test "strings 5000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(strings_plain)))
}

///|
test "strings 5000: toml (moonbit-community)" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(strings_toml)))
}

///|
let numbers_plain : String = numbers(2000, ": ")

///|
let numbers_toml : String = numbers(2000, " = ")

///|
test "numbers 6000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(numbers_plain)))
}

///|
test "numbers 6000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(numbers_plain))
  })
}

///|
test "numbers 6000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(numbers_plain)))
}

///|
test "numbers 6000: toml (moonbit-community)" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(numbers_toml)))
}
