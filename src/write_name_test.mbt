// How the writer writes a name: as it is, or in quotes.

///|
fn value(name : String) -> @argentum.Named {
  Value(name~, value="1", line=0)
}

///|
test "write: a name without whitespace is written as it is" {
  let file : Array[@argentum.Block] = [
    Named([
      value("abc"),
      value("2024"),
      value("名前"),
      value("a-b"),
      value("a_b"),
      value("$ref"),
      value("-x"),
      value("-"),
      value("a:b"),
      value("a:"),
      value("a!"),
      value("a\"b"),
      Flag(name="c++", line=0),
      Flag(name="a:", line=0),
      Flag(name="a!", line=0),
      Flag(name="-", line=0),
    ]),
  ]
  inspect(
    @argentum.write(file),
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
test "write: any other name is quoted" {
  let file : Array[@argentum.Block] = [
    Named([
      value(""),
      value("a b"),
      value("a\tb"),
      value("a\"b\\c\nd\te"),
      value("\"a"),
      value("#a"),
      value("[a]"),
      value("{a}"),
      Flag(name="", line=0),
    ]),
    List([Named(value("x y")), Named(value(""))]),
  ]
  inspect(
    @argentum.write(file),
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
test "write: a value after `- ` that looks like a line with a name is quoted" {
  let file : Array[@argentum.Block] = [
    List([
      Unnamed("Key: v", block=None, line=0),
      Unnamed("\"a b\": 1", block=None, line=0),
      Unnamed("a-b: 1", block=None, line=0),
      Unnamed("closed !", block=None, line=0),
      Unnamed("done!", block=None, line=0),
      Unnamed("a:", block=None, line=0),
      Unnamed("Hello world!", block=None, line=0),
      Unnamed("a b: c", block=None, line=0),
      Unnamed("9:00", block=None, line=0),
      Unnamed("-5", block=None, line=0),
    ]),
  ]
  inspect(
    @argentum.write(file),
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
      #|- -5
      #|
    ),
  )
}

///|
test "write: what is written is read back as the same names" {
  let names = [
    "abc", "Title", "2024", "名前", "a-b", "a b", "-x", "-", "a\"b\\c\nd\te", ":",
    "!", "", "a:b", "a:", "a!", "a!b", "::", "!!", "\"a", "#a", "[a]", "{a}", "a\tb",
    " a", "a ", "$ref", "a\"b",
  ]
  let file : Array[@argentum.Block] = [
    Named(names.map(value)),
    Named(names.map(name => @argentum.Named::Flag(name~, line=0))),
    List(names.map(name => @argentum.ListItem::Named(value(name)))),
    List(
      names.map(name => {
        @argentum.ListItem::Named(@argentum.Named::Flag(name~, line=0))
      }),
    ),
  ]
  let back = @argentum.parse(@argentum.write(file))
  let read : Array[Array[String]] = []
  for block in back {
    match block {
      Named(lines) => read.push(lines.map(named => named.name()))
      List(items) =>
        read.push(
          items.map(item => {
            if item is Named(named) {
              named.name()
            } else {
              "?"
            }
          }),
        )
    }
  }
  assert_eq(read, [[..names, ..names], [..names, ..names]])
}
