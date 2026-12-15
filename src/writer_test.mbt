// How `stringify` writes a tree. The expected text is written by hand.

///|
fn text(value : String) -> @argentum.Value {
  String(value)
}

///|
fn number(value : Double) -> @argentum.Value {
  Number(Double(value))
}

///|
fn written(value : String) -> @argentum.Value {
  Number(@argentum.Number::parse(value).unwrap())
}

///|
/// `name: 1`
fn one(name : String) -> @argentum.Object {
  { name: Some(name), value: number(1), children: None, }
}

///|
/// `name: value`
fn line(name : String, value : @argentum.Value) -> @argentum.Object {
  { name: Some(name), value, children: None, }
}

///|
/// `name!`
fn flag(name : String) -> @argentum.Object {
  { name: Some(name), value: Null, children: None, }
}

///|
/// `- value`
fn value_object(value : @argentum.Value) -> @argentum.Object {
  { name: None, value, children: None, }
}

///|
fn message(document : @argentum.Document) -> String {
  try @argentum.stringify(document) catch {
    @argentum.WriteError(message) => message
  } noraise {
    text => "written: \{text}"
  }
}

///|
/// A value that is objects: `[…]`, `{…}`, or the lines nested in `name:`.
fn objects(all : Array[@argentum.Object]) -> @argentum.Value {
  Objects(all)
}

///|
test "stringify: a name without whitespace is written as it is" {
  let names = [
    "abc", "2024", "名前", "a-b", "a_b", "$ref", "-x", "-", "a:b", "a:", "a!",
    "a\"b",
  ]
  let document : @argentum.Document = [
    ..names.map(one),
    ..["c++", "a:", "a!", "-"].map(flag),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|abc: 1
      #|2024: 1
      #|名前: 1
      #|a-b: 1
      #|a_b: 1
      #|$ref: 1
      #|-x: 1
      #|-: 1
      #|a:b: 1
      #|a:: 1
      #|a!: 1
      #|a"b: 1
      #|c++!
      #|a:!
      #|a!!
      #|-!
      #|
    ),
  )
}

///|
test "stringify: any other name is quoted" {
  let names = ["", "a b", "a\tb", "a\"b\\c\nd\te", "\"a", "#a", "[a]", "{a}"]
  let document : @argentum.Document = [..names.map(one), flag("")]
  inspect(
    @argentum.stringify(document),
    content=(
      #|"": 1
      #|"a b": 1
      #|"a\tb": 1
      #|"a\"b\\c\nd\te": 1
      #|"\"a": 1
      #|"#a": 1
      #|"[a]": 1
      #|"{a}": 1
      #|""!
      #|
    ),
  )
}

///|
test "stringify: an object without a name is written after `- `, and one with a name is not" {
  let document : @argentum.Document = [
    one("a"),
    value_object(text("b")),
    flag("c"),
    value_object(number(2)),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: 1
      #|- b
      #|c!
      #|- 2
      #|
    ),
  )
  // `- ` before a name is an object without a name around it.
  inspect(
    @argentum.stringify(@argentum.parse("- a: 1\n- b\n- c!")),
    content=(
      #|- {a: 1}
      #|- b
      #|- {c!}
      #|
    ),
  )
}

///|
test "stringify: a string after `- ` that looks like an object is quoted" {
  let values = [
    "Key: v", "\"a b\": 1", "a-b: 1", "closed !", "done!", "a:", "Hello world!",
    "a b: c", "9:00", "-x", "- a", "-", "- b: c",
  ]
  inspect(
    @argentum.stringify(values.map(value => value_object(text(value)))),
    content=(
      #|- "Key: v"
      #|- "\"a b\": 1"
      #|- "a-b: 1"
      #|- "closed !"
      #|- "done!"
      #|- "a:"
      #|- Hello world!
      #|- a b: c
      #|- 9:00
      #|- -x
      #|- "- a"
      #|- "-"
      #|- "- b: c"
      #|
    ),
  )
  // The same inside `[…]` on one line.
  let short = [
    "Key: v", "done!", "a:", "Hello world!", "a b: c", "9:00", "-x", "- a", "-",
  ]
  let on_one_line : @argentum.Document = [
    line("l", objects(short.map(value => value_object(text(value))))),
  ]
  inspect(
    @argentum.stringify(on_one_line),
    content=(
      #|l: ["Key: v", "done!", "a:", Hello world!, a b: c, 9:00, -x, - a, -]
      #|
    ),
  )
  assert_eq(@argentum.parse(@argentum.stringify(on_one_line)), on_one_line)
  // And inside `[` over lines, where a `#` would start a comment and a `]`
  // would close the brackets. The children make the value stay in brackets.
  let over_lines : @argentum.Document = [
    {
      name: Some("l"),
      value: objects(
        [..values, "#x", "]", "}"].map(value => value_object(text(value))),
      ),
      children: Some([one("c")]),
    },
  ]
  inspect(
    @argentum.stringify(over_lines),
    content=(
      #|l: [
      #|  "Key: v"
      #|  "\"a b\": 1"
      #|  "a-b: 1"
      #|  "closed !"
      #|  "done!"
      #|  "a:"
      #|  Hello world!
      #|  a b: c
      #|  9:00
      #|  -x
      #|  - a
      #|  -
      #|  - b: c
      #|  "#x"
      #|  "]"
      #|  }
      #|  ]
      #|  c: 1
      #|
    ),
  )
  assert_eq(@argentum.parse(@argentum.stringify(over_lines)), over_lines)
}

///|
test "stringify: what is written is read back as the same names" {
  let names = [
    "abc", "Title", "2024", "名前", "a-b", "a b", "-x", "-", "a\"b\\c\nd\te", ":",
    "!", "", "a:b", "a:", "a!", "a!b", "::", "!!", "\"a", "#a", "[a]", "{a}", "a\tb",
    " a", "a ", "$ref", "a\"b", "a,b", "a]", "}", "true", "1",
  ]
  let document : @argentum.Document = [
    ..names.map(one),
    ..names.map(flag),
    // In `{…}`, with values and without.
    {
      name: Some("with values"),
      value: objects(names.map(one)),
      children: Some([one("c")]),
    },
    {
      name: Some("without values"),
      value: objects(names.map(flag)),
      children: Some([one("c")]),
    },
    // In `[…]`, next to an object without a name.
    {
      name: Some("in a list"),
      value: objects(
        [value_object(text("x")), ..names.map(one), ..names.map(flag)],
      ),
      children: Some([one("c")]),
    },
    // On nested lines: the line would be too long in brackets.
    line("nested", objects([..names.map(one), ..names.map(flag)])),
  ]
  assert_eq(@argentum.parse(@argentum.stringify(document)), document)
}

///|
test "stringify: a string that would be read as another type is quoted" {
  let document : @argentum.Document = [
    line("a", text("true")),
    line("b", text("null")),
    line("c", text("1")),
    line("d", text("-1.5e3")),
    line("e", text("True")),
    line("f", text("010")),
    line("g", Boolean(true)),
    line("h", number(1.5)),
    line(
      "i",
      objects([
        value_object(text("false")),
        value_object(Boolean(false)),
        value_object(text("0")),
        value_object(number(0)),
      ]),
    ),
    line("j", objects([line("k", text("null"))])),
    value_object(text("false")),
    value_object(Boolean(false)),
    value_object(text("0")),
    value_object(number(0)),
    value_object(Null),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: "true"
      #|b: "null"
      #|c: "1"
      #|d: "-1.5e3"
      #|e: True
      #|f: 010
      #|g: true
      #|h: 1.5
      #|i: ["false", false, "0", 0]
      #|j: {k: "null"}
      #|- "false"
      #|- false
      #|- "0"
      #|- 0
      #|- null
      #|
    ),
  )
}

///|
test "stringify: null with nothing nested is `name!`, and children are not the value" {
  let x = [one("x")]
  let document : @argentum.Document = [
    flag("a"),
    { name: Some("b"), value: Null, children: Some(x), },
    line("c", objects(x)),
    { name: Some("d"), value: text("v"), children: Some(x), },
    line("e", objects([flag("x")])),
    line("f", objects([value_object(Null)])),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a!
      #|b: null
      #|  x: 1
      #|c: {x: 1}
      #|d: v
      #|  x: 1
      #|e: {x!}
      #|f: [null]
      #|
    ),
  )
}

///|
test "stringify: a number is written as a Double is, or as its text" {
  let document : @argentum.Document = [
    line("a", number(1)),
    line("b", number(1000)),
    line("c", number(0.1)),
    line("d", number(-2.5e-10)),
    line("e", number(1.0e21)),
    line("f", written("1.0")),
    line("g", written("1e3")),
    line("h", written("9007199254740993")),
    line("i", written("1e400")),
    line("j", written("-0")),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: 1
      #|b: 1000
      #|c: 0.1
      #|d: -2.5e-10
      #|e: 1e+21
      #|f: 1
      #|g: 1000
      #|h: 9007199254740993
      #|i: 1e400
      #|j: 0
      #|
    ),
  )
}

///|
test "stringify: values in brackets" {
  let document : @argentum.Document = [
    line(
      "a",
      objects(["x", "y, z", "[w]", "", " s"].map(s => value_object(text(s)))),
    ),
    line(
      "b",
      objects(
        ["a: b", "stop!", "line 1\nline 2"].map(s => value_object(text(s))),
      ),
    ),
    // `[…]` when an object has no name, and `{…}` when all have one. Nothing
    // in it has no name, so it is `{}`.
    line(
      "c",
      objects([
        value_object(number(1)),
        value_object(objects([])),
        value_object(objects([value_object(text("a"))])),
      ]),
    ),
    line(
      "d",
      objects([
        line("k", text("v w")),
        line("a,b", number(1)),
        flag("on"),
        line("n", objects([])),
      ]),
    ),
    line("e", objects([value_object(text("x")), one("k"), flag("f")])),
    line("g", objects([])),
    value_object(objects([line("name", text("build"))])),
    value_object(objects([value_object(text("a"))])),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: [x, "y, z", "[w]", "", " s"]
      #|b: ["a: b", "stop!", "line 1\nline 2"]
      #|c: [1, {}, [a]]
      #|d: {k: v w, "a,b": 1, on!, n: {}}
      #|e: [x, k: 1, f!]
      #|g: {}
      #|- {name: build}
      #|- [a]
      #|
    ),
  )
}

///|
test "stringify: a value is in brackets when the line is at most 80 long" {
  let list = fn(length : Int32) -> @argentum.Value {
    objects([value_object(text("x".repeat(length)))])
  }
  // `n: [` and `]` are five.
  let document : @argentum.Document = [
    line("n", list(75)),
    line("n", list(76)),
    // The tab counts.
    line("p", objects([line("n", list(74))])),
    line("p", objects([line("n", list(75))])),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|n: [xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx]
      #|n:
      #|  - xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
      #|p:
      #|  n:
      #|    - xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
      #|p:
      #|  n:
      #|    - xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
      #|
    ),
  )
}

///|
test "stringify: a value that cannot be in brackets is on nested lines" {
  let with_children : @argentum.Object = {
    name: Some("r"),
    value: number(1),
    children: Some([one("s")]),
  }
  let document : @argentum.Document = [
    line("q", objects([with_children, value_object(text("t"))])),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|q:
      #|  r: 1
      #|    s: 1
      #|  - t
      #|
    ),
  )
}

///|
test "stringify: a string with the shape of something else is quoted" {
  let document : @argentum.Document = [
    line("a", text("[a]")),
    line("b", text("{a: 1}")),
    line("c", text("\"a\"")),
    line("d", text("{")),
    line("e", text("[a")),
    line("f", text("a]")),
    line("g", text("")),
    line("h", text(" a")),
    line("i", text("a\tb")),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: "[a]"
      #|b: "{a: 1}"
      #|c: "\"a\""
      #|d: "{"
      #|e: [a
      #|f: a]
      #|g: ""
      #|h: " a"
      #|i: "a\tb"
      #|
    ),
  )
}

///|
test "stringify: children nested in a line with a value in brackets, or with a multi-line value" {
  let b = [one("b")]
  let long = objects([
    value_object(text("a".repeat(45))),
    value_object(text("b".repeat(45))),
  ])
  let document : @argentum.Document = [
    {
      name: Some("a"),
      value: objects([value_object(text("x"))]),
      children: Some(b),
    },
    {
      name: Some("p"),
      value: objects([one("x")]),
      children: Some([value_object(text("c"))]),
    },
    // With children, the nested lines are the children: a value that does
    // not go on the line is in brackets over lines.
    { name: Some("l"), value: long, children: Some(b), },
    // So is the value of an object without a name.
    value_object(long),
    { name: Some("t"), value: text("line 1\nline 2 "), children: Some(b), },
    { name: None, value: text("line 1\n\nline 3"), children: Some(b), },
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: [x]
      #|  b: 1
      #|p: {x: 1}
      #|  - c
      #|l: [
      #|  aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
      #|  bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
      #|  ]
      #|  b: 1
      #|- - aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
      #|  - bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
      #|t: "
      #|  line 1
      #|  line 2\u{20}
      #|  "
      #|  b: 1
      #|- "
      #|  line 1
      #|
      #|  line 3
      #|  "
      #|  b: 1
      #|
    ),
  )
}

///|
test "stringify: what no text reads back as is an error" {
  inspect(
    message([{ name: Some("a"), value: text("v"), children: Some([]), }]),
    content="children with nothing in them",
  )
}

///|
test "stringify: half of a surrogate pair is written as it is" {
  // Whether a string is well formed is not looked at.
  let half = StringBuilder()
  half.write_string("a")
  half.write_char((0xDC00).unsafe_to_char())
  let half = half.to_string()
  assert_eq(
    @argentum.stringify([
      one(half),
      line("b", text(half)),
      line("c", objects([value_object(text(half))])),
    ]),
    half + ": 1\nb: " + half + "\nc: [" + half + "]\n",
  )
}

///|
test "stringify: a value whose objects have children is in brackets over lines, where nested lines are not the value" {
  let with_children : @argentum.Object = {
    name: Some("r"),
    value: number(1),
    children: Some([one("s")]),
  }
  let document : @argentum.Document = [
    {
      name: Some("a"),
      value: objects([with_children]),
      children: Some([one("b")]),
    },
    value_object(objects([with_children])),
    value_object(objects([with_children, value_object(text("t"))])),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: {
      #|  r: 1
      #|    s: 1
      #|  }
      #|  b: 1
      #|- r: 1
      #|    s: 1
      #|- r: 1
      #|    s: 1
      #|  - t
      #|
    ),
  )
  assert_eq(@argentum.parse(@argentum.stringify(document)), document)
}

///|
/// `a:` lines one nested in the other, the last one `depth` tabs deep.
fn stairs_of(depth : Int32) -> @argentum.Object {
  let mut object = one("a")
  for _ in 0..<depth {
    object = line("a", objects([object]))
  }
  object
}

///|
/// `[[…]]` with `depth` brackets.
fn brackets_of(depth : Int32) -> @argentum.Value {
  let mut value : @argentum.Value = objects([])
  for _ in 1..<depth {
    value = objects([value_object(value)])
  }
  value
}

///|
test "stringify: lines and brackets are written up to 128 deep" {
  // A line has at most 128 tabs, and there brackets can be 128 deep: past
  // the last tab, a value goes on its line however long that makes it.
  for depth in [128, 256] {
    let deepest : @argentum.Document = [stairs_of(depth)]
    assert_eq(@argentum.parse(@argentum.stringify(deepest)), deepest)
  }
  inspect(
    message([stairs_of(257)]),
    content=(
      #|lines nested more than 128 deep
    ),
  )
  // The children make the value stay in brackets.
  let in_brackets = fn(depth : Int32) -> @argentum.Document {
    [
      {
        name: Some("a"),
        value: brackets_of(depth),
        children: Some([one("b")]),
      },
    ]
  }
  for depth in [128, 256] {
    assert_eq(
      @argentum.parse(@argentum.stringify(in_brackets(depth))),
      in_brackets(depth),
    )
  }
  inspect(
    message(in_brackets(257)),
    content=(
      #|lines nested more than 128 deep
    ),
  )
}

///|
test "stringify: a character that cannot be written directly is escaped" {
  let hidden = StringBuilder()
  for code in [0x85, 0xFEFF, 0xFFFE] {
    hidden.write_char(code.unsafe_to_char())
  }
  let document : @argentum.Document = [
    line("a", text(hidden.to_string())),
    one(hidden.to_string()),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: "\u{85}\u{FEFF}\u{FFFE}"
      #|"\u{85}\u{FEFF}\u{FFFE}": 1
      #|
    ),
  )
  assert_eq(@argentum.parse(@argentum.stringify(document)), document)
}

///|
test "stringify: inf, -inf and nan" {
  assert_eq(
    @argentum.stringify([
      line("a", Number(Double(1.0 / 0.0))),
      line("b", Number(Double(-1.0 / 0.0))),
      line("c", Number(Double(0.0 / 0.0))),
      line("d", objects([value_object(Number(Double(1.0 / 0.0)))])),
      // The strings are quoted, to stay strings.
      line("e", text("inf")),
      line("f", text("-inf")),
      line("g", text("nan")),
      line("h", objects([value_object(text("nan"))])),
      // A name is never a number.
      line("inf", text("x")),
    ]),
    (
      #|a: inf
      #|b: -inf
      #|c: nan
      #|d: [inf]
      #|e: "inf"
      #|f: "-inf"
      #|g: "nan"
      #|h: ["nan"]
      #|inf: x
      #|
    ),
  )
}

///|
test "stringify: a number text is the text of a number a Double does not hold" {
  // As `Number::parse` gives it: written and read again, it is the same tree.
  inspect(
    message([line("a", Number(Text("1e400")))]),
    content="written: a: 1e400\n",
  )
  inspect(
    message([
      line("a", objects([value_object(Number(Text("9007199254740993")))])),
    ]),
    content="written: a: [9007199254740993]\n",
  )
  // Not the text of a number: it would be read back as a string.
  inspect(
    message([line("a", Number(Text("abc")))]),
    content="a number text that is not a number: abc",
  )
  inspect(
    message([line("a", Number(Text("NaN")))]),
    content="a number text that is not a number: NaN",
  )
  // A number a `Double` holds: it would be read back as that `Double`.
  inspect(
    message([line("a", Number(Text("1.50")))]),
    content="a number text of a number that a Double holds: 1.50",
  )
  inspect(
    message([line("a", Number(Text("nan")))]),
    content="a number text of a number that a Double holds: nan",
  )
  inspect(
    message([line("a", objects([value_object(Number(Text("1")))]))]),
    content="a number text of a number that a Double holds: 1",
  )
}

///|
test "stringify: two spaces for each object a line is nested in" {
  let document : @argentum.Document = [
    @argentum.Object::named(
      "a",
      Objects([@argentum.Object::named("b", String("c"))]),
      children=[@argentum.Object::named("d", String("e"))],
    ),
    @argentum.Object::named(
      "f",
      Objects([
        @argentum.Object::named("g", String("h"), children=[
          @argentum.Object::named("i", String("j")),
        ]),
      ]),
    ),
  ]
  inspect(
    @argentum.stringify(document),
    content="a: {b: c}\n  d: e\nf:\n  g: h\n    i: j\n",
  )
}

///|
test "stringify: a list object that is not on one line starts with its first object" {
  let long = "x".repeat(50)
  let document : @argentum.Document = [
    @argentum.Object::unnamed(
      Objects([
        @argentum.Object::named("a", String(long)),
        @argentum.Object::named("b", String(long)),
      ]),
    ),
  ]
  inspect(@argentum.stringify(document), content="- a: \{long}\n  b: \{long}\n")
}

///|
test "stringify: a list in a list that cannot be on one line" {
  let inner = @argentum.Object::unnamed(String("a"), children=[
    @argentum.Object::named("n", String("m")),
  ])
  let document : @argentum.Document = [
    @argentum.Object::unnamed(
      Objects([inner, @argentum.Object::unnamed(String("b"))]),
    ),
  ]
  inspect(@argentum.stringify(document), content="- - a\n    n: m\n  - b\n")
}

///|
test "stringify: a multi-line value is two columns deeper than its object" {
  let document : @argentum.Document = [
    @argentum.Object::named("t", String("x\ny")),
    @argentum.Object::unnamed(
      Objects([
        @argentum.Object::named("u", String("x\ny")),
        @argentum.Object::named("v", String("w".repeat(70))),
      ]),
    ),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|t: "
      #|  x
      #|  y
      #|  "
      #|- u: "
      #|    x
      #|    y
      #|    "
      #|  v: wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww
      #|
    ),
  )
}

///|
test "stringify: inside `[` over lines, an object without a name keeps its brackets" {
  let record = @argentum.Object::unnamed(
    Objects([
      @argentum.Object::named("a", String("b"), children=[
        @argentum.Object::named("c", String("d")),
      ]),
    ]),
  )
  let document : @argentum.Document = [
    @argentum.Object::named("l", Objects([record]), children=[
      @argentum.Object::named("e", String("f")),
    ]),
  ]
  let written = @argentum.stringify(document)
  inspect(
    written,
    content="l: [\n  {\n    a: b\n      c: d\n    }\n  ]\n  e: f\n",
  )
  assert_eq(@argentum.parse(written), document)
}
