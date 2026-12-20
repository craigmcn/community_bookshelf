// Its own esbuild entry, loaded only by pages with a rich-text editor, so Trix
// (and its sanitizer) stay out of the bundle every other page downloads.
import "trix"
import "@rails/actiontext"
