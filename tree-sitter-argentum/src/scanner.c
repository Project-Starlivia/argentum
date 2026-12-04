// The scanner of the Argentum grammar: what the grammar cannot tell by
// itself, because it depends on the whole line or on the lines before it.
//
// - How deep a line is: `_indent` and `_dedent`, from the tabs.
// - What a line is: a comment, a list object (`- `), or an object.
// - Where a plain name ends: at the first `:` that whitespace or the end of
//   the line follows, or at a `!` at the end.
// - After `- `, whether an object or a value follows.
// - How a value on a line is written, by its first and its last character
//   together, and what a plain one is read as.
// - A multi-line quoted value: its lines, and the line that closes it.
//
// Inside brackets the grammar reads by itself, except for a plain name: that
// of a pair in `{…}`, and that of an object in `[…]`, where what is not
// exactly an object is a value.

#include "tree_sitter/parser.h"

#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

// The order is the order of `externals` in grammar.js.
enum TokenType {
  NEWLINE,
  INDENT,
  DEDENT,
  COMMENT,
  PLAIN_NAME,
  NAME_TAIL,
  PLAIN_PAIR_NAME,
  PLAIN_LIST_NAME,
  COLON,
  DASH_OBJECT,
  DASH_VALUE,
  LINE_STRING,
  LINE_NUMBER,
  LINE_BOOLEAN,
  LINE_NULL,
  MULTI_LINE_OPEN,
  VALUE_LINE_BREAK,
  MULTI_LINE_CLOSE,
  ERROR_SENTINEL,
};

// A line has at most this many tabs.
#define MAX_TABS 128

typedef struct {
  // How many tabs the last object or list object had.
  uint16_t depth;
  // A multi-line quoted value is open.
  bool multi_line;
  // The next token is the `"` that closes the multi-line quoted value.
  bool close_next;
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

static inline bool at_line_break(TSLexer *lexer) {
  return lexer->lookahead == '\n' || lexer->lookahead == '\r';
}

static inline bool at_line_end(TSLexer *lexer) {
  return at_line_break(lexer) || lexer->eof(lexer);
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
    if (lexer->eof(lexer)) return 0;
    if (at_line_break(lexer)) {
      take_line_break(lexer, false);
      continue;
    }
    if (lexer->lookahead != '#' || spaced) return tabs;
    *comment = true;
    while (!lexer->eof(lexer) && lexer->lookahead != '\n') advance(lexer);
  }
}

// The end of a line is marked. Looks at what comes after it: before a line
// that is more or less deep, a comment comes after the `_indent` or the
// `_dedent`.
static bool accept_newline(Scanner *scanner, TSLexer *lexer) {
  bool comment = false;
  uint32_t tabs = look_tabs(lexer, &comment);
  scanner->unsettled = comment && tabs != scanner->depth;
  return accept(lexer, NEWLINE);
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

// Reads a plain name and looks at the `:` or `!` after it. `false` if what
// is here is not `name: …`, `name:` or `name!`. The token ends where the
// name ends; `length` is how much of the name is already taken.
//
// `closer` is 0 on a line. Inside brackets it is the bracket that closes
// them, `}` or `]`: the name ends at `,` or the closer too, and has no
// bracket in it. A `:` right before `,` or the closer ends the name as well:
// no value follows it, and the grammar sees the error.
// `look` says nothing is marked: the name is only looked at.
static bool scan_plain_name(Scanner *scanner, TSLexer *lexer, int32_t closer,
                            bool look, uint32_t length) {
  bool pair = closer != 0;
  // Whether the last character taken is `!`. The end of the token is then
  // marked before it.
  bool bang = false;
  for (;;) {
    int32_t c = lexer->lookahead;
    if (is_whitespace(c) || at_line_end(lexer)) break;
    if (pair) {
      if (c == ',' || c == closer) break;
      if (c == '[' || c == ']' || c == '{' || c == '}') return false;
    }
    if (c == ':') {
      if (!look) lexer->mark_end(lexer);
      advance(lexer);
      if (is_whitespace(lexer->lookahead) || at_line_end(lexer) ||
          (pair && (lexer->lookahead == ',' || lexer->lookahead == closer))) {
        return length > 0;
      }
      length++;
      bang = false;
      continue;
    }
    if (c == '!') {
      if (!look) lexer->mark_end(lexer);
      advance(lexer);
      length++;
      bang = true;
      continue;
    }
    advance(lexer);
    length++;
    bang = false;
  }
  if (length == 0) return false;
  if (!is_whitespace(lexer->lookahead)) {
    // The line or the pair ends here: `name!`.
    if (pair && at_line_end(lexer)) return false;
    return bang && length >= 2;
  }
  // Whitespace, and then the `:` or the `!`, or the end after a `!`.
  if (!bang && !look) lexer->mark_end(lexer);
  while (is_whitespace(lexer->lookahead)) advance(lexer);
  bool ended = pair ? (lexer->lookahead == ',' || lexer->lookahead == closer)
                    : at_line_end(lexer);
  if (bang && ended) return length >= 2;
  if (lexer->lookahead == ':') {
    advance(lexer);
    if (!is_whitespace(lexer->lookahead) && !at_line_end(lexer) &&
        !(pair && (lexer->lookahead == ',' || lexer->lookahead == closer))) {
      return false;
    }
    // `a! : 1`: the `!` is in the name, and it is the next token.
    if (bang && !look) scanner->name_tail = true;
    return true;
  }
  if (bang) return false;
  if (lexer->lookahead == '!') {
    advance(lexer);
    while (is_whitespace(lexer->lookahead)) advance(lexer);
    return pair ? (lexer->lookahead == ',' || lexer->lookahead == closer)
                : at_line_end(lexer);
  }
  return false;
}

// What is here is not a name. The rest of the line, or of the pair, is a
// token the grammar has no place for: an error. Without it, the parser
// could go on as if a name were there.
static bool reject(TSLexer *lexer, bool pair) {
  while (!at_line_end(lexer) &&
         !(pair && (lexer->lookahead == ',' || lexer->lookahead == '}'))) {
    advance(lexer);
  }
  lexer->mark_end(lexer);
  return accept(lexer, ERROR_SENTINEL);
}

// Reads a plain name, or what is there instead of one. `pair` says the name
// is inside `{…}`.
static bool scan_name(Scanner *scanner, TSLexer *lexer, bool pair,
                      uint32_t length) {
  if (scan_plain_name(scanner, lexer, pair ? '}' : 0, false, length)) {
    return accept(lexer, pair ? PLAIN_PAIR_NAME : PLAIN_NAME);
  }
  scanner->name_tail = false;
  return reject(lexer, pair);
}

// Reads the plain name of an object inside `[…]`. `false` if what is here
// is not exactly an object: it is a value, and the grammar reads it.
static bool scan_list_name(Scanner *scanner, TSLexer *lexer) {
  if (scan_plain_name(scanner, lexer, ']', false, 0)) {
    return accept(lexer, PLAIN_LIST_NAME);
  }
  scanner->name_tail = false;
  return false;
}

// Whether what follows `- ` and starts with `"` is exactly an object with a
// quoted name: well-formed quotes, then only whitespace, then `:` or `!`.
// Nothing is marked.
static bool look_quoted_name(TSLexer *lexer) {
  advance(lexer);
  for (;;) {
    if (at_line_end(lexer)) return false;
    int32_t c = lexer->lookahead;
    advance(lexer);
    if (c == '"') break;
    if (c != '\\') continue;
    if (at_line_end(lexer)) return false;
    int32_t e = lexer->lookahead;
    advance(lexer);
    if (e == '\\' || e == '"' || e == 'n' || e == 't') continue;
    if (e != 'u' || lexer->lookahead != '{') return false;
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
    if (code > 0x10FFFF || (code >= 0xD800 && code <= 0xDFFF)) return false;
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

// The `-` of a list object is taken, and whitespace or the end of the line
// follows it. Says whether an object or a value comes after it.
static bool scan_dash(Scanner *scanner, TSLexer *lexer) {
  lexer->mark_end(lexer);
  while (is_whitespace(lexer->lookahead)) advance(lexer);
  bool object = false;
  if (lexer->lookahead == '"') {
    object = look_quoted_name(lexer);
  } else if (lexer->lookahead != '[' && lexer->lookahead != '{' &&
             !at_line_end(lexer)) {
    object = scan_plain_name(scanner, lexer, 0, true, 0);
  }
  return accept(lexer, object ? DASH_OBJECT : DASH_VALUE);
}

// Reads the value of a line, which goes to the end of the line. `false`
// for a quoted value, an inline list and inline objects: the grammar reads
// them.
static bool scan_line_value(Scanner *scanner, TSLexer *lexer) {
  int32_t first = lexer->lookahead;
  int32_t last = 0;
  // How long the value is, without the whitespace after it.
  uint32_t length = 0;
  uint32_t whitespace = 0;
  bool one_word = true;
  char word[5] = {0};
  enum NumberState number = NUMBER_START;
  while (!at_line_end(lexer)) {
    int32_t c = lexer->lookahead;
    advance(lexer);
    if (is_whitespace(c)) {
      whitespace++;
      continue;
    }
    if (whitespace > 0) {
      one_word = false;
      length += whitespace;
      whitespace = 0;
    }
    if (length < 5) word[length] = c < 0x80 ? (char)c : 0;
    length++;
    number = number_step(number, c);
    last = c;
    lexer->mark_end(lexer);
  }
  if (first == '"') {
    if (length == 1) {
      scanner->multi_line = true;
      scanner->close_next = false;
      return accept(lexer, MULTI_LINE_OPEN);
    }
    if (last == '"') return false;
  }
  if ((first == '[' && last == ']') || (first == '{' && last == '}')) {
    return false;
  }
  if (one_word) {
    if (is_word(word, length, "true") || is_word(word, length, "false")) {
      return accept(lexer, LINE_BOOLEAN);
    }
    if (is_word(word, length, "null")) return accept(lexer, LINE_NULL);
    if (is_number(number)) return accept(lexer, LINE_NUMBER);
  }
  return accept(lexer, LINE_STRING);
}

// A multi-line quoted value is open: the line break before a value line,
// and the `"` that closes the value. The text of a value line is read by
// the grammar.
static bool scan_multi_line(Scanner *scanner, TSLexer *lexer) {
  if (scanner->close_next) {
    scanner->close_next = false;
    if (lexer->lookahead == '"') {
      advance(lexer);
      lexer->mark_end(lexer);
      scanner->multi_line = false;
      return accept(lexer, MULTI_LINE_CLOSE);
    }
  }
  while (is_whitespace(lexer->lookahead) || lexer->lookahead == '\r') {
    skip(lexer);
  }
  if (lexer->eof(lexer)) {
    // Not closed. The value ends here, and the grammar sees the error.
    scanner->multi_line = false;
    return accept(lexer, NEWLINE);
  }
  if (lexer->lookahead != '\n') return false;
  advance(lexer);
  lexer->mark_end(lexer);
  // The tabs of a value line: one more than the line that opened the value.
  uint32_t tabs = 0;
  while (tabs <= scanner->depth && lexer->lookahead == '\t') {
    advance(lexer);
    tabs++;
  }
  if (tabs > scanner->depth) {
    lexer->mark_end(lexer);
    if (lexer->lookahead == '"') {
      advance(lexer);
      while (is_whitespace(lexer->lookahead)) advance(lexer);
      if (at_line_end(lexer)) scanner->close_next = true;
    }
    return accept(lexer, VALUE_LINE_BREAK);
  }
  // Too few tabs: a blank line is an empty line of the value.
  while (is_whitespace(lexer->lookahead)) advance(lexer);
  if (at_line_break(lexer)) {
    lexer->mark_end(lexer);
    return accept(lexer, VALUE_LINE_BREAK);
  }
  // Not closed. The value ends before this line, and the grammar sees the
  // error.
  scanner->multi_line = false;
  scanner->unsettled = false;
  return accept(lexer, NEWLINE);
}

static bool scan_end(Scanner *scanner, TSLexer *lexer, const bool *valid,
                     bool recovery) {
  if (valid[NEWLINE] && !recovery) return accept(lexer, NEWLINE);
  if (scanner->depth > 0) {
    scanner->depth--;
    return accept(lexer, DEDENT);
  }
  return false;
}

// At the start of a line: passes over blank lines, and reads a comment, how
// deep the line is, or the first token of the line.
static bool scan_line_start(Scanner *scanner, TSLexer *lexer) {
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
    if (lexer->eof(lexer)) {
      if (scanner->depth == 0) return false;
      scanner->depth--;
      return accept(lexer, DEDENT);
    }
    if (at_line_break(lexer)) {
      take_line_break(lexer, true);
      continue;
    }
    if (lexer->lookahead == '#' && scanner->unsettled) {
      bool comment = false;
      uint32_t next = look_tabs(lexer, &comment);
      scanner->unsettled = false;
      if (next > scanner->depth) {
        scanner->depth++;
        scanner->unsettled = next > scanner->depth;
        return accept(lexer, scanner->depth > MAX_TABS ? ERROR_SENTINEL : INDENT);
      }
      if (next < scanner->depth) {
        scanner->depth--;
        scanner->unsettled = next < scanner->depth;
        return accept(lexer, DEDENT);
      }
      return false;
    }
    if (lexer->lookahead == '#') {
      while (!lexer->eof(lexer) && lexer->lookahead != '\n') {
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
      return accept(lexer, scanner->depth > MAX_TABS ? ERROR_SENTINEL : INDENT);
    }
    if (tabs < scanner->depth) {
      scanner->depth--;
      return accept(lexer, DEDENT);
    }
    if (lexer->lookahead == '-') {
      advance(lexer);
      if (is_whitespace(lexer->lookahead) || at_line_end(lexer)) {
        return scan_dash(scanner, lexer);
      }
      // `-x: 1`: a name.
      return scan_name(scanner, lexer, false, 1);
    }
    // A quoted name is read by the grammar.
    if (lexer->lookahead == '"') return false;
    if (lexer->lookahead == '[' || lexer->lookahead == '{') {
      return reject(lexer, false);
    }
    return scan_name(scanner, lexer, false, 0);
  }
}

// Inside a line, after its first token.
static bool scan_in_line(Scanner *scanner, TSLexer *lexer, const bool *valid,
                         bool recovery) {
  while (is_whitespace(lexer->lookahead)) skip(lexer);
  if (lexer->eof(lexer)) return scan_end(scanner, lexer, valid, recovery);
  if (at_line_break(lexer)) {
    take_line_break(lexer, false);
    lexer->mark_end(lexer);
    return accept_newline(scanner, lexer);
  }
  if (recovery) return false;
  int32_t c = lexer->lookahead;
  if (valid[PLAIN_NAME]) {
    // After `- `, where an object follows.
    if (c == '"') return false;
    return scan_name(scanner, lexer, false, 0);
  }
  if (valid[PLAIN_PAIR_NAME]) {
    if (c == '"' || c == ',' || c == '}') return false;
    return scan_name(scanner, lexer, true, 0);
  }
  if (valid[PLAIN_LIST_NAME]) {
    // A quoted name, a quoted value and brackets are read by the grammar.
    if (c == '"' || c == ',' || c == '[' || c == ']' || c == '{') return false;
    return scan_list_name(scanner, lexer);
  }
  if (valid[COLON] && c == ':') {
    advance(lexer);
    lexer->mark_end(lexer);
    return (is_whitespace(lexer->lookahead) || at_line_end(lexer)) &&
           accept(lexer, COLON);
  }
  if (valid[LINE_STRING]) return scan_line_value(scanner, lexer);
  return false;
}

static bool scan(Scanner *scanner, TSLexer *lexer, const bool *valid) {
  // Every token is valid only while the parser recovers from an error.
  bool recovery = valid[ERROR_SENTINEL];
  if (scanner->multi_line) return scan_multi_line(scanner, lexer);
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
      return scan_line_start(scanner, lexer);
    }
  }
  if (lexer->eof(lexer)) return scan_end(scanner, lexer, valid, recovery);
  if (lexer->get_column(lexer) == 0) return scan_line_start(scanner, lexer);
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
                     (scanner->close_next ? 2 : 0) |
                     (scanner->name_tail ? 4 : 0) |
                     (scanner->after_comment ? 8 : 0) |
                     (scanner->unsettled ? 16 : 0));
  return 3;
}

void tree_sitter_argentum_external_scanner_deserialize(void *payload,
                                                       const char *buffer,
                                                       unsigned length) {
  Scanner *scanner = (Scanner *)payload;
  scanner->depth = 0;
  scanner->multi_line = false;
  scanner->close_next = false;
  scanner->name_tail = false;
  scanner->after_comment = false;
  scanner->unsettled = false;
  if (length < 3) return;
  scanner->depth = (uint16_t)((uint8_t)buffer[0] | ((uint8_t)buffer[1] << 8));
  uint8_t flags = (uint8_t)buffer[2];
  scanner->multi_line = (flags & 1) != 0;
  scanner->close_next = (flags & 2) != 0;
  scanner->name_tail = (flags & 4) != 0;
  scanner->after_comment = (flags & 8) != 0;
  scanner->unsettled = (flags & 16) != 0;
}

bool tree_sitter_argentum_external_scanner_scan(void *payload, TSLexer *lexer,
                                                const bool *valid_symbols) {
  return scan((Scanner *)payload, lexer, valid_symbols);
}
