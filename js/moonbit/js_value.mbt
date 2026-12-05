// A value of JavaScript, made and read as it is. Nothing crosses as JSON text.

///|
/// A value of JavaScript.
#external
pub type JsValue

// ---------------------------------------------------------------- making

///|
extern "js" fn js_null() -> JsValue =
  #| () => null

///|
extern "js" fn js_boolean(value : Bool) -> JsValue =
  #| (value) => value

///|
extern "js" fn js_number(value : Double) -> JsValue =
  #| (value) => value

///|
extern "js" fn js_string(value : String) -> JsValue =
  #| (value) => value

///|
extern "js" fn js_array() -> JsValue =
  #| () => []

///|
extern "js" fn js_push(array : JsValue, value : JsValue) -> Unit =
  #| (array, value) => { array.push(value); }

///|
extern "js" fn js_object() -> JsValue =
  #| () => ({})

///|
extern "js" fn js_set(object : JsValue, key : String, value : JsValue) -> Unit =
  #| (object, key, value) => { object[key] = value; }

// ---------------------------------------------------------------- reading

///|
/// What `typeof` says.
extern "js" fn js_typeof(value : JsValue) -> String =
  #| (value) => typeof value

///|
extern "js" fn js_is_null(value : JsValue) -> Bool =
  #| (value) => value === null

///|
extern "js" fn js_is_undefined(value : JsValue) -> Bool =
  #| (value) => value === undefined

///|
extern "js" fn js_is_array(value : JsValue) -> Bool =
  #| (value) => Array.isArray(value)

///|
extern "js" fn js_length(array : JsValue) -> Int32 =
  #| (array) => array.length

///|
extern "js" fn js_at(array : JsValue, index : Int32) -> JsValue =
  #| (array, index) => array[index]

///|
/// `undefined` when the object has no such key.
extern "js" fn js_get(object : JsValue, key : String) -> JsValue =
  #| (object, key) => object[key]

///|
/// Only for a value that `js_typeof` says is a `"string"`.
extern "js" fn js_as_string(value : JsValue) -> String =
  #| (value) => value

///|
/// Only for a value that `js_typeof` says is a `"number"`.
extern "js" fn js_as_double(value : JsValue) -> Double =
  #| (value) => value

///|
/// Only for a value that `js_typeof` says is a `"boolean"`.
extern "js" fn js_as_bool(value : JsValue) -> Bool =
  #| (value) => value
