// Reading each text with the `json` of moonbitlang/core.

///|
test "records 1000: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(records_json_text)))
}

///|
test "strings 5000: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(strings_json)))
}

///|
test "escapes 5000: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(escapes_json)))
}

///|
test "numbers 6000: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(numbers_json_text)))
}

///|
test "list 5000: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(list_json_text)))
}

///|
test "brackets 2000: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(brackets_json_text)))
}

///|
test "named 2000: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(named_json_text)))
}

///|
test "nested 300x16: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(nested_json_text)))
}

///|
test "multiline 500x8: json (core)" (it : @bench.T) {
  it.bench(() => ignore(try! @json.parse(multiline_json_text)))
}
