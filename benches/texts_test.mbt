// The same data, written in Argentum, YAML, TOML and JSON, as close to each
// other as the formats allow. Each parser reads these in its own file.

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
/// `count` names, each with what `value` writes for it, one on a line.
/// `mark` is what is between a name and its value.
fn lines(
  count : Int32,
  name : String,
  mark : String,
  value : (Int32) -> String,
) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    out.write_string("\{name}\{i}\{mark}\{value(i)}\n")
  }
  out.to_string()
}

///|
/// The same names and values as one JSON object.
fn lines_json(
  count : Int32,
  name : String,
  value : (Int32) -> String,
) -> String {
  let out = StringBuilder()
  out.write_char('{')
  for i in 0..<count {
    if i > 0 {
      out.write_char(',')
    }
    out.write_string("\"\{name}\{i}\":\{value(i)}")
  }
  out.write_char('}')
  out.to_string()
}

///|
/// A string of a few words.
fn words(i : Int32) -> String {
  "the value of line \{i}, with some words"
}

///|
/// The same string in quotes.
fn quoted_words(i : Int32) -> String {
  "\"\{words(i)}\""
}

///|
/// A string in quotes with escapes in it. The four formats write these
/// escapes the same way.
fn escaped_words(i : Int32) -> String {
  "\"line \{i}: a \\\"quoted\\\" word,\\ta tab and a \\\\ backslash\""
}

///|
/// Numbers: an integer, a fraction and an exponent, one on each line.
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
/// The same numbers as one JSON object.
fn numbers_json(count : Int32) -> String {
  let out = StringBuilder()
  out.write_char('{')
  for i in 0..<count {
    if i > 0 {
      out.write_char(',')
    }
    out.write_string("\"n\{i}\":\{i},\"f\{i}\":\{i}.5,\"e\{i}\":\{i}e3")
  }
  out.write_char('}')
  out.to_string()
}

///|
/// A list of strings. `open` and `close` are written around the list,
/// `before` and `after` around each string.
fn list(
  count : Int32,
  open : String,
  before : String,
  after : String,
  close : String,
) -> String {
  let out = StringBuilder()
  out.write_string(open)
  for i in 0..<count {
    out.write_string("\{before}the item \{i} of a list\{after}")
  }
  out.write_string(close)
  out.to_string()
}

///|
/// The same list in JSON.
fn list_json(count : Int32) -> String {
  let out = StringBuilder()
  out.write_char('[')
  for i in 0..<count {
    if i > 0 {
      out.write_char(',')
    }
    out.write_string("\"the item \{i} of a list\"")
  }
  out.write_char(']')
  out.to_string()
}

///|
/// A value written with brackets, with every kind of value in it. Argentum
/// and YAML write it the same way.
fn brackets(i : Int32) -> String {
  "[\{i}, 2.5, true, word, \"two words\", [a, b], {x: 1, y: abc}]"
}

///|
fn brackets_toml(i : Int32) -> String {
  "[\{i}, 2.5, true, \"word\", \"two words\", [\"a\", \"b\"], {x = 1, y = \"abc\"}]"
}

///|
fn brackets_json(i : Int32) -> String {
  "[\{i},2.5,true,\"word\",\"two words\",[\"a\",\"b\"],{\"x\":1,\"y\":\"abc\"}]"
}

///|
/// A list on one line whose objects have names: the same as a list of
/// objects with one pair each. Argentum and YAML write it the same way.
fn named(i : Int32) -> String {
  "[id: \{i}, ratio: 2.5, on: true, name: word, text: \"two words\"]"
}

///|
fn named_toml(i : Int32) -> String {
  "[{id = \{i}}, {ratio = 2.5}, {on = true}, {name = \"word\"}, {text = \"two words\"}]"
}

///|
fn named_json(i : Int32) -> String {
  "[{\"id\":\{i}},{\"ratio\":2.5},{\"on\":true},{\"name\":\"word\"},{\"text\":\"two words\"}]"
}

///|
/// How deep the objects of `nested` go.
const NESTED_DEPTH : Int32 = 16

///|
/// `count` objects, each with objects nested `NESTED_DEPTH` deep, and a
/// number at every level. `tab` is what one level of indentation is written
/// with.
fn nested(count : Int32, tab : String) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    out.write_string("n\{i}:\n")
    for level in 1..<=NESTED_DEPTH {
      let indent = tab.repeat(level)
      out.write_string("\{indent}v: \{level}\n")
      if level < NESTED_DEPTH {
        out.write_string("\{indent}below:\n")
      }
    }
  }
  out.to_string()
}

///|
/// The same objects in TOML: a table for every level.
fn nested_toml(count : Int32) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    let mut path = "n\{i}"
    for level in 1..<=NESTED_DEPTH {
      out.write_string("[\{path}]\nv = \{level}\n")
      path = path + ".below"
    }
  }
  out.to_string()
}

///|
/// The same objects in JSON.
fn nested_json(count : Int32) -> String {
  let out = StringBuilder()
  out.write_char('{')
  for i in 0..<count {
    if i > 0 {
      out.write_char(',')
    }
    out.write_string("\"n\{i}\":")
    for level in 1..<=NESTED_DEPTH {
      out.write_string("{\"v\":\{level}")
      if level < NESTED_DEPTH {
        out.write_string(",\"below\":")
      }
    }
    out.write_string("}".repeat(NESTED_DEPTH))
  }
  out.write_char('}')
  out.to_string()
}

///|
/// How many lines each value of `multiline` has.
const MULTILINE_LINES : Int32 = 8

///|
/// `count` names, each with a string of `MULTILINE_LINES` lines. `open` is
/// written after the name and `close` after the lines; `indent` is written
/// before each line.
fn multiline(
  count : Int32,
  open : String,
  indent : String,
  close : String,
) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    out.write_string("text\{i}\{open}\n")
    for j in 0..<MULTILINE_LINES {
      out.write_string("\{indent}line \{j} of the text \{i}, with some words\n")
    }
    out.write_string(close)
  }
  out.to_string()
}

///|
/// The same strings in JSON.
fn multiline_json(count : Int32) -> String {
  let out = StringBuilder()
  out.write_char('{')
  for i in 0..<count {
    if i > 0 {
      out.write_char(',')
    }
    out.write_string("\"text\{i}\":\"")
    for j in 0..<MULTILINE_LINES {
      if j > 0 {
        out.write_string("\\n")
      }
      out.write_string("line \{j} of the text \{i}, with some words")
    }
    out.write_char('"')
  }
  out.write_char('}')
  out.to_string()
}

///|
/// `count` names with a string, each after a comment and a blank line.
/// JSON has no comments.
fn commented(count : Int32, mark : String, quote : String) -> String {
  let out = StringBuilder()
  for i in 0..<count {
    out.write_string(
      "# a comment about the line \{i}, which is passed over\n\n",
    )
    out.write_string("key\{i}\{mark}\{quote}value \{i}\{quote}\n")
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
let strings_plain : String = lines(5000, "key", ": ", words)

///|
let strings_toml : String = lines(5000, "key", " = ", quoted_words)

///|
let strings_json : String = lines_json(5000, "key", quoted_words)

///|
let quoted_plain : String = lines(5000, "key", ": ", quoted_words)

///|
let escapes_plain : String = lines(5000, "key", ": ", escaped_words)

///|
let escapes_toml : String = lines(5000, "key", " = ", escaped_words)

///|
let escapes_json : String = lines_json(5000, "key", escaped_words)

///|
let numbers_plain : String = numbers(2000, ": ")

///|
let numbers_toml : String = numbers(2000, " = ")

///|
let numbers_json_text : String = numbers_json(2000)

///|
let list_plain : String = list(5000, "", "- ", "\n", "")

///|
let list_toml : String = list(5000, "items = [\n", "\t\"", "\",\n", "]\n")

///|
let list_json_text : String = list_json(5000)

///|
let brackets_plain : String = lines(2000, "row", ": ", brackets)

///|
let brackets_toml_text : String = lines(2000, "row", " = ", brackets_toml)

///|
let brackets_json_text : String = lines_json(2000, "row", brackets_json)

///|
let named_plain : String = lines(2000, "row", ": ", named)

///|
let named_toml_text : String = lines(2000, "row", " = ", named_toml)

///|
let named_json_text : String = lines_json(2000, "row", named_json)

///|
let nested_argentum : String = nested(300, "\t")

///|
let nested_yaml : String = nested(300, "  ")

///|
let nested_toml_text : String = nested_toml(300)

///|
let nested_json_text : String = nested_json(300)

///|
let multiline_argentum : String = multiline(500, ": \"", "\t", "\t\"\n")

///|
let multiline_yaml : String = multiline(500, ": |", "  ", "")

///|
let multiline_toml : String = multiline(500, " = \"\"\"", "", "\"\"\"\n")

///|
let multiline_json_text : String = multiline_json(500)

///|
let commented_plain : String = commented(3000, ": ", "")

///|
let commented_toml : String = commented(3000, " = ", "\"")
