// Reading each text with bobzhang/yaml.

///|
test "records 1000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(records_yaml)))
}

///|
test "strings 5000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(strings_plain)))
}

///|
test "quoted 5000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(quoted_plain)))
}

///|
test "escapes 5000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(escapes_plain)))
}

///|
test "numbers 6000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(numbers_plain)))
}

///|
test "list 5000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(list_plain)))
}

///|
test "brackets 2000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(brackets_plain)))
}

///|
test "named 2000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(named_plain)))
}

///|
test "nested 300x16: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(nested_yaml)))
}

///|
test "multiline 500x8: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(multiline_yaml)))
}

///|
test "commented 3000: yaml (bobzhang)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_bobzhang.parse_yaml(commented_plain)))
}
