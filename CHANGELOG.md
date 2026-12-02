## Unreleased

### Bug Fixes

* The handler for an RPC named `Send` now gets the request. The handler, `send`, shadows `Object#send`, which the server used to call handlers, so it got the method name as its request instead, and the call usually failed with an `UNKNOWN` status ([#139](https://github.com/Gusto/grpc-web-ruby/issues/139))

## [1.3.1](https://github.com/Gusto/grpc-web-ruby/compare/v1.3.0...v1.3.1) (2026-12-01)


### Bug Fixes

* On Rack 2, Rails apps once again fall through to later routes when a non-POST request reaches a gRPC-Web path. The 404's cascade header is `X-Cascade` on Rack 2 and `x-cascade` on Rack 3, matching the name Rails looks for ([#132](https://github.com/Gusto/grpc-web-ruby/issues/132))
* A call to a streaming RPC (server, client or bidirectional streaming) now gets an `UNIMPLEMENTED` gRPC status, and neither its handler nor `on_error` is called. It used to call `on_error` and fail with HTTP 500, and a server-streaming handler ran before the failure. With a required `call` argument, a server-streaming handler didn't run: the response had an `UNKNOWN` status for an `ArgumentError` instead ([#133](https://github.com/Gusto/grpc-web-ruby/issues/133))

### Dependencies

* `rack` no longer has an upper bound. It was `< 4` ([#132](https://github.com/Gusto/grpc-web-ruby/issues/132))

# [1.3.0](https://github.com/Gusto/grpc-web-ruby/compare/v1.2.1...v1.3.0) (2026-03-04)


### Features

* Support Rack 3. The `rack` dependency is now `>= 2, < 4` ([#96](https://github.com/Gusto/grpc-web-ruby/issues/96)) ([b8841be](https://github.com/Gusto/grpc-web-ruby/commit/b8841bee658f356a84c2778e152a64c00fdab9d6))
* The Ruby client can send request headers. Pass them as a `metadata:` hash after the request params, which then need braces: `client.say_hello({ name: "James" }, metadata: { "x-custom" => "value" })` ([#37](https://github.com/Gusto/grpc-web-ruby/issues/37)) ([2344651](https://github.com/Gusto/grpc-web-ruby/commit/2344651a4dc33ebc87d6bf7751b615cee1374edd))

### Dependencies

* `grpc` is no longer limited to `~> 1.0`, and `google-protobuf` and `base64` are now declared runtime dependencies ([#96](https://github.com/Gusto/grpc-web-ruby/issues/96)) ([b8841be](https://github.com/Gusto/grpc-web-ruby/commit/b8841bee658f356a84c2778e152a64c00fdab9d6))

### BREAKING CHANGES

* Rack 1.x is no longer supported ([#96](https://github.com/Gusto/grpc-web-ruby/issues/96)) ([b8841be](https://github.com/Gusto/grpc-web-ruby/commit/b8841bee658f356a84c2778e152a64c00fdab9d6))
* Response header names are now lowercase (`content-type`, `x-cascade`), as Rack 3 requires. On Rack 2, Rails' router looks for `X-Cascade` in the app's headers, so it no longer sees `x-cascade: pass`: a non-POST request to a gRPC-Web path gets this gem's 404 instead of falling through to later routes ([#96](https://github.com/Gusto/grpc-web-ruby/issues/96)) ([b8841be](https://github.com/Gusto/grpc-web-ruby/commit/b8841bee658f356a84c2778e152a64c00fdab9d6))

## [1.2.1](https://github.com/Gusto/grpc-web-ruby/compare/v1.2.0...v1.2.1) (2020-08-26)


### Bug Fixes

* Support 0 length messages ([#34](https://github.com/Gusto/grpc-web-ruby/issues/34)) ([4486cbe](https://github.com/Gusto/grpc-web-ruby/commit/4486cbedd25e6398b879427020479c96d71f9780))

# [1.2.0](https://github.com/Gusto/grpc-web-ruby/compare/v1.1.0...v1.2.0) (2020-08-11)


### Features

* error metadata handling ([#33](https://github.com/Gusto/grpc-web-ruby/issues/33)) ([ddeec69](https://github.com/Gusto/grpc-web-ruby/commit/ddeec69cbc84e46d53d47d3b52b78622d77349ba))

# [1.1.0](https://github.com/Gusto/grpc-web-ruby/compare/v1.0.1...v1.1.0) (2020-07-08)


### Features

* Handle HTTP and network errors according to gRPC spec on client ([#28](https://github.com/Gusto/grpc-web-ruby/issues/28)) ([c7bb645](https://github.com/Gusto/grpc-web-ruby/commit/c7bb64529ad53387401a60bc0e19ebb8fd101ac6))

## [1.0.1](https://github.com/Gusto/grpc-web-ruby/compare/v1.0.0...v1.0.1) (2020-02-21)


### Bug Fixes

* Integration test for NodeJS Typescript client ([#17](https://github.com/Gusto/grpc-web-ruby/issues/17)) ([58825f7](https://github.com/Gusto/grpc-web-ruby/commit/58825f7f1395f00ab9253332639fe5c67648d805))

# 1.0.0 (2020-02-10)


### Features

* Added semantic.yml file and release ([#11](https://github.com/Gusto/grpc-web-ruby/issues/11)) ([d7b0f1c](https://github.com/Gusto/grpc-web-ruby/commit/d7b0f1cc62ef88121fee987083f75c3af3604f3e))
