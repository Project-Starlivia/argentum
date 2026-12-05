// The scanner of the Argentum grammar: what the grammar cannot tell by
// itself, because it depends on the whole line or on the lines before it.
//
// - How deep a line is: `_indent` and `_dedent`, from the tabs.
// - What a line is: a comment, a list object (`- `), or an object.
// - Where a plain name ends: at the first `:` that whitespace or the end of
//   the line follows, or at a `!` at the end.
// - After `- `, whether the object has a name.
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
  DASH_WITH_NAME,
  DASH_WITHOUT_NAME,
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

// A line has at most this many tabs.
#define MAX_TABS 128

// What the lines of one depth are.
enum Lines {
  // Objects and list objects.
  LINES,
  // The lines in `[`: each is read as what follows `- `.
  LINES_IN_LIST,
  // The lines in `{`: objects.
  LINES_IN_OBJECTS,
};

typedef struct {
  // How many tabs the last object or list object had.
  uint16_t depth;
  // What the lines of each depth are, up to one deeper than `depth`: the
  // lines in brackets are one tab deeper than the line that opens them.
  uint8_t lines[MAX_TABS + 2];
  // No depth after this one is in brackets. It is not kept with the rest:
  // it says how much of `lines` has to be cleared.
  uint16_t top;
  // A multi-line quoted value is open.
  bool multi_line;
  // The last token was empty and at the start of a line, or there was
  // none: the next one can be at the start of a line.
  bool line_start;
  // The next token is the `!` that ends a plain name: `a! : 1`.
  bool name_tail;
  // The last token was a comment: its line break is still ahead.
  bool after_comment;
  // A comment is ahead, and the line after the comments is not as deep as
  // `depth`: `_indent` or `_dedent` comes before the comment.
  bool unsettled;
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

// Passes over blank lines and comments, from the start of a line, and
// returns how many tabs the line after them has: 0 at the end. `comment`
// says the first line that is not blank is a comment. When it is not, the
// tabs are those of that line. Nothing is marked.
static uint32_t look_tabs(TSLexer *lexer, bool *comment) {
  for (;;) {
    uint32_t tabs = 0;
    while (lexer->lookahead == '\t') {
      advance(lexer);
      tabs++;
    }
    // A `#` after a space in the indentation is not a comment.
    bool spaced = lexer->lookahead == ' ';
    while (is_whitespace(lexer->lookahead)) advance(lexer);
    if (at_end(lexer)) return 0;
    if (at_line_break(lexer)) {
      take_line_break(lexer, false);
      continue;
    }
    if (lexer->lookahead != '#' || spaced) return tabs;
    *comment = true;
    while (!at_end(lexer) && lexer->lookahead != '\n') advance(lexer);
  }
}

// What the lines `deeper` tabs deeper than the last line are.
static inline uint8_t *lines_at(Scanner *scanner, uint32_t deeper) {
  uint32_t depth = scanner->depth + deeper;
  return &scanner->lines[depth < MAX_TABS + 2 ? depth : MAX_TABS + 1];
}

// One tab less deep. Brackets that are open at this depth are left.
static bool dedent(Scanner *scanner, TSLexer *lexer) {
  *lines_at(scanner, 1) = LINES;
  *lines_at(scanner, 0) = LINES;
  scanner->depth--;
  scanner->line_start = true;
  return accept(lexer, DEDENT);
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

// What is here is not a name. The rest of the line is a token the grammar
// has no place for: an error. Without it, the parser could go on as if a
// name were there.
static bool reject(TSLexer *lexer) {
  while (!at_line_end(lexer)) advance(lexer);
  lexer->mark_end(lexer);
  return accept(lexer, ERROR_SENTINEL);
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
// follows it. Says whether the object after it has a name.
static bool scan_dash(Scanner *scanner, TSLexer *lexer) {
  lexer->mark_end(lexer);
  while (is_whitespace(lexer->lookahead)) advance(lexer);
  return accept(lexer, look_name(scanner, lexer) ? DASH_WITH_NAME : DASH_WITHOUT_NAME);
}

// At the start of a line in `[`: the `]` that closes the brackets, or an
// empty token that says whether the object on the line has a name.
static bool scan_list_line(Scanner *scanner, TSLexer *lexer) {
  lexer->mark_end(lexer);
  if (lexer->lookahead != ']') {
    return accept(lexer, look_name(scanner, lexer) ? LINE_WITH_NAME : LINE_WITHOUT_NAME);
  }
  advance(lexer);
  bool alone = is_whitespace(lexer->lookahead) || at_line_end(lexer);
  // `]a: 1` has the name `]a`.
  if (scan_plain_name(scanner, lexer, false, true, 1, NULL)) {
    return accept(lexer, LINE_WITH_NAME);
  }
  if (!alone || !at_line_end(lexer)) return accept(lexer, LINE_WITHOUT_NAME);
  // The whitespace after the `]` is in the token: nothing is marked while
  // the line is looked at.
  lexer->mark_end(lexer);
  *lines_at(scanner, 0) = LINES;
  return accept(lexer, CLOSE_LIST);
}

// At the start of a line in `{` that starts with `}`: the `}` that closes
// the brackets, or a name, as in `}a: 1`.
static bool scan_closing_brace(Scanner *scanner, TSLexer *lexer) {
  advance(lexer);
  lexer->mark_end(lexer);
  bool alone = is_whitespace(lexer->lookahead) || at_line_end(lexer);
  if (scan_plain_name(scanner, lexer, false, false, 1, NULL)) {
    return accept(lexer, PLAIN_NAME);
  }
  scanner->name_tail = false;
  if (!alone || !at_line_end(lexer)) return reject(lexer);
  *lines_at(scanner, 0) = LINES;
  return accept(lexer, CLOSE_OBJECTS);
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
      return accept(lexer, MULTI_LINE_OPEN);
    }
    // The lines in the brackets are one tab deeper.
    uint8_t *lines = lines_at(scanner, 1);
    *lines = first == '[' ? LINES_IN_LIST : LINES_IN_OBJECTS;
    if (scanner->top < lines - scanner->lines) {
      scanner->top = (uint16_t)(lines - scanner->lines);
    }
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
// value line. The line break and the tabs before it are passed over.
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
    // The tabs of a value line: one more than the line that opened the
    // value.
    uint32_t tabs = 0;
    while (tabs <= scanner->depth && lexer->lookahead == '\t') {
      skip(lexer);
      tabs++;
    }
    if (tabs <= scanner->depth) {
      // Too few tabs: a blank line is an empty line of the value.
      while (is_whitespace(lexer->lookahead)) skip(lexer);
      if (at_line_end(lexer)) continue;
      // Not closed. The value ends before this line, and the grammar sees
      // the error.
      scanner->multi_line = false;
      scanner->unsettled = false;
      scanner->line_start = true;
      return accept(lexer, ERROR_SENTINEL);
    }
    if (lexer->lookahead == '"') {
      advance(lexer);
      lexer->mark_end(lexer);
      while (is_whitespace(lexer->lookahead)) advance(lexer);
      // Text after the `"` is an unescaped quote in a value line.
      if (!at_line_end(lexer)) return accept(lexer, ERROR_SENTINEL);
      scanner->multi_line = false;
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

// At the end of the document: every line that is open ends.
static bool scan_end(Scanner *scanner, TSLexer *lexer) {
  if (scanner->depth == 0) return false;
  return dedent(scanner, lexer);
}

// At the start of a line: passes over blank lines, and reads a comment, how
// deep the line is, or the first token of the line.
//
// `after_line` says the end of a line was just passed. A comment that comes
// then is not read yet: the line after the comments is looked at first, and
// an empty token keeps whether it is as deep as the last line. Before a
// line that is more or less deep, a comment comes after the `_indent` or
// the `_dedent`.
static bool scan_line_start(Scanner *scanner, TSLexer *lexer,
                            bool after_line) {
  // `_indent` and `_dedent` are empty, and stay before the line.
  lexer->mark_end(lexer);
  for (;;) {
    uint32_t tabs = 0;
    while (lexer->lookahead == '\t') {
      skip(lexer);
      tabs++;
    }
    if (lexer->lookahead == ' ') {
      while (is_whitespace(lexer->lookahead)) advance(lexer);
      if (!at_line_end(lexer)) {
        // A space in the indentation.
        lexer->mark_end(lexer);
        return accept(lexer, ERROR_SENTINEL);
      }
    }
    if (at_end(lexer)) {
      if (scanner->depth == 0) return false;
      return dedent(scanner, lexer);
    }
    if (at_line_break(lexer)) {
      take_line_break(lexer, true);
      continue;
    }
    if (lexer->lookahead == '#' && after_line) {
      bool comment = false;
      scanner->unsettled = look_tabs(lexer, &comment) != scanner->depth;
      scanner->line_start = true;
      return accept(lexer, LINE_END);
    }
    if (lexer->lookahead == '#' && scanner->unsettled) {
      bool comment = false;
      uint32_t next = look_tabs(lexer, &comment);
      scanner->unsettled = false;
      if (next > scanner->depth) {
        scanner->depth++;
        scanner->unsettled = next > scanner->depth;
        scanner->line_start = true;
        return accept(lexer, scanner->depth > MAX_TABS ? ERROR_SENTINEL : INDENT);
      }
      if (next < scanner->depth) {
        scanner->unsettled = next + 1 < scanner->depth;
        return dedent(scanner, lexer);
      }
      return false;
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
    if (tabs > scanner->depth) {
      // One tab deeper. For more, one `_indent` each: the grammar takes
      // one, and sees the error.
      scanner->depth++;
      scanner->line_start = true;
      return accept(lexer, scanner->depth > MAX_TABS ? ERROR_SENTINEL : INDENT);
    }
    if (tabs < scanner->depth) {
      return dedent(scanner, lexer);
    }
    uint8_t lines = *lines_at(scanner, 0);
    if (lines == LINES_IN_LIST) return scan_list_line(scanner, lexer);
    if (lines == LINES_IN_OBJECTS && lexer->lookahead == '}') {
      return scan_closing_brace(scanner, lexer);
    }
    if (lexer->lookahead == '-') {
      advance(lexer);
      if (is_whitespace(lexer->lookahead) || at_line_end(lexer)) {
        return scan_dash(scanner, lexer);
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
    return scan_line_start(scanner, lexer, true);
  }
  if (recovery) return scan_mark(lexer, valid);
  if (valid[ESCAPE]) return scan_quoted(lexer);
  int32_t c = lexer->lookahead;
  if (valid[PLAIN_NAME] && !valid[DASH_WITHOUT_NAME] && !valid[CLOSE_OBJECTS]) {
    // After `- `, where an object follows: only a name can come.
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

void *tree_sitter_argentum_external_scanner_create(void) {
  return calloc(1, sizeof(Scanner));
}

void tree_sitter_argentum_external_scanner_destroy(void *payload) {
  free(payload);
}

unsigned tree_sitter_argentum_external_scanner_serialize(void *payload,
                                                         char *buffer) {
  Scanner *scanner = (Scanner *)payload;
  buffer[0] = (char)(scanner->depth & 0xFF);
  buffer[1] = (char)(scanner->depth >> 8);
  buffer[2] = (char)((scanner->multi_line ? 1 : 0) |
                     (scanner->line_start ? 2 : 0) |
                     (scanner->name_tail ? 4 : 0) |
                     (scanner->after_comment ? 8 : 0) |
                     (scanner->unsettled ? 16 : 0));
  // What the lines are, up to the deepest that are in brackets.
  unsigned top = scanner->depth < MAX_TABS + 1 ? scanner->depth + 1 : MAX_TABS + 1;
  while (top > 0 && scanner->lines[top] == LINES) top--;
  for (unsigned i = 1; i <= top; i++) buffer[2 + i] = (char)scanner->lines[i];
  return 3 + top;
}

void tree_sitter_argentum_external_scanner_deserialize(void *payload,
                                                       const char *buffer,
                                                       unsigned length) {
  Scanner *scanner = (Scanner *)payload;
  scanner->depth = 0;
  scanner->multi_line = false;
  scanner->line_start = true;
  scanner->name_tail = false;
  scanner->after_comment = false;
  scanner->unsettled = false;
  unsigned top = length > 3 ? length - 3 : 0;
  if (top > MAX_TABS + 1) top = MAX_TABS + 1;
  for (unsigned i = 1; i <= scanner->top; i++) scanner->lines[i] = LINES;
  for (unsigned i = 1; i <= top; i++) scanner->lines[i] = (uint8_t)buffer[i + 2];
  scanner->top = top;
  if (length < 3) return;
  scanner->depth = (uint16_t)((uint8_t)buffer[0] | ((uint8_t)buffer[1] << 8));
  uint8_t flags = (uint8_t)buffer[2];
  scanner->multi_line = (flags & 1) != 0;
  scanner->line_start = (flags & 2) != 0;
  scanner->name_tail = (flags & 4) != 0;
  scanner->after_comment = (flags & 8) != 0;
  scanner->unsettled = (flags & 16) != 0;
}

bool tree_sitter_argentum_external_scanner_scan(void *payload, TSLexer *lexer,
                                                const bool *valid_symbols) {
  return scan((Scanner *)payload, lexer, valid_symbols);
}
