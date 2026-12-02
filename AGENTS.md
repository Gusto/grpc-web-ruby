# AGENTS.md

This file provides guidance to AI coding agents working with code in this repository.

## What this is

The `grpc-web` gem. It serves gRPC-Web endpoints for Ruby gRPC services as a Rack app, which can be mounted in Rails, and includes a Ruby client. It supports `application/grpc-web`, `+proto`, `+json`, `-text` and `-text+proto`, where the text variants are base64-encoded. Only unary RPCs are supported; server streaming is planned in #94. The Ruby version is in `.ruby-version` (3.4).

## Commands

- **Full suite, as CI runs it (needs Docker):** `bundle exec rake`. This runs `clean`, then `down`, then builds the images with `docker compose build`. It generates code from `spec/pb-src/*.proto` in the `protoc` container, builds the JS client with webpack and the Node client with `tsc`, then runs `bundle exec rspec` in the `ruby` container. Prefix it with `BUNDLE_GEMFILE=gemfiles/rack_2/Gemfile` to run it on Rack 2.
- **Generate code only:** `bundle exec rake compile_protos`, or `compile_protos_ruby`, `compile_protos_js` or `compile_protos_ts` separately. These also run in Docker, in the `protoc` service. That image is linux/amd64 only, so it runs under emulation on Apple Silicon.
- **Unit specs on the host:** generate the Ruby protos once with `bundle exec rake compile_protos_ruby`, then run `bundle exec rspec spec/unit`, or a single example with `bundle exec rspec spec/unit/grpc_web/server/rack_handler_spec.rb:42`. Prefix either with `BUNDLE_GEMFILE=gemfiles/rack_2/Gemfile` for Rack 2. Even unit specs need the protos, because `spec_helper.rb` loads all of `spec/support`, which requires the generated `hello_services_pb`.
- **Integration specs:** only inside Compose, since they reach the `envoy`, `selenium` and `ruby` services by hostname. After `bundle exec rake compile`, run `docker compose run --rm --use-aliases ruby bundle exec rspec spec/integration/<file>_spec.rb`. Add `-e BUNDLE_GEMFILE=gemfiles/rack_2/Gemfile` before `ruby` for Rack 2.
- **Lint:** `bundle exec rubocop`. CI doesn't run it. The config inherits `rubocop-gusto` and enforces double-quoted strings, with the Sorbet department disabled. Regenerate the todo with `bundle exec rubocop --auto-gen-config --auto-gen-only-exclude --exclude-limit 10000`.
- **Workflow changes:** check them with `actionlint` and `zizmor .`.

## Architecture

### Server

The request path is `GRPCWeb.handle` → `GRPCWeb::RackApp` → `RackHandler` → `GRPCRequestProcessor`.

- **`RackApp`** (`lib/grpc_web/server/rack_app.rb`) is a `Rack::Builder`. `handle` validates the service class, then maps one route per RPC, `/<service_name>/<RpcMethod>`. Each request gets its service from a class (`.new` per request), a lazy-init block (called per request) or a shared instance.
- **`RackHandler`** accepts only POST requests. Anything else gets a 404 with a cascade header set to `pass`, so Rails can fall through to other routes. Rails looks the header up by exact name, so `X_CASCADE_HEADER` follows the loaded Rack: `X-Cascade` on Rack 2, `x-cascade` on Rack 3, which requires lowercase names. It checks Content-Type and Accept against `ContentTypes`, returning 415 for unsupported ones, and wraps the request in a `GRPCWebRequest` struct. A protobuf parse error returns 422. Any other exception calls the `on_error` callback and returns 500.
- **`GRPCRequestProcessor.process`** first rejects streaming RPCs. If the RPC's `rpc_descs` entry isn't `request_response?`, the response is a trailers-only UNIMPLEMENTED status: nothing is decoded, and neither the handler nor `on_error` is called. Otherwise it's a pipeline of struct-to-struct steps:
  1. `TextCoder` base64-decodes `-text` content types.
  2. `RequestFraming` and `MessageFraming` unframe the body. Each frame is one type byte, a 4-byte big-endian length, then the payload.
  3. `MessageSerialization` decodes proto or JSON, using the service's `rpc_descs`.
  4. The RPC method is called (the underscored method name).
  5. The response is serialized, framed and re-encoded on the way back.
- **Errors from service methods go back with HTTP 200.** They're caught and reported in a trailer frame: `grpc-status`, `grpc-message`, `x-grpc-web` and metadata. A `GRPC::BadStatus` keeps its code, details and metadata; any other exception becomes UNKNOWN with the message `"Class: message"`. `GRPCWeb.on_error` is called for each of these, `GRPC::BadStatus` included, so it also sees expected errors. Its block takes three arguments: the exception, the service and the service method. The response content type is the request's Accept header, unless that is unspecified.

### Client

`GRPCWeb::Client` defines a singleton method per RPC. `ClientExecutor` sends binary proto (`application/grpc-web+proto`) with `Net::HTTP`. It takes basic auth from the URL's userinfo, turns network errors into `GRPC::Unavailable`, and raises the `GRPC::BadStatus` subclass that matches the trailer's `grpc-status`.

### Test harness

`docker-compose.yml` defines four services:
- **`ruby`:** runs the specs, with the repo mounted at `/app`. Its `entrypoint.rb` waits for envoy.
- **`envoy`:** the reference gRPC-Web proxy, configured by `spec/support/envoy.yml`. Its upstream is `ruby:9090`.
- **`selenium`:** standalone Chromium. Browser specs use the remote driver.
- **`protoc`:** generates code from the protos, with `spec/` mounted at `/defs`.

Generated code is gitignored and lives in:
- `spec/pb-ruby`
- `spec/pb-js-grpc-web` and `spec/pb-js-grpc-web-text`
- `spec/pb-ts`, which `spec/node-client/pb-ts` symlinks to
- `spec/js-client/main.js`
- `spec/node-client/dist`

The four integration specs:
- **Ruby client to Ruby server:** a `Capybara::Server` boots the Rack app.
- **Browser JS client:** Selenium loads `spec/js-client/test.html`, which the test Rack app serves. The spec polls `window.grpcResponse` and `window.grpcError`.
- **Node client:** the spec shells out to `node dist/client.js`. It uses the same `grpc-web` runtime as the browser client, with TypeScript stubs from `protoc-gen-grpc-web` (`import_style=typescript`) and `xhr2` for the `XMLHttpRequest` that Node lacks.
- **Envoy:** `TestGRPCServer` runs a native gRPC server on port 9090 behind `envoy:8080`.

The test services live in `spec/support`. `TestHelloService` implements the generated `HelloService`, whose RPCs are all unary. `TestStreamingService` declares one RPC of each streaming kind using `Google::Protobuf::StringValue`, so specs can cover streaming RPCs without changing the protos.

## Version coupling and gotchas

- **`protoc-gen-js` and `google-protobuf`:** `Dockerfile.protoc` installs the `protoc-gen-js` version that both client `yarn.lock` files resolve for `google-protobuf`, and the build fails if they differ. Dependabot's `google-protobuf` group (`group-by: dependency-name`) bumps both lockfiles in one PR. The `protoc-gen-grpc-web` plugin version is pinned separately in `Dockerfile.protoc`, and nothing keeps it in step with the `grpc-web` npm runtime. `protoc-gen-js` is installed with `--allow-scripts=protoc-gen-js`, because its postinstall script downloads the plugin binary.
- **Node and gems in the images:** both images install Node from NodeSource with `docker/install-node.sh`, which holds the Node major version. The `ruby` image runs `bundle install` for the `Gemfile` and for each `gemfiles/*/Gemfile`, so the specs run against the locked versions. Those gem sets sit side by side in the image, so container commands need `bundle exec`.
- **Rack 2 and Rack 3:** the gemspec allows `rack >= 2`, and CI runs the full suite on each, in a matrix over `BUNDLE_GEMFILE`. `Gemfile.lock` resolves Rack 3, and `gemfiles/rack_2/Gemfile` pins Rack 2.2. The Rack 2 lockfile differs from `Gemfile.lock` only where Rack 2 forces it. It's a plain `Gemfile` in its own directory, not an Appraisal, because Dependabot only reads files named `Gemfile`. Dependabot's `bundler` group bumps both lockfiles in one PR. It only edits lockfiles (`versioning-strategy: lockfile-only`), and it skips major versions of `rack`, `rack-cors` and `rackup`. The `rack` ignore rule only stops updates to `rack` itself. Without the other rules, Dependabot updated the Rack 2 lockfile to `rack-cors` 3 and `rackup` 2, which need Rack 3, and moved `rack` along with them. It first widened the Rack 2 Gemfile's `rack` requirement to do it (#137). With `lockfile-only`, it locked Rack 3.2.9 against the Gemfile's `~> 2.2` pin (#140). The major-version rules are relative to each lockfile's current versions, so the root lockfile still gets `rack-cors` 3.x and `rackup` 2.x updates. If another gem's update needs Rack 3, the Rack 2 CI run fails in frozen mode. Add an ignore rule for that gem. After changing the gemspec's dependencies, run `bundle install` with each Gemfile. If the two lockfiles drift apart, reseed the Rack 2 one with `cp Gemfile.lock gemfiles/rack_2/Gemfile.lock && BUNDLE_GEMFILE=gemfiles/rack_2/Gemfile bundle lock`. The Rakefile passes `BUNDLE_GEMFILE` to the `ruby` container as a relative path, because `bundle exec` sets it to an absolute host path.
- **`grpc-web` 2.x errors:** they're `RpcError`, an `Error` subclass whose `message` isn't enumerable. WebDriver drops non-enumerable properties, so `ruby_server_js_client_spec.rb` copies out `code`, `message` and `metadata` explicitly. `JSON.stringify` drops them too, so `spec/node-client/client.ts` copies out `code` and `message`.
- **Root `package.json`:** it exists only for `packageManager`. Corepack uses it to pin Yarn for `spec/js-client-src` and `spec/node-client`. There's no root JS project.
- **Dev dependencies:** they go in the gemspec (`add_development_dependency`), not the `Gemfile`.
- **Gusto's allowed-actions list:**
  - **Literal refs:** the list matches the literal `uses:` ref, so a commit SHA doesn't match a tag entry.
  - **Nested actions count:** the list also applies to actions called inside composite actions.
  - **Silent failures:** a disallowed action ends the run in `startup_failure`, which adds no check to the PR, so the PR looks green.
  - **Current workarounds:** zizmor runs on the `zizmorcore/zizmor-action@v0.6.1` tag, with an inline ignore. `release.yml` stays on `rubygems/release-gem` v1.4.2. Dependabot ignores `zizmor-action` entirely and `release-gem` from v1.5.0.
  - **No GitHub API from runners:** the org's IP allow list blocks GitHub-hosted runners from this repo's API, even for reads. So zizmor uses annotations mode instead of a SARIF upload, and `release.yml` can't create the GitHub release.
- **Changelog:** `CHANGELOG.md` lists only user-facing changes: behavior of the shipped code in `lib/`, and gemspec runtime dependencies. Lint, CI, spec, test-client and dev-tooling changes don't go in, and nor do gemspec metadata changes such as authors. Add entries under Unreleased, with a link to the PR. Leave out the commit link, because the squash merge's SHA isn't known until it merges.
- **Releasing:**
  1. Bump `lib/grpc_web/version.rb`, then run `bundle install` and `BUNDLE_GEMFILE=gemfiles/rack_2/Gemfile bundle install` to update the version in both lockfiles. Turn the changelog's Unreleased heading into `## [X.Y.Z](<compare link>) (<date>)`. The bracketed version is what `github_release` looks for.
  2. Merge, then push a `vX.Y.Z` tag. `release.yml` publishes the gem through RubyGems trusted publishing. Its `release` environment only deploys from `v*` tags. CI never exercises `release.yml`.
  3. Once the gem is on RubyGems, run `bundle exec rake github_release` locally (`DRY_RUN=1` previews). It checks the RubyGems gem's SHA-256 and that its files match the tag, then creates the GitHub release with that changelog section as notes and the gem attached.
- **PR titles:** there's no required format. Nothing enforces the `type(scope): subject` format that semantic-release used.
