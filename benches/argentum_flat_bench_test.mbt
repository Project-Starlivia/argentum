// Reading each text with Argentum into a `FlatDocument`, and going over
// everything that was read, in the tree and in the `FlatDocument`: every
// name, every string, and every number as a `Double`.

///|
/// Goes over everything in `objects`, and adds it up.
fn walk_tree(objects : Array[@argentum.Object]) -> Double {
  let mut sum = 0.0
  for object in objects {
    if object.name is Some(name) {
      sum += name.length().to_double()
    }
    match object.value {
      Raw(String(text)) => sum += text.length().to_double()
      Raw(Number(number)) => sum += number.to_double()
      Raw(Boolean(true)) => sum += 1
      Raw(Boolean(false)) | Raw(Null) => ()
      Objects(inside) => sum += walk_tree(inside)
    }
    if object.children is Some(children) {
      sum += walk_tree(children)
    }
  }
  sum
}

///|
/// The same, for a `FlatDocument`.
fn walk_flat(objects : @argentum.FlatObjects) -> Double {
  let mut sum = 0.0
  for rest = objects; !rest.is_empty(); rest = rest.rest() {
    let object = rest.head()
    if object.has_name() {
      sum += object.name().length().to_double()
    }
    match object.kind() {
      String => sum += object.string().length().to_double()
      Number => sum += object.double()
      Boolean => if object.boolean() { sum += 1 }
      Null => ()
      Objects => sum += walk_flat(object.objects())
    }
    sum += walk_flat(object.children())
  }
  sum
}

///|
test "going over the tree and the flat document adds up to the same" {
  for
    text in [
      records_argentum, strings_plain, quoted_plain, escapes_plain, numbers_plain,
      list_plain, brackets_plain, named_plain, nested_argentum, multiline_argentum,
      commented_plain,
    ] {
    let tree = walk_tree(@argentum.parse(text))
    let flat = walk_flat(@argentum.parse_flat(text).objects())
    assert_true(tree > 0)
    assert_eq(tree, flat)
  }
}

///|
test "records 1000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(records_argentum)))
}

///|
test "records 1000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(records_argentum))))
}

///|
test "records 1000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(records_argentum)).objects()))
  })
}

///|
test "strings 5000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(strings_plain)))
}

///|
test "strings 5000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(strings_plain))))
}

///|
test "strings 5000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(strings_plain)).objects()))
  })
}

///|
test "quoted 5000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(quoted_plain)))
}

///|
test "quoted 5000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(quoted_plain))))
}

///|
test "quoted 5000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(quoted_plain)).objects()))
  })
}

///|
test "escapes 5000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(escapes_plain)))
}

///|
test "escapes 5000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(escapes_plain))))
}

///|
test "escapes 5000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(escapes_plain)).objects()))
  })
}

///|
test "numbers 6000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(numbers_plain)))
}

///|
test "numbers 6000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(numbers_plain))))
}

///|
test "numbers 6000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(numbers_plain)).objects()))
  })
}

///|
test "list 5000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(list_plain)))
}

///|
test "list 5000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(list_plain))))
}

///|
test "list 5000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(list_plain)).objects()))
  })
}

///|
test "brackets 2000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(brackets_plain)))
}

///|
test "brackets 2000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(brackets_plain))))
}

///|
test "brackets 2000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(brackets_plain)).objects()))
  })
}

///|
test "named 2000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(named_plain)))
}

///|
test "named 2000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(named_plain))))
}

///|
test "named 2000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(named_plain)).objects()))
  })
}

///|
test "nested 300x16: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(nested_argentum)))
}

///|
test "nested 300x16: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(nested_argentum))))
}

///|
test "nested 300x16: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(nested_argentum)).objects()))
  })
}

///|
test "multiline 500x8: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(multiline_argentum)))
}

///|
test "multiline 500x8: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(multiline_argentum))))
}

///|
test "multiline 500x8: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(multiline_argentum)).objects()))
  })
}

///|
test "commented 3000: argentum flat" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse_flat(commented_plain)))
}

///|
test "commented 3000: argentum, read" (it : @bench.T) {
  it.bench(() => ignore(walk_tree(try! @argentum.parse(commented_plain))))
}

///|
test "commented 3000: argentum flat, read" (it : @bench.T) {
  it.bench(() => {
    ignore(walk_flat((try! @argentum.parse_flat(commented_plain)).objects()))
  })
}
