// Reading each text with Argentum. Run from this folder:
//
//     moon bench --release --target native

///|
test "records 1000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(records_argentum)))
}

///|
test "strings 5000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(strings_plain)))
}

///|
test "quoted 5000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(quoted_plain)))
}

///|
test "escapes 5000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(escapes_plain)))
}

///|
test "numbers 6000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(numbers_plain)))
}

///|
test "list 5000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(list_plain)))
}

///|
test "brackets 2000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(brackets_plain)))
}

///|
test "named 2000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(named_plain)))
}

///|
test "nested 300x16: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(nested_argentum)))
}

///|
test "multiline 500x8: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(multiline_argentum)))
}

///|
test "commented 3000: argentum" (it : @bench.T) {
  it.bench(() => ignore(try! @argentum.parse(commented_plain)))
}
