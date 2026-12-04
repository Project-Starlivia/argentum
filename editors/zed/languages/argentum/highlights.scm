(comment) @comment

; A name, plain or quoted.
(name) @property

; A plain value that is read as a string, and a quoted value. A quoted name
; is a name.
(string) @string
(multi_line_quoted) @string
(object value: (quoted) @string)
(value_object value: (quoted) @string)
(pair value: (quoted) @string)
(inline_list (quoted) @string)

(escape) @string.escape

(number) @number
(boolean) @boolean
(null) @constant.builtin

; `name!`
"!" @punctuation.special

; `- `
"-" @punctuation.list_marker

[":" ","] @punctuation.delimiter

["[" "]" "{" "}"] @punctuation.bracket
