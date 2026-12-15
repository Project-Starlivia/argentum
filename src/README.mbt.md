# Argentum for MoonBit

Reads and writes [Argentum](../README.md) (`.ag`), a small data format.
The rules of the format are in [SPEC.md](../SPEC.md).

The library is two functions and the types of the tree:

| | |
|---|---|
| `parse(text)` | the text of a file as a tree |
| `stringify(document)` | a tree as the text of a file |
| `Document`, `Object`, `Value`, `Number` | the tree |
| `ParseError`, `Diagnostic` | what is wrong with a text, and where |
| `WriteError` | why a tree made by hand cannot be written |

The tree is read with `match` and `is`. There are no functions to look into it.

## Read a file

`parse` takes the text of a file. Turning the bytes of a file into text is left
to you: decode them as UTF-8.

```mbt check
///|
test "read" {
  let text =
    #|name: Argentum
    #|port: 8080
    #|tags: [red, blue]
    #|
  let document = @argentum.parse(text)
  assert_eq(document.length(), 3)
  assert_true(document[0].name is Some("name"))
  assert_true(document[0].value is String("Argentum"))
}
```

## The tree

```mbt nocheck
///|
pub type Document = Array[Object]

///|
pub(all) struct Object {
  name : String? // `None` for `- value`
  value : Value
  children : Array[Object]? // the lines nested in a line that has its value on it
}

///|
pub(all) enum Value {
  String(String)
  Boolean(Bool)
  Number(Number)
  Null // `null`, and the value of `name!`
  Objects(Array[Object]) // `[a, b]`, `{x: 1}`, or the lines nested in `name:`
}

///|
pub(all) enum Number {
  Double(Double) // with `inf`, `-inf` and `nan`
  Text(String) // a number a `Double` does not hold, as it is written
}
```

The tree holds what is written, not how:

- `[a, b]`, `{x: 1}` and the lines nested in `name:` are the same `Objects`.
- `- name: a` is an object without a name whose value holds `name`: the same as `- {name: a}`.
- `1`, `1.0` and `1e0` are the same `Double(1)`.

An object can have a value and children:

```mbt check
///|
test "a value and children" {
  let text =
    #|user: alice
    #|  age: 30
    #|server:
    #|  host: localhost
    #|
  let document = @argentum.parse(text)
  // `user: alice` has its value on the line, and the line nested in it is a child.
  assert_true(
    document[0]
    is { name: Some("user"), value: String("alice"), children: Some([_]), },
  )
  // The lines nested in `server:` are its value.
  assert_true(
    document[1]
    is { name: Some("server"), value: Objects([_]), children: None, },
  )
}
```

## Look into the tree

One kind of value, with `is`:

```mbt check
///|
test "one kind of value" {
  let document = @argentum.parse("port: 8080")
  guard document[0].value is Number(Double(port)) else {
    fail("port is not a number")
  }
  assert_eq(port, 8080)
}
```

Every kind, with `match`:

```mbt check
///|
fn describe(value : @argentum.Value) -> String {
  match value {
    String(text) => "the string \{text}"
    Boolean(flag) => "the boolean \{flag}"
    Number(number) => "the number \{number}"
    Null => "null"
    Objects(objects) => "\{objects.length()} objects"
  }
}

///|
test "every kind of value" {
  let document = @argentum.parse("a: x\nb: true\nc: 1.50\nd!\ne: [1, 2]")
  assert_eq(document.map(object => describe(object.value)), [
    "the string x", "the boolean true", "the number 1.5", "null", "2 objects",
  ])
}
```

An object by its name, with the functions an `Array` has. A name can appear more
than once, so there is a first one, and there are all of them:

```mbt check
///|
test "by name" {
  let document = @argentum.parse("item: a\nport: 8080\nitem: b")
  // The first.
  let port = document.iter().find_first(object => object.name == Some("port"))
  assert_true(port is Some({ value: Number(Double(8080)), .. }))
  // All of them.
  let items = document.filter(object => object.name == Some("item"))
  assert_eq(items.length(), 2)
  // None.
  let missing = document
    .iter()
    .find_first(object => object.name == Some("host"))
  assert_true(missing is None)
}
```

What is inside an object: the objects of its value, and its children.

```mbt check
///|
test "inside an object" {
  let text =
    #|tags: [red, blue]
    #|  note: x
    #|
  let document = @argentum.parse(text)
  guard document[0] is { value: Objects(tags), children: Some(children), .. } else {
    fail("tags has no objects or no children")
  }
  let names = tags.map(tag => tag.value)
  assert_true(names is [String("red"), String("blue")])
  assert_true(children is [{ name: Some("note"), .. }])
  // When there may be no children.
  for child in document[0].children.unwrap_or([]) {
    assert_true(child.name is Some("note"))
  }
}
```

## Numbers

A number is a `Double` when a `Double` holds it. A number it does not hold keeps
its text, so nothing is lost:

```mbt check
///|
test "numbers" {
  let document = @argentum.parse("a: 0.1\nb: 9007199254740993\nc: inf")
  assert_true(document[0].value is Number(Double(0.1)))
  assert_true(document[1].value is Number(Text("9007199254740993")))
  guard document[2].value is Number(Double(infinity)) else {
    fail("inf is not a number")
  }
  assert_true(infinity.is_inf())
  // Either one as a `Double`: the nearest one, for a `Text`.
  guard document[1].value is Number(large) else { fail("b is not a number") }
  assert_eq(large.to_double(), 9007199254740992)
}
```

`Number::parse` reads the text of a number, and chooses between the two.
`nan` is a number that is not equal to itself, so a tree with `nan` is not equal
to itself either.

## Errors

`parse` stops at the first error. The error says what is wrong and where, and
can be shown with the line it points at:

```mbt check
///|
test "an error" {
  let text = "Hello world! again"
  try @argentum.parse(text) catch {
    ParseError(diagnostic) => {
      assert_true(diagnostic.code is AfterBang)
      assert_eq(diagnostic.span.start.line, 1)
      assert_eq(diagnostic.span.start.column, 14)
      inspect(
        diagnostic.render(text, path="hello.ag"),
        content=(
          #|error[after-bang]: text after `name!`
          #| --> hello.ag:1:14
          #|  |
          #|1 | Hello world! again
          #|  |              ^^^^^
          #|  = help: `name!` has no value; write `name: value` to give one
          #|
        ),
      )
    }
  } noraise {
    _ => fail("expected an error")
  }
}
```

A column is counted in UTF-16 code units, from 1. The codes are listed in
[SPEC.md](../SPEC.md#errors).

## Write a file

```mbt check
///|
test "write" {
  let document = @argentum.parse("tags: [red, blue]\n- name: a")
  inspect(
    @argentum.stringify(document),
    content=(
      #|tags: [red, blue]
      #|- {name: a}
      #|
    ),
  )
}
```

How a value was written is not kept, so `stringify` chooses again: brackets on
one line while the line is short, nested lines or brackets over lines otherwise.
Comments are not kept either.

## Make a tree by hand

`Object::named` and `Object::unnamed` leave the children out when there are none:

```mbt check
///|
test "by hand" {
  let document : @argentum.Document = [
    @argentum.Object::named("host", String("localhost")),
    @argentum.Object::named("port", Number(Double(8080))),
    @argentum.Object::named("debug", Null),
    @argentum.Object::named(
      "tags",
      Objects([
        @argentum.Object::unnamed(String("red")),
        @argentum.Object::unnamed(String("true")),
      ]),
    ),
    @argentum.Object::named("user", String("alice"), children=[
      @argentum.Object::named("age", Number(Double(30))),
    ]),
  ]
  inspect(
    @argentum.stringify(document),
    content=(
      #|host: localhost
      #|port: 8080
      #|debug!
      #|tags: [red, "true"]
      #|user: alice
      #|  age: 30
      #|
    ),
  )
}
```

A string that would be read as something else is written in quotes.

`stringify` fails on a tree that no text is read back as:

- children that are empty: `children: Some([])`
- lines, or values in brackets, more than 128 deep
- a `Text` that `Number::parse` would not give: one that is not the text of a
  number, or that is a number a `Double` holds

What it writes is read back as the same tree.
