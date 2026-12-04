// Reading each text with moonbit-community/toml.

///|
test "records 1000: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(records_toml_text)))
}

///|
test "strings 5000: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(strings_toml)))
}

///|
test "escapes 5000: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(escapes_toml)))
}

///|
test "numbers 6000: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(numbers_toml)))
}

///|
test "list 5000: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(list_toml)))
}

///|
test "brackets 2000: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(brackets_toml_text)))
}

///|
test "named 2000: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(named_toml_text)))
}

///|
test "nested 300x16: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(nested_toml_text)))
}

///|
test "multiline 500x8: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(multiline_toml)))
}

///|
test "commented 3000: toml" (it : @bench.T) {
  it.bench(() => ignore(try! @toml.parse(commented_toml)))
}
