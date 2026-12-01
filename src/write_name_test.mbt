// How the writer writes a name: as it is, or in quotes.

///|
fn value(name : String) -> @argentum.Named {
  Value(name~, value="1", line=0)
}

///|
test "write: a name of letters, digits, and characters above ASCII is written as it is" {
  let file : Array[@argentum.Block] = [
    Named([value("abc"), value("Title"), value("2024"), value("名前")]),
  ]
  inspect(
    @argentum.write(file),
    content=(
      #|abc: 1
      #|Title: 1
      #|2024: 1
      #|名前: 1
      #|
    ),
  )
}

///|
test "write: any other name is quoted" {
  let file : Array[@argentum.Block] = [
    Named([
      value("a-b"),
      value("a b"),
      value("a_b"),
      value("a\"b\\c\nd\te"),
      Flag(name="c++", line=0),
    ]),
    List([Named(value("x y"))]),
  ]
  inspect(
    @argentum.write(file),
    content=(
      #|"a-b": 1
      #|"a b": 1
      #|"a_b": 1
      #|"a\"b\\c\nd\te": 1
      #|"c++"!
      #|
      #|- "x y": 1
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
    ]),
  ]
  inspect(
    @argentum.write(file),
    content=(
      #|- "Key: v"
      #|- "\"a b\": 1"
      #|- a-b: 1
      #|
    ),
  )
}

///|
test "write: what is written is read back as the same names" {
  let names = [
    "abc", "Title", "2024", "名前", "a-b", "a b", "-x", "a\"b\\c\nd\te", ":", "!",
  ]
  let file : Array[@argentum.Block] = [
    Named(names.map(value)),
    List(names.map(name => @argentum.ListItem::Named(value(name)))),
  ]
  let back = @argentum.parse(@argentum.write(file))
  guard back is [Named(lines), List(items)] else { fail("not two blocks") }
  assert_eq(lines.map(named => named.name()), names)
  assert_eq(
    items.map(item => if item is Named(named) { named.name() } else { "" }),
    names,
  )
}

///|
test "write: an empty name is an error" {
  let file : Array[@argentum.Block] = [Named([value("")])]
  let result : Result[String, @argentum.WriteError] = Ok(@argentum.write(file)) catch {
    error => Err(error)
  }
  assert_eq(result, Err(WriteError("an empty name")))
}
