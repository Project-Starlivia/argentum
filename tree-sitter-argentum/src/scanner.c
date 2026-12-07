// The scanner of the Argentum grammar: what the grammar cannot tell by
// itself, because it depends on the whole line or on the lines before it.
//
// - How deep a line is: its column. A line that is deeper than the place of
//   the object before it is nested in that object (`_indent`), and a line
//   that is shallower ends what is nested (`_dedent`).
// - What a line is: a comment, a list object (`- `), or an object.
// - Where a plain name ends: at the first `:` that whitespace or the end of
//   the line follows, or at a `!` at the end.
// - After `- `, whether an object or another `- ` follows: it is then
//   nested in the list object, and has its place where it is written.
// - How a value on a line is written, by its first and its last character
//   together, and what a plain one is read as.
// - A multi-line quoted value: its lines, and the line that closes it.
// - Brackets over lines: which lines are in them, and the line that closes
//   them.
//
// It also reads what the grammar could read by itself, because it is faster
// to read it once, here:
//
// - A plain name and a plain value inside brackets.
// - Inside quotes, the escapes and the closing `"`.
//
// And, so that every token is made in one place, the characters that are
// tokens by themselves: a quote, a bracket, `,` and `!`. The grammar makes
// no token: it only says how the tokens make the tree.
//
// And it makes as few tokens as it can. The end of a line is no token: the
// next token is that of the line that follows. The text inside quotes is in
// no token: it is passed over before an escape or the closing `"`.

#include "tree_sitter/parser.h"

#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

// The order is the order of `externals` in grammar.js.
enum TokenType {
  LINE_END,
  INDENT,
  DEDENT,
  COMMENT,
  PLAIN_NAME,
  NAME_TAIL,
  PLAIN_INLINE_NAME,
  COLON,
  DASH_WITH_OBJECT,
  DASH_WITH_VALUE,
  LINE_STRING,
  LINE_NUMBER,
  LINE_BOOLEAN,
  LINE_NULL,
  INLINE_STRING,
  INLINE_NUMBER,
  INLINE_BOOLEAN,
  INLINE_NULL,
  QUOTE,
  BRACKET,
  BRACE,
  MULTI_LINE_OPEN,
  VALUE_LINE,
  VALUE_LINE_START,
  VALUE_LINE_END,
  MULTI_LINE_CLOSE,
  OPEN_LIST,
  OPEN_OBJECTS,
  CLOSE_LIST,
  CLOSE_OBJECTS,
  LINE_WITH_NAME,
  LINE_WITHOUT_NAME,
  ESCAPE,
  QUOTE_END,
  BRACKET_END,
  BRACE_END,
  COMMA,
  BANG,
  ERROR_SENTINEL,
};

// Objects are nested at most this deep.
#define MAX_NESTING 128

// How much of the whitespace of the line that closes a multi-line quoted
// value is kept. What a value line has after that much is not compared.
#define MAX_QUOTE_INDENT 256

// The column of a place whose first line is not read yet.
#define NO_COLUMN UINT16_MAX

// What the lines at a place are.
enum Lines {
  // Objects and list objects.
  LINES,
  // The lines in `[`: each is read as what follows `- `.
  LINES_IN_LIST,
  // The lines in `{`: objects.
  LINES_IN_OBJECTS,
};

// A place where lines follow each other: that of the objects of the text,
// of the objects nested in an object, or of the lines in brackets over
// lines.
typedef struct {
  // Its column: that of its first line.
  uint16_t column;
  uint8_t lines;
} Place;

// Whether the next line closes the innermost brackets over lines.
enum Closing {
  // Not looked at yet.
  CLOSING_UNKNOWN,
  CLOSING_YES,
  CLOSING_NO,
};

typedef struct {
  // The places a line can be at. The first is that of the objects of the
  // text; each one after it is that of what is nested in the last object of
  // the one before, or in its brackets. One more than can be nested has
  // room: brackets that are too deep are an error only at their first line.
  Place places[MAX_NESTING + 2];
  // How deep the last line is nested: how many places come after the first.
  uint16_t depth;
  // A multi-line quoted value is open.
  bool multi_line;
  // The whitespace of the line that closes it, which every value line
  // starts with, and how long it is.
  uint8_t quote_indent[MAX_QUOTE_INDENT];
  uint16_t quote_indent_length;
  // The last token was empty and at the start of a line, or there was
  // none: the next one can be at the start of a line.
  bool line_start;
  // The next token is the `!` that ends a plain name: `a! : 1`.
  bool name_tail;
  // The last token was a comment: its line break is still ahead.
  bool after_comment;
  // A comment is ahead, and the line after the comments is deeper or
  // shallower: `_indent` or `_dedent` comes before the comment.
  bool unsettled;
  // The last token was a `- ` before an object or another `- `: what
  // follows it on the line is the first of the objects nested in it.
  bool after_dash;
  // Whether the line ahead, which starts with the bracket that closes the
  // innermost brackets over lines, has only that bracket. It is kept to the
  // end of the line.
  uint8_t closing;
} Scanner;

static inline void advance(TSLexer *lexer) { lexer->advance(lexer, false); }

static inline void skip(TSLexer *lexer) { lexer->advance(lexer, true); }

static inline bool is_whitespace(int32_t c) { return c == ' ' || c == '\t'; }

// At the end of the document. There the next character is 0, and asking
// the lexer is slower than looking at it.
static inline bool at_end(TSLexer *lexer) {
  return lexer->lookahead == 0 && lexer->eof(lexer);
}

static inline bool at_line_break(TSLexer *lexer) {
  return lexer->lookahead == '\n' || lexer->lookahead == '\r';
}

static inline bool at_line_end(TSLexer *lexer) {
  return at_line_break(lexer) || at_end(lexer);
}

// Where an object ends: at the end of the line, and inside brackets (`inside`)
// at `,` or a closing bracket too.
static inline bool at_object_end(TSLexer *lexer, bool inside) {
  int32_t c = lexer->lookahead;
  return at_line_end(lexer) || (inside && (c == ',' || c == ']' || c == '}'));
}

static inline bool accept(TSLexer *lexer, enum TokenType type) {
  lexer->result_symbol = type;
  return true;
}

static void take_line_break(TSLexer *lexer, bool skipped) {
  if (lexer->lookahead == '\r') {
    lexer->advance(lexer, skipped);
  }
  if (lexer->lookahead == '\n') {
    lexer->advance(lexer, skipped);
  }
}

// The column a tab at `column` goes to: the next one that is a multiple of
// 2.
static inline uint32_t next_tab_stop(uint32_t column) {
  return (column / 2 + 1) * 2;
}

static inline uint32_t column_after(uint32_t column, int32_t whitespace) {
  return whitespace == '\t' ? next_tab_stop(column) : column + 1;
}

static inline uint16_t as_column(uint32_t column) {
  return column < NO_COLUMN ? (uint16_t)column : NO_COLUMN - 1;
}

// The place of the last line.
static inline Place *top(Scanner *scanner) {
  return &scanner->places[scanner->depth];
}

// The bracket that closes the innermost brackets over lines that are open,
// or 0 when none are.
static int32_t closer(const Scanner *scanner) {
  for (uint32_t i = scanner->depth + 1; i-- > 0;) {
    uint8_t lines = scanner->places[i].lines;
    if (lines == LINES_IN_LIST) return ']';
    if (lines == LINES_IN_OBJECTS) return '}';
  }
  return 0;
}

// A line that is not blank and not a comment, as far as it says where it
// is nested.
typedef struct {
  // There is no such line: the text ends.
  bool end;
  uint32_t column;
  // It has only the bracket that closes the innermost brackets over lines.
  bool closing;
} Line;

// Reads the whitespace a line starts with, and returns the column it ends
// at. `skipped` says the whitespace is in no token.
static uint32_t read_indentation(TSLexer *lexer, bool skipped) {
  uint32_t column = 0;
  while (is_whitespace(lexer->lookahead)) {
    column = column_after(column, lexer->lookahead);
    lexer->advance(lexer, skipped);
  }
  return column;
}

// Whether what is here is the bracket `bracket` and then nothing more on
// the line. Nothing is marked.
static bool look_closing(TSLexer *lexer, int32_t bracket) {
  if (bracket == 0 || lexer->lookahead != bracket) return false;
  advance(lexer);
  while (is_whitespace(lexer->lookahead)) advance(lexer);
  return at_line_end(lexer);
}

// Passes over blank lines and comments, from the start of a line, and looks
// at the line after them. Nothing is marked.
static Line look_line(const Scanner *scanner, TSLexer *lexer) {
  Line line = {false, 0, false};
  for (;;) {
    line.column = read_indentation(lexer, false);
    if (at_end(lexer)) {
      line.end = true;
      return line;
    }
    if (at_line_break(lexer)) {
      take_line_break(lexer, false);
      continue;
    }
    if (lexer->lookahead != '#') {
      line.closing = look_closing(lexer, closer(scanner));
      return line;
    }
    while (!at_end(lexer) && lexer->lookahead != '\n') advance(lexer);
  }
}

// Where a line is, against the place of the last line.
enum Step {
  // At that place: it follows the object before it.
  STEP_NONE,
  // It is the first line at that place, and sets its column.
  STEP_FIRST,
  // It is deeper: it is nested in the object before it.
  STEP_OPEN,
  // It is shallower, or it closes brackets that place is in: what is nested
  // there ends.
  STEP_CLOSE,
  // It is shallower than the lines in brackets, or than the text: it is at
  // the place of no object it can follow.
  STEP_UNMATCHED,
};

static enum Step step_of(Scanner *scanner, Line line) {
  Place *place = top(scanner);
  if (line.end) return scanner->depth > 0 ? STEP_CLOSE : STEP_NONE;
  if (line.closing) return place->lines == LINES ? STEP_CLOSE : STEP_NONE;
  if (place->column == NO_COLUMN) return STEP_FIRST;
  uint16_t column = as_column(line.column);
  if (column > place->column) return STEP_OPEN;
  if (column == place->column) return STEP_NONE;
  // The objects outside brackets are not looked at inside them.
  if (place->lines != LINES || scanner->depth == 0) return STEP_UNMATCHED;
  return STEP_CLOSE;
}

// Whether `_indent` or `_dedent` comes before the line.
static inline bool is_unsettled(Scanner *scanner, Line line) {
  enum Step step = step_of(scanner, line);
  return step == STEP_OPEN || step == STEP_CLOSE;
}

// Adds a place at `column`. `false` if it would be nested too deep.
static bool add_place(Scanner *scanner, uint32_t column, enum Lines lines) {
  if (scanner->depth >= MAX_NESTING) return false;
  scanner->depth++;
  top(scanner)->column = as_column(column);
  top(scanner)->lines = (uint8_t)lines;
  return true;
}

// What is here cannot be read. The rest of the line is a token the grammar
// has no place for: an error. Without it, the parser could go on as if the
// line were not there.
static bool reject(TSLexer *lexer) {
  while (!at_line_end(lexer)) advance(lexer);
  lexer->mark_end(lexer);
  return accept(lexer, ERROR_SENTINEL);
}

// Adds the place of a line that is nested, or takes away the one a line
// ends: `_indent` or `_dedent`, which are empty.
static bool take_step(Scanner *scanner, TSLexer *lexer, enum Step step,
                      uint32_t column) {
  scanner->line_start = true;
  if (step == STEP_CLOSE) {
    scanner->depth--;
    return accept(lexer, DEDENT);
  }
  if (!add_place(scanner, column, LINES)) return reject(lexer);
  return accept(lexer, INDENT);
}

static int hex_value(int32_t c) {
  if (c >= '0' && c <= '9') return c - '0';
  if (c >= 'a' && c <= 'f') return c - 'a' + 10;
  if (c >= 'A' && c <= 'F') return c - 'A' + 10;
  return -1;
}

// The form of a number, one character at a time.
enum NumberState {
  NUMBER_START,
  NUMBER_MINUS,
  NUMBER_ZERO,
  NUMBER_INTEGER,
  NUMBER_DOT,
  NUMBER_FRACTION,
  NUMBER_E,
  NUMBER_SIGN,
  NUMBER_EXPONENT,
  NUMBER_NONE,
};

static enum NumberState number_step(enum NumberState state, int32_t c) {
  bool digit = c >= '0' && c <= '9';
  bool e = c == 'e' || c == 'E';
  switch (state) {
    case NUMBER_START:
      if (c == '-') return NUMBER_MINUS;
      // fall through
    case NUMBER_MINUS:
      if (c == '0') return NUMBER_ZERO;
      return digit ? NUMBER_INTEGER : NUMBER_NONE;
    case NUMBER_ZERO:
      if (c == '.') return NUMBER_DOT;
      return e ? NUMBER_E : NUMBER_NONE;
    case NUMBER_INTEGER:
      if (digit) return NUMBER_INTEGER;
      if (c == '.') return NUMBER_DOT;
      return e ? NUMBER_E : NUMBER_NONE;
    case NUMBER_DOT:
      return digit ? NUMBER_FRACTION : NUMBER_NONE;
    case NUMBER_FRACTION:
      if (digit) return NUMBER_FRACTION;
      return e ? NUMBER_E : NUMBER_NONE;
    case NUMBER_E:
      if (c == '+' || c == '-') return NUMBER_SIGN;
      // fall through
    case NUMBER_SIGN:
    case NUMBER_EXPONENT:
      return digit ? NUMBER_EXPONENT : NUMBER_NONE;
    default:
      return NUMBER_NONE;
  }
}

static bool is_number(enum NumberState state) {
  return state == NUMBER_ZERO || state == NUMBER_INTEGER ||
         state == NUMBER_FRACTION || state == NUMBER_EXPONENT;
}

static bool is_word(const char *word, uint32_t length, const char *expected) {
  uint32_t i = 0;
  for (; expected[i] != 0; i++) {
    if (i >= length || word[i] != expected[i]) return false;
  }
  return i == length;
}

// A plain value while it is read: what is needed to say what it is read as.
typedef struct {
  // How long it is, without the whitespace after it.
  uint32_t length;
  // How much whitespace is after its last character.
  uint32_t whitespace;
  bool one_word;
  char word[5];
  enum NumberState number;
} Plain;

static inline Plain plain_new(void) {
  Plain plain = {0, 0, true, {0}, NUMBER_START};
  return plain;
}

// Takes the next character. It is added to `plain`, if there is one.
static inline void take(TSLexer *lexer, Plain *plain) {
  int32_t c = lexer->lookahead;
  advance(lexer);
  if (plain == NULL) return;
  if (is_whitespace(c)) {
    plain->whitespace++;
    return;
  }
  if (plain->whitespace > 0) {
    plain->one_word = false;
    plain->length += plain->whitespace;
    plain->whitespace = 0;
  }
  if (plain->length < 5) plain->word[plain->length] = c < 0x80 ? (char)c : 0;
  plain->length++;
  plain->number = number_step(plain->number, c);
}

// Reads a plain value to its end, and says what it is read as. `plain` has
// what is already taken of it. The token ends after the last character
// that is not whitespace.
//
// `inside` says the value is inside brackets: it ends at `,` or a bracket
// too.
static bool scan_plain_value(TSLexer *lexer, Plain *plain, bool inside) {
  // Whether the last character taken can be the last of the value, and the
  // end of the token is not marked after it yet.
  bool unmarked = plain->length > 0 && plain->whitespace == 0;
  for (;;) {
    int32_t c = lexer->lookahead;
    bool end = at_object_end(lexer, inside) ||
               (inside && (c == '[' || c == '{'));
    if (end || is_whitespace(c)) {
      if (unmarked) lexer->mark_end(lexer);
      unmarked = false;
      if (end) break;
    } else {
      unmarked = true;
    }
    take(lexer, plain);
  }
  // The four tokens of a value inside brackets are in the order of those
  // of a value on a line.
  int string = inside ? INLINE_STRING : LINE_STRING;
  const char *word = plain->word;
  if (plain->one_word) {
    if (is_word(word, plain->length, "true") ||
        is_word(word, plain->length, "false")) {
      return accept(lexer, (enum TokenType)(string + 2));
    }
    if (is_word(word, plain->length, "null")) {
      return accept(lexer, (enum TokenType)(string + 3));
    }
    if (is_number(plain->number) || is_word(word, plain->length, "inf") ||
        is_word(word, plain->length, "-inf") ||
        is_word(word, plain->length, "nan")) {
      return accept(lexer, (enum TokenType)(string + 1));
    }
  }
  return accept(lexer, (enum TokenType)string);
}

// Reads a plain name and looks at the `:` or `!` after it. `false` if what
// is here is not `name: …`, `name:` or `name!`. The token ends where the
// name ends; `length` is how much of the name is already taken.
//
// `inside` says the name is inside brackets: it ends at `,` or a closing
// bracket too, and has no bracket in it. A `:` right before one of them ends
// the name as well: no value follows it, and the grammar sees the error.
// `look` says nothing is marked: the name is only looked at.
// `plain`, if there is one, gets every character that is taken: what is not
// a name can then be read on as a plain value.
static bool scan_plain_name(Scanner *scanner, TSLexer *lexer, bool inside,
                            bool look, uint32_t length, Plain *plain) {
  // Whether the last character taken is `!`. The end of the token is then
  // marked before it.
  bool bang = false;
  for (;;) {
    int32_t c = lexer->lookahead;
    if (is_whitespace(c) || at_object_end(lexer, inside)) break;
    if (inside && (c == '[' || c == '{')) return false;
    if (c == ':') {
      if (!look) lexer->mark_end(lexer);
      take(lexer, plain);
      if (is_whitespace(lexer->lookahead) || at_object_end(lexer, inside)) {
        return length > 0;
      }
      length++;
      bang = false;
      continue;
    }
    if (c == '!') {
      if (!look) lexer->mark_end(lexer);
      take(lexer, plain);
      length++;
      bang = true;
      continue;
    }
    take(lexer, plain);
    length++;
    bang = false;
  }
  if (length == 0) return false;
  if (!is_whitespace(lexer->lookahead)) {
    // The line or the object ends here: `name!`.
    return bang && length >= 2;
  }
  // Whitespace, and then the `:` or the `!`, or the end after a `!`.
  if (!bang && !look) lexer->mark_end(lexer);
  while (is_whitespace(lexer->lookahead)) take(lexer, plain);
  if (bang && at_object_end(lexer, inside)) return length >= 2;
  if (lexer->lookahead == ':') {
    take(lexer, plain);
    if (!is_whitespace(lexer->lookahead) && !at_object_end(lexer, inside)) {
      return false;
    }
    // `a! : 1`: the `!` is in the name, and it is the next token.
    if (bang && !look) scanner->name_tail = true;
    return true;
  }
  if (bang) return false;
  if (lexer->lookahead == '!') {
    take(lexer, plain);
    while (is_whitespace(lexer->lookahead)) take(lexer, plain);
    return at_object_end(lexer, inside);
  }
  return false;
}

// Reads the plain name of a line, or what is there instead of one.
static bool scan_name(Scanner *scanner, TSLexer *lexer, uint32_t length) {
  // A quoted name: its first token is the quote.
  if (length == 0 && lexer->lookahead == '"') {
    advance(lexer);
    lexer->mark_end(lexer);
    return accept(lexer, QUOTE);
  }
  if (scan_plain_name(scanner, lexer, false, false, length, NULL)) {
    return accept(lexer, PLAIN_NAME);
  }
  scanner->name_tail = false;
  return reject(lexer);
}

// Reads an escape, from its `\`: `\\`, `\"`, `\n`, `\t`, or `\u{…}` with 1
// to 6 hex digits of a Unicode scalar value. `false` if what is here is not
// one. Nothing is marked.
static bool scan_escape(TSLexer *lexer) {
  advance(lexer);
  int32_t e = lexer->lookahead;
  if (e == '\\' || e == '"' || e == 'n' || e == 't') {
    advance(lexer);
    return true;
  }
  if (e != 'u') return false;
  advance(lexer);
  if (lexer->lookahead != '{') return false;
  advance(lexer);
  uint32_t code = 0;
  uint32_t digits = 0;
  while (digits < 7 && hex_value(lexer->lookahead) >= 0) {
    code = code * 16 + (uint32_t)hex_value(lexer->lookahead);
    digits++;
    advance(lexer);
  }
  if (lexer->lookahead != '}' || digits < 1 || digits > 6) return false;
  advance(lexer);
  return code <= 0x10FFFF && (code < 0xD800 || code > 0xDFFF);
}

// Inside quotes on one line: the next escape, or the `"` that closes them.
// The text before it is passed over: it is in no token.
static bool scan_quoted(TSLexer *lexer) {
  for (;;) {
    int32_t c = lexer->lookahead;
    if (c == '"') {
      advance(lexer);
      lexer->mark_end(lexer);
      return accept(lexer, QUOTE_END);
    }
    if (c == '\\') {
      if (!scan_escape(lexer)) return false;
      lexer->mark_end(lexer);
      return accept(lexer, ESCAPE);
    }
    // Not closed.
    if (at_line_end(lexer)) return false;
    skip(lexer);
  }
}

// Whether what follows `- ` and starts with `"` is exactly an object with a
// quoted name: well-formed quotes, then only whitespace, then `:` or `!`.
// Nothing is marked.
static bool look_quoted_name(TSLexer *lexer) {
  advance(lexer);
  for (;;) {
    if (at_line_end(lexer)) return false;
    if (lexer->lookahead == '\\') {
      if (!scan_escape(lexer)) return false;
      continue;
    }
    int32_t c = lexer->lookahead;
    advance(lexer);
    if (c == '"') break;
  }
  while (is_whitespace(lexer->lookahead)) advance(lexer);
  if (lexer->lookahead == '!') {
    advance(lexer);
    while (is_whitespace(lexer->lookahead)) advance(lexer);
    return at_line_end(lexer);
  }
  if (lexer->lookahead == ':') {
    advance(lexer);
    return is_whitespace(lexer->lookahead) || at_line_end(lexer);
  }
  return false;
}

// Whether what is here, after `- ` or on a line in `[`, is exactly an
// object with a name. If not, it is a value. Nothing is marked.
static bool look_name(Scanner *scanner, TSLexer *lexer) {
  if (lexer->lookahead == '"') return look_quoted_name(lexer);
  if (lexer->lookahead == '[' || lexer->lookahead == '{' ||
      at_line_end(lexer)) {
    return false;
  }
  return scan_plain_name(scanner, lexer, false, true, 0, NULL);
}

// The `-` of a list object is taken, and whitespace or the end of the line
// follows it. `column` is the column of the `-`. Says whether an object or
// another `- ` follows: it has its place at the column where it is
// written.
static bool scan_dash(Scanner *scanner, TSLexer *lexer, uint32_t column) {
  lexer->mark_end(lexer);
  column++;
  while (is_whitespace(lexer->lookahead)) {
    column = column_after(column, lexer->lookahead);
    advance(lexer);
  }
  bool object;
  if (lexer->lookahead == '-') {
    advance(lexer);
    // `- - a`, or a name that starts with `-`: `- -x: 1`.
    object = is_whitespace(lexer->lookahead) || at_line_end(lexer) ||
            scan_plain_name(scanner, lexer, false, true, 1, NULL);
  } else {
    object = look_name(scanner, lexer);
  }
  if (!object) return accept(lexer, DASH_WITH_VALUE);
  if (!add_place(scanner, column, LINES)) return reject(lexer);
  scanner->after_dash = true;
  return accept(lexer, DASH_WITH_OBJECT);
}

// What follows a `- ` and is nested in it: another `- `, or a name.
static bool scan_after_dash(Scanner *scanner, TSLexer *lexer) {
  while (is_whitespace(lexer->lookahead)) skip(lexer);
  if (lexer->lookahead != '-') return scan_name(scanner, lexer, 0);
  advance(lexer);
  if (is_whitespace(lexer->lookahead) || at_line_end(lexer)) {
    return scan_dash(scanner, lexer, top(scanner)->column);
  }
  return scan_name(scanner, lexer, 1);
}

// Looks from the end of the line that opens a multi-line quoted value for
// the line that closes it: the first line that is whitespace and then only
// `"`. Its whitespace is kept. Nothing is marked.
static void look_closing_line(Scanner *scanner, TSLexer *lexer) {
  scanner->quote_indent_length = 0;
  while (!at_end(lexer)) {
    take_line_break(lexer, false);
    uint32_t length = 0;
    uint8_t indent[MAX_QUOTE_INDENT];
    while (is_whitespace(lexer->lookahead)) {
      if (length < MAX_QUOTE_INDENT) indent[length] = (uint8_t)lexer->lookahead;
      length++;
      advance(lexer);
    }
    if (lexer->lookahead == '"') {
      advance(lexer);
      while (is_whitespace(lexer->lookahead)) advance(lexer);
      if (at_line_end(lexer)) {
        scanner->quote_indent_length = length < UINT16_MAX ? (uint16_t)length : UINT16_MAX;
        for (uint32_t i = 0; i < length && i < MAX_QUOTE_INDENT; i++) {
          scanner->quote_indent[i] = indent[i];
        }
        return;
      }
    }
    while (!at_line_end(lexer)) advance(lexer);
  }
}

// Reads the value of a line, which goes to the end of the line.
//
// One that starts with `"`, `[` or `{` is told by its last character too.
// Alone, the character opens a value over lines. With the character that
// closes it at the end, the token is that first character, and the grammar
// reads what follows. Anything else is a plain value.
static bool scan_line_value(Scanner *scanner, TSLexer *lexer) {
  int32_t first = lexer->lookahead;
  if (first != '"' && first != '[' && first != '{') {
    Plain plain = plain_new();
    return scan_plain_value(lexer, &plain, false);
  }
  advance(lexer);
  lexer->mark_end(lexer);
  int32_t last = 0;
  while (!at_line_end(lexer)) {
    if (!is_whitespace(lexer->lookahead)) last = lexer->lookahead;
    advance(lexer);
  }
  if (last == 0) {
    if (first == '"') {
      scanner->multi_line = true;
      look_closing_line(scanner, lexer);
      return accept(lexer, MULTI_LINE_OPEN);
    }
    // The lines in the brackets have a place. Its column is that of the
    // first of them, whatever it is. Here it may be one deeper than can be
    // nested: only a line in the brackets is an error.
    scanner->depth++;
    top(scanner)->column = NO_COLUMN;
    top(scanner)->lines = first == '[' ? LINES_IN_LIST : LINES_IN_OBJECTS;
    return accept(lexer, first == '[' ? OPEN_LIST : OPEN_OBJECTS);
  }
  if (first == '"' && last == '"') return accept(lexer, QUOTE);
  if (first == '[' && last == ']') return accept(lexer, BRACKET);
  if (first == '{' && last == '}') return accept(lexer, BRACE);
  // A plain string. The whitespace after it is in the token: the end could
  // not be marked while the line was looked at.
  lexer->mark_end(lexer);
  return accept(lexer, LINE_STRING);
}

// A multi-line quoted value is open. From the end of a line, reads what is
// on the next line that is not blank: the `"` that closes the value, or a
// value line. The line break before it, and the whitespace of the closing
// line that it starts with, are passed over.
//
// A value line without an escape is one token. In one with an escape, the
// tokens are what is before the first escape, which can be nothing, the
// escapes, and an empty one where the line ends. The text after an escape
// is passed over: it is in no token.
static bool scan_multi_line(Scanner *scanner, TSLexer *lexer,
                            const bool *valid, bool recovery) {
  if (valid[ESCAPE] && !recovery) {
    // In a value line, after its start. An empty token ends it only if
    // text was passed over: the line then ends where that text ends.
    bool text = false;
    while (!at_line_end(lexer) && lexer->lookahead != '\\' &&
           lexer->lookahead != '"') {
      skip(lexer);
      text = true;
    }
    if (lexer->lookahead == '\\') {
      if (!scan_escape(lexer)) return false;
      lexer->mark_end(lexer);
      return accept(lexer, ESCAPE);
    }
    // The grammar has no place for a `"` here.
    if (lexer->lookahead == '"') return false;
    if (text && valid[VALUE_LINE_END]) {
      lexer->mark_end(lexer);
      return accept(lexer, VALUE_LINE_END);
    }
  }
  // Whitespace at the end of a line is passed over.
  while (is_whitespace(lexer->lookahead)) skip(lexer);
  if (!at_line_end(lexer)) return false;
  for (;;) {
    if (at_end(lexer)) {
      // Not closed. The value ends here, and the grammar sees the error.
      scanner->multi_line = false;
      return accept(lexer, ERROR_SENTINEL);
    }
    take_line_break(lexer, true);
    lexer->mark_end(lexer);
    // The whitespace of the closing line, character for character.
    uint32_t length = 0;
    bool same = true;
    while (length < scanner->quote_indent_length &&
           is_whitespace(lexer->lookahead)) {
      if (length < MAX_QUOTE_INDENT &&
          lexer->lookahead != scanner->quote_indent[length]) {
        same = false;
      }
      skip(lexer);
      length++;
    }
    if (length < scanner->quote_indent_length || !same) {
      // A blank line is an empty line of the value: it needs no whitespace.
      while (is_whitespace(lexer->lookahead)) skip(lexer);
      if (at_line_end(lexer)) continue;
      // The line does not start with that whitespace. The value goes on
      // after it.
      return reject(lexer);
    }
    if (lexer->lookahead == '"') {
      advance(lexer);
      lexer->mark_end(lexer);
      while (is_whitespace(lexer->lookahead)) advance(lexer);
      // Text after the `"` is an unescaped quote in a value line.
      if (!at_line_end(lexer)) return accept(lexer, ERROR_SENTINEL);
      scanner->multi_line = false;
      scanner->closing = CLOSING_UNKNOWN;
      return accept(lexer, MULTI_LINE_CLOSE);
    }
    // Only whitespace is a blank line too.
    bool blank = true;
    while (!at_line_end(lexer)) {
      int32_t c = lexer->lookahead;
      // The line has an escape, or a `"` the grammar has no place for.
      if (c == '\\' || c == '"') {
        lexer->mark_end(lexer);
        return accept(lexer, VALUE_LINE_START);
      }
      if (!is_whitespace(c)) blank = false;
      advance(lexer);
    }
    if (blank) continue;
    lexer->mark_end(lexer);
    return accept(lexer, VALUE_LINE);
  }
}

// At the end of the text: everything that is nested ends. Brackets that are
// still open get a `_dedent` too, which the grammar has no place for.
static bool scan_end(Scanner *scanner, TSLexer *lexer) {
  if (scanner->depth == 0) return false;
  scanner->depth--;
  scanner->line_start = true;
  return accept(lexer, DEDENT);
}

// At the start of a line: passes over blank lines, and reads a comment,
// `_indent` or `_dedent`, or the first token of the line.
//
// `after_line` says the end of a line was just passed. A comment that comes
// then is not read yet: the line after the comments is looked at first, and
// an empty token keeps whether it is deeper or shallower. If it is, a
// comment comes after the `_indent` or the `_dedent`.
static bool scan_line_start(Scanner *scanner, TSLexer *lexer,
                            bool after_line) {
  // `_indent` and `_dedent` are empty, and stay before the line.
  lexer->mark_end(lexer);
  for (;;) {
    uint32_t column = read_indentation(lexer, true);
    if (at_end(lexer)) return scan_end(scanner, lexer);
    if (at_line_break(lexer)) {
      take_line_break(lexer, true);
      continue;
    }
    if (lexer->lookahead == '#' && after_line) {
      scanner->unsettled = is_unsettled(scanner, look_line(scanner, lexer));
      scanner->line_start = true;
      return accept(lexer, LINE_END);
    }
    if (lexer->lookahead == '#' && scanner->unsettled) {
      Line line = look_line(scanner, lexer);
      enum Step step = step_of(scanner, line);
      scanner->unsettled = false;
      if (step != STEP_OPEN && step != STEP_CLOSE) return false;
      bool taken = take_step(scanner, lexer, step, line.column);
      scanner->unsettled = is_unsettled(scanner, line);
      return taken;
    }
    if (lexer->lookahead == '#') {
      while (!at_end(lexer) && lexer->lookahead != '\n') {
        int32_t c = lexer->lookahead;
        advance(lexer);
        if (c != '\r') lexer->mark_end(lexer);
      }
      scanner->after_comment = true;
      return accept(lexer, COMMENT);
    }
    // A line that starts with the bracket that closes the innermost
    // brackets: whether it has only that bracket is looked at first, and an
    // empty token keeps it. The line is then read from its start again.
    int32_t bracket = closer(scanner);
    if (scanner->closing == CLOSING_UNKNOWN && bracket != 0 &&
        lexer->lookahead == bracket) {
      scanner->closing = look_closing(lexer, bracket) ? CLOSING_YES : CLOSING_NO;
      scanner->line_start = true;
      return accept(lexer, LINE_END);
    }
    Line line = {false, column, scanner->closing == CLOSING_YES};
    enum Step step = step_of(scanner, line);
    if (step == STEP_OPEN || step == STEP_CLOSE) {
      return take_step(scanner, lexer, step, column);
    }
    if (step == STEP_UNMATCHED) return reject(lexer);
    Place *place = top(scanner);
    if (line.closing) {
      // The brackets end, and lines are compared with the objects outside
      // them again.
      bool list = place->lines == LINES_IN_LIST;
      scanner->depth--;
      scanner->closing = CLOSING_UNKNOWN;
      advance(lexer);
      lexer->mark_end(lexer);
      return accept(lexer, list ? CLOSE_LIST : CLOSE_OBJECTS);
    }
    // A line in brackets that are nested too deep.
    if (scanner->depth > MAX_NESTING) return reject(lexer);
    if (step == STEP_FIRST) place->column = as_column(column);
    if (place->lines == LINES_IN_LIST) {
      // An empty token says whether the object on the line has a name.
      lexer->mark_end(lexer);
      return accept(lexer, look_name(scanner, lexer) ? LINE_WITH_NAME : LINE_WITHOUT_NAME);
    }
    if (lexer->lookahead == '-') {
      advance(lexer);
      if (is_whitespace(lexer->lookahead) || at_line_end(lexer)) {
        // Inside `{` a line is an object with a name.
        if (place->lines == LINES_IN_OBJECTS) return reject(lexer);
        return scan_dash(scanner, lexer, column);
      }
      // `-x: 1`: a name.
      return scan_name(scanner, lexer, 1);
    }
    if (lexer->lookahead == '[' || lexer->lookahead == '{') {
      return reject(lexer);
    }
    return scan_name(scanner, lexer, 0);
  }
}

// One character that is a token by itself: a quote, a bracket, `,` or `!`.
// `false` if the grammar has no place for it here.
static bool scan_mark(TSLexer *lexer, const bool *valid) {
  enum TokenType type;
  switch (lexer->lookahead) {
    case '"': type = QUOTE; break;
    case '[': type = BRACKET; break;
    case '{': type = BRACE; break;
    case ']': type = BRACKET_END; break;
    case '}': type = BRACE_END; break;
    case ',': type = COMMA; break;
    case '!': type = BANG; break;
    default: return false;
  }
  if (!valid[type]) return false;
  advance(lexer);
  lexer->mark_end(lexer);
  return accept(lexer, type);
}

// Inside a line, after its first token.
static bool scan_in_line(Scanner *scanner, TSLexer *lexer, const bool *valid,
                         bool recovery) {
  while (is_whitespace(lexer->lookahead)) skip(lexer);
  if (at_end(lexer)) return scan_end(scanner, lexer);
  if (at_line_break(lexer)) {
    // The line ends, and no token says so: the next one is that of the
    // line that follows.
    take_line_break(lexer, true);
    scanner->closing = CLOSING_UNKNOWN;
    return scan_line_start(scanner, lexer, true);
  }
  if (recovery) return scan_mark(lexer, valid);
  if (valid[ESCAPE]) return scan_quoted(lexer);
  int32_t c = lexer->lookahead;
  if (valid[PLAIN_NAME] && !valid[DASH_WITH_VALUE] && !valid[CLOSE_OBJECTS]) {
    // On a line in `[`, where an object follows: only a name can come.
    return scan_name(scanner, lexer, 0);
  }
  if (valid[PLAIN_INLINE_NAME] || valid[INLINE_STRING]) {
    // Inside brackets. The grammar has no place for an empty value.
    if (c == '"' || c == '[' || c == '{' || at_object_end(lexer, true)) {
      return scan_mark(lexer, valid);
    }
    // What is not exactly `name: …` or `name!` is a value: it is read on
    // from where the name ended. In `{…}` the grammar has no place for it.
    Plain plain = plain_new();
    if (valid[PLAIN_INLINE_NAME] &&
        scan_plain_name(scanner, lexer, true, false, 0, &plain)) {
      return accept(lexer, PLAIN_INLINE_NAME);
    }
    scanner->name_tail = false;
    return scan_plain_value(lexer, &plain, true);
  }
  if (valid[COLON] && c == ':') {
    advance(lexer);
    lexer->mark_end(lexer);
    return (is_whitespace(lexer->lookahead) || at_line_end(lexer)) &&
           accept(lexer, COLON);
  }
  if (valid[LINE_STRING]) return scan_line_value(scanner, lexer);
  if (scan_mark(lexer, valid)) return true;
  // Where a line can start, the line before it is complete: nothing more
  // can be on it.
  if (valid[PLAIN_NAME] || valid[LINE_WITHOUT_NAME] || valid[DEDENT]) {
    return reject(lexer);
  }
  return false;
}

static bool scan(Scanner *scanner, TSLexer *lexer, const bool *valid) {
  // Every token is valid only while the parser recovers from an error.
  bool recovery = valid[ERROR_SENTINEL];
  bool line_start = scanner->line_start || recovery;
  scanner->line_start = false;
  if (scanner->multi_line) {
    return scan_multi_line(scanner, lexer, valid, recovery);
  }
  if (scanner->name_tail) {
    scanner->name_tail = false;
    if (lexer->lookahead == '!') {
      advance(lexer);
      lexer->mark_end(lexer);
      return accept(lexer, NAME_TAIL);
    }
  }
  if (scanner->after_dash) {
    scanner->after_dash = false;
    if (!recovery) return scan_after_dash(scanner, lexer);
  }
  if (scanner->after_comment) {
    scanner->after_comment = false;
    if (at_line_break(lexer)) {
      take_line_break(lexer, true);
      return scan_line_start(scanner, lexer, false);
    }
  }
  if (at_end(lexer)) return scan_end(scanner, lexer);
  if (line_start && lexer->get_column(lexer) == 0) {
    return scan_line_start(scanner, lexer, false);
  }
  return scan_in_line(scanner, lexer, valid, recovery);
}

static void reset(Scanner *scanner) {
  scanner->depth = 0;
  scanner->places[0].column = NO_COLUMN;
  scanner->places[0].lines = LINES;
  scanner->multi_line = false;
  scanner->quote_indent_length = 0;
  scanner->line_start = true;
  scanner->name_tail = false;
  scanner->after_comment = false;
  scanner->unsettled = false;
  scanner->after_dash = false;
  scanner->closing = CLOSING_UNKNOWN;
}

void *tree_sitter_argentum_external_scanner_create(void) {
  Scanner *scanner = calloc(1, sizeof(Scanner));
  if (scanner != NULL) reset(scanner);
  return scanner;
}

void tree_sitter_argentum_external_scanner_destroy(void *payload) {
  free(payload);
}

// What is kept: the flags, how many places there are, three bytes for each
// place, and for an open multi-line quoted value the whitespace of its
// closing line. It is less than TREE_SITTER_SERIALIZATION_BUFFER_SIZE.
unsigned tree_sitter_argentum_external_scanner_serialize(void *payload,
                                                         char *buffer) {
  Scanner *scanner = (Scanner *)payload;
  unsigned size = 0;
  buffer[size++] = (char)((scanner->multi_line ? 1 : 0) |
                          (scanner->line_start ? 2 : 0) |
                          (scanner->name_tail ? 4 : 0) |
                          (scanner->after_comment ? 8 : 0) |
                          (scanner->unsettled ? 16 : 0) |
                          (scanner->after_dash ? 32 : 0) |
                          (scanner->closing << 6));
  buffer[size++] = (char)scanner->depth;
  for (unsigned i = 0; i <= scanner->depth; i++) {
    Place place = scanner->places[i];
    buffer[size++] = (char)(place.column & 0xFF);
    buffer[size++] = (char)(place.column >> 8);
    buffer[size++] = (char)place.lines;
  }
  if (scanner->multi_line) {
    unsigned length = scanner->quote_indent_length;
    buffer[size++] = (char)(length & 0xFF);
    buffer[size++] = (char)(length >> 8);
    for (unsigned i = 0; i < length && i < MAX_QUOTE_INDENT; i++) {
      buffer[size++] = (char)scanner->quote_indent[i];
    }
  }
  return size;
}

void tree_sitter_argentum_external_scanner_deserialize(void *payload,
                                                       const char *buffer,
                                                       unsigned length) {
  Scanner *scanner = (Scanner *)payload;
  reset(scanner);
  if (length < 5) return;
  const uint8_t *bytes = (const uint8_t *)buffer;
  unsigned size = 0;
  uint8_t flags = bytes[size++];
  unsigned depth = bytes[size++];
  if (depth > MAX_NESTING + 1 || length < 2 + 3 * (depth + 1)) return;
  scanner->multi_line = (flags & 1) != 0;
  scanner->line_start = (flags & 2) != 0;
  scanner->name_tail = (flags & 4) != 0;
  scanner->after_comment = (flags & 8) != 0;
  scanner->unsettled = (flags & 16) != 0;
  scanner->after_dash = (flags & 32) != 0;
  scanner->closing = flags >> 6;
  scanner->depth = (uint16_t)depth;
  for (unsigned i = 0; i <= depth; i++) {
    scanner->places[i].column = (uint16_t)(bytes[size] | (bytes[size + 1] << 8));
    scanner->places[i].lines = bytes[size + 2];
    size += 3;
  }
  if (!scanner->multi_line || length < size + 2) return;
  scanner->quote_indent_length = (uint16_t)(bytes[size] | (bytes[size + 1] << 8));
  size += 2;
  for (unsigned i = 0; i < MAX_QUOTE_INDENT && size + i < length; i++) {
    scanner->quote_indent[i] = bytes[size + i];
  }
}

bool tree_sitter_argentum_external_scanner_scan(void *payload, TSLexer *lexer,
                                                const bool *valid_symbols) {
  return scan((Scanner *)payload, lexer, valid_symbols);
}
