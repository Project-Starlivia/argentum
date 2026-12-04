// How `stringify` writes a tree. The expected text is written by hand.

///|
fn text(value : String) -> @argentum.Value {
  Raw(String(value))
}

///|
fn number(value : Double) -> @argentum.Value {
  Raw(Number(@argentum.Number::from_double(value).unwrap()))
}

///|
fn written(value : String) -> @argentum.Value {
  Raw(Number(@argentum.Number::parse(value).unwrap()))
}

///|
/// `name: 1`
fn one(name : String) -> @argentum.Object {
  Value(name~, value=number(1), children=None)
}

///|
/// `name: value`
fn line(name : String, value : @argentum.Value) -> @argentum.RootObject {
  Object(Value(name~, value~, children=None))
}

///|
/// `name!`
fn flag(name : String) -> @argentum.Object {
  Value(name~, value=Raw(Null), children=None)
}

///|
/// `- value`
fn value_object(value : @argentum.Value) -> @argentum.RootObject {
  ListObject(ValueObject(value~, children=None))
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
test "stringify: a name without whitespace is written as it is" {
  let names = [
    "abc", "2024", "名前", "a-b", "a_b", "$ref", "-x", "-", "a:b", "a:", "a!",
    "a\"b",
  ]
  let document : @argentum.Document = [
    ..names.map(name => @argentum.RootObject::Object(one(name))),
    ..["c++", "a:", "a!", "-"].map(name => {
      @argentum.RootObject::Object(flag(name))
    }),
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
  let document : @argentum.Document = [
    ..names.map(name => @argentum.RootObject::Object(one(name))),
    Object(flag("")),
    ListObject(Object(one("x y"))),
    ListObject(Object(one(""))),
  ]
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
      #|- "x y": 1
      #|- "": 1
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
      #|- - a
      #|- -
      #|- - b: c
      #|
    ),
  )
}

///|
test "stringify: what is written is read back as the same names" {
  let names = [
    "abc", "Title", "2024", "名前", "a-b", "a b", "-x", "-", "a\"b\\c\nd\te", ":",
    "!", "", "a:b", "a:", "a!", "a!b", "::", "!!", "\"a", "#a", "[a]", "{a}", "a\tb",
    " a", "a ", "$ref", "a\"b", "a,b", "a]", "}", "true", "1",
  ]
  let pairs = fn(make : (String) -> @argentum.Value) -> @argentum.Value {
    Inline(Objects(names.map(name => { name, value: make(name), })))
  }
  let document : @argentum.Document = [
    ..names.map(name => @argentum.RootObject::Object(one(name))),
    ..names.map(name => @argentum.RootObject::Object(flag(name))),
    ..names.map(name => @argentum.RootObject::ListObject(Object(one(name)))),
    ..names.map(name => @argentum.RootObject::ListObject(Object(flag(name)))),
    line("with values", pairs(_ => number(1))),
    line("without values", pairs(_ => Raw(Null))),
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
    line("g", Raw(Boolean(true))),
    line("h", number(1.5)),
    line(
      "i",
      Inline(List([text("false"), Raw(Boolean(false)), text("0"), number(0)])),
    ),
    line("j", Inline(Objects([{ name: "k", value: text("null"), }]))),
    value_object(text("false")),
    value_object(Raw(Boolean(false))),
    value_object(text("0")),
    value_object(number(0)),
    value_object(Raw(Null)),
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
      #|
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
test "stringify: null with nothing below is `name!`, and the lines below say which they are" {
  let x : @argentum.Nested = Objects([one("x")])
  let document : @argentum.Document = [
    Object(flag("a")),
    Object(Value(name="b", value=Raw(Null), children=Some(x))),
    Object(Nested(name="c", value=x)),
    Object(Value(name="d", value=text("v"), children=Some(x))),
    line("e", Inline(Objects([{ name: "x", value: Raw(Null), }]))),
    line("f", Inline(List([Raw(Null)]))),
    ListObject(Object(flag("g"))),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a!
      #|b: null
      #|	x: 1
      #|c:
      #|	x: 1
      #|d: v
      #|	x: 1
      #|e: {x!}
      #|f: [null]
      #|
      #|- g!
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
      Inline(
        List([
          text("x"),
          text("y, z"),
          text("[w]"),
          text(""),
          text(" s"),
          text("a: b"),
          text("stop!"),
          text("line 1\nline 2"),
          Inline(List([number(1), Inline(List([]))])),
          Inline(
            Objects([
              { name: "k", value: text("v w"), },
              { name: "a,b", value: number(1), },
              { name: "on", value: Raw(Null), },
              { name: "n", value: Inline(Objects([])), },
            ]),
          ),
        ]),
      ),
    ),
    value_object(Inline(Objects([{ name: "name", value: text("build"), }]))),
    value_object(Inline(List([text("a")]))),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: [x, "y, z", "[w]", "", " s", a: b, stop!, "line 1\nline 2", [1, []], {k: v w, "a,b": 1, on!, n: {}}]
      #|
      #|- {name: build}
      #|- [a]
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
      #|d: {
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
test "stringify: lines below a value in brackets, and below a multi-line value" {
  let b : @argentum.Nested = Objects([one("b")])
  let document : @argentum.Document = [
    Object(Value(name="a", value=Inline(List([text("x")])), children=Some(b))),
    Object(
      Value(
        name="p",
        value=Inline(Objects([{ name: "x", value: number(1), }])),
        children=Some(List([ValueObject(value=text("c"), children=None)])),
      ),
    ),
    Object(Value(name="t", value=text("line 1\nline 2 "), children=Some(b))),
    ListObject(ValueObject(value=text("line 1\n\nline 3"), children=Some(b))),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|a: [x]
      #|	b: 1
      #|p: {x: 1}
      #|	- c
      #|t: "
      #|	line 1
      #|	line 2\u{20}
      #|	"
      #|	b: 1
      #|
      #|- "
      #|	line 1
      #|
      #|	line 3
      #|	"
      #|	b: 1
      #|
    ),
  )
}

///|
test "stringify: what no text reads back as is an error" {
  inspect(
    message([Object(Nested(name="a", value=Objects([])))]),
    content="nothing below a line that has to have lines below it",
  )
  inspect(
    message([Object(Nested(name="a", value=List([])))]),
    content="nothing below a line that has to have lines below it",
  )
  inspect(
    message([Object(Value(name="a", value=text("v"), children=Some(List([]))))]),
    content="nothing below a line that has to have lines below it",
  )
  let half = StringBuilder()
  half.write_string("a")
  half.write_char((0xDC00).unsafe_to_char())
  inspect(
    message([Object(one(half.to_string()))]),
    content="a name has half of a surrogate pair",
  )
  inspect(
    message([line("a", text(half.to_string()))]),
    content="a value has half of a surrogate pair",
  )
  inspect(
    message([line("a", Inline(List([text(half.to_string())])))]),
    content="a value has half of a surrogate pair",
  )
}

///|
/// `a:` lines one below the other, the last one `depth` tabs deep.
fn stairs_of(depth : Int32) -> @argentum.Object {
  let mut object = one("a")
  for _ in 0..<depth {
    object = Nested(name="a", value=Objects([object]))
  }
  object
}

///|
/// `[[…]]` with `depth` brackets.
fn brackets_of(depth : Int32) -> @argentum.Value {
  let mut value : @argentum.Value = Inline(List([]))
  for _ in 1..<depth {
    value = Inline(List([value]))
  }
  value
}

///|
test "stringify: lines and brackets are written up to 128 deep" {
  let deepest : @argentum.Document = [Object(stairs_of(128))]
  assert_eq(@argentum.parse(@argentum.stringify(deepest)), deepest)
  inspect(
    message([Object(stairs_of(129))]),
    content="lines more than 128 tabs deep",
  )
  let nested : @argentum.Document = [line("a", brackets_of(128))]
  assert_eq(@argentum.parse(@argentum.stringify(nested)), nested)
  inspect(
    message([line("a", brackets_of(129))]),
    content="values in brackets more than 128 deep",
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
    Object(one(hidden.to_string())),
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
