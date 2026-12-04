/// <reference types="vite/client" />

declare module "@grammar/tree-sitter-argentum.wasm?url" {
  const url: string;
  export default url;
}

declare module "@grammar/queries/highlights.scm?raw" {
  const text: string;
  export default text;
}
