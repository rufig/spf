# MIME parser

The existing `ParseMessageText`, `ParseMessageFile`, multipart parser and header
structures remain available. `mime.f` retains its original CP1251 encoding.

## Reading an archived message

Load with `REQUIRE ParseMimeBuffer ~ac/lib/lin/mime/mime.f`.
`ParseMimeBuffer ( addr len -- root )` parses the exact byte range supplied.
The tree borrows the input. Call `FreeMimeTree ( root -- )` before releasing
the buffer. Pass the root once, as the destructor follows both child and
sibling links. The caller limits the message size and handles transfer
decoding. The legacy `ParseMessageText` additionally recognizes a final SMTP
dot line. Use the buffer entry point when the archive already supplies the
message length or a literal dot line must be preserved.

Archive parsing accepts LF and CRLF, long lines, empty parts and a missing
closing boundary. In the last case the remaining bytes belong to the last
part. A non-header line starts the body if the separator was omitted.
The root has depth zero. Limits are depth 16, 256 nodes including the root,
2048 fields per part and 1 MiB of headers across the tree. Errors release
the partial tree and restore the caller's parsing context.

## Strict header checks

`ParseMessageHeaders ( addr len -- part )` is a bounded header-only entry point.
It reuses `ParseHeaderLine`, `EnumMimeHeaders`, `FindMimeHeader`, `/MimeHeader`
and `/MimePart`. It does not parse content parameters, multipart bodies or nested
messages. The input is borrowed, not modified; keep it alive while using the part.
`mpHeaderAddr/Len` includes the empty separator line; `mpBodyAddr/Len` identifies
the untouched remaining bytes. `mpParts` and content-type metadata remain zero.

`FreeMimeHeaders ( part -- )` releases the returned part and its header nodes,
not the input. It is **not** a destructor for a multipart tree from
`ParseMessageText`. Zero is accepted. Header lookup returns slices of the
original buffer; folded values retain their original CRLF/LF and whitespace.
Callers decide whether/how to unfold values. Enumerate headers when duplicate
fields must be rejected; `FindMimeHeader` returns only the first match.

Limits: 64 KiB through the separator, 998 bytes per physical header line excluding
CRLF/LF, 2048 fields. Missing separators, orphan continuations, invalid field
names and control bytes other than HTAB fail with `MIME-INVALID-HEADERS` (-12120).
Limit violations fail with `MIME-HEADERS-LIMIT` (-12121). The body is opaque and
may contain arbitrary binary bytes. CRLF and LF may be read independently of LTL.

The entry point restores `MimePart` and `CurrentHeader` on success and failure;
allocated header nodes are freed before propagating an error. Parsing uses
`EVALUATE-WITH` with the explicit line parser, never the default text interpreter.
The caller must separately bound total message size and authorize access.

Compatibility fixes also applied to the legacy parser:

- Parameter aliases use ordinary search order, not the caller's `::` handler.
- New header/part structures are explicitly zeroed.
- Continuation lengths use positions in the source, not the output line ending LTL.

## Tests

Run `spf4 devel/~ac/lib/lin/mime/headers-test.f` or
`spf64 devel/~ac/lib/lin/mime/headers-test.f` from the SPF root. Tests check
header and body byte ranges, multipart delimiters, embedded messages, long
lines, truncated input, error cleanup and simulated allocation failures.
