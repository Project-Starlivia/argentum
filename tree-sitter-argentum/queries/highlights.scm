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

(escape) @string.special

(number) @number
(boolean) @constant.builtin
(null) @constant.builtin

; `name!`
"!" @punctuation.special

; `- `
"-" @punctuation.special

[":" ","] @punctuation.delimiter

["[" "]" "{" "}"] @punctuation.bracket
