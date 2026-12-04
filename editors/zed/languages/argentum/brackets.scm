(inline_list "[" @open "]" @close)
(inline_objects "{" @open "}" @close)
((quoted "\"" @open "\"" @close) (#set! rainbow.exclude))
((multi_line_quoted "\"" @open "\"" @close) (#set! rainbow.exclude))
