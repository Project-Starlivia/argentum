; An object with a name on a line. One inside `[…]` or `{…}` on one line is
; left out.
(document (object name: (name) @name) @item)
(nested (object name: (name) @name) @item)
(list_object (object name: (name) @name) @item)
(bracket_list (object name: (name) @name) @item)
(bracket_objects (object name: (name) @name) @item)
