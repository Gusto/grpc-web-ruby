# frozen_string_literal: true

require "bundler/gem_tasks"
require "pathname"
require "rake/clean"
require "rspec/core/rake_task"

RSpec::Core::RakeTask.new(:spec)

CLEAN.include("spec/pb-ruby/*.rb")
CLEAN.include("spec/pb-js-grpc-web/*.js")
CLEAN.include("spec/pb-js-grpc-web-text/*.js")
CLEAN.include("spec/pb-ts/*.js")
CLEAN.include("spec/pb-ts/*.ts")
CLEAN.include("spec/js-client/main.js")
CLEAN.include("spec/node-client/dist/*")

desc "Stop the Docker Compose services"
task :down do
  sh "docker compose down"
end

desc "Build the Docker Compose images"
task :build do
  sh "docker compose build"
end

def protoc(output_opts)
  proto_files = Dir[File.join(File.expand_path("spec", __dir__), "pb-src/**/*.proto")]

  # Generate grpc-web (binary format) JS files
  sh [
    "docker compose run --rm --remove-orphans --entrypoint protoc protoc",
    "--plugin=protoc-gen-js=/usr/lib/node_modules/protoc-gen-js/bin/protoc-gen-js",
    "--plugin=protoc-gen-grpc-web=/usr/local/bin/protoc-gen-grpc-web",
    "--plugin=protoc-gen-grpc-ruby=/usr/local/bin/grpc_tools_ruby_protoc_plugin",
    output_opts,
    "-I /defs/pb-src",
    proto_files.map { File.basename(it) },
  ].flatten.join(" ")
end

desc "Generate the JS client code from the protos"
task compile_protos_js: [:down, :build] do
  protoc %w(
    --js_out=import_style=commonjs:/defs/pb-js-grpc-web
    --grpc-web_out=import_style=commonjs,mode=grpcweb:/defs/pb-js-grpc-web
  )

  protoc %w(
    --js_out=import_style=commonjs:/defs/pb-js-grpc-web-text
    --grpc-web_out=import_style=commonjs,mode=grpcwebtext:/defs/pb-js-grpc-web-text
  )
end

desc "Generate the Ruby code from the protos"
task :compile_protos_ruby do
  protoc %w(
    --ruby_out=/defs/pb-ruby
    --grpc-ruby_out=/defs/pb-ruby
  )
end

desc "Generate the TypeScript client code from the protos"
task :compile_protos_ts do
  protoc %w(
    --js_out=import_style=commonjs,binary:/defs/pb-ts
    --grpc-web_out=import_style=typescript,mode=grpcweb:/defs/pb-ts
  )
end

desc "Generate the JS, TypeScript and Ruby code from the protos"
task compile_protos: [:compile_protos_js, :compile_protos_ts, :compile_protos_ruby]

desc "Build the browser JS client with webpack"
task compile_js_client: [:down, :build, :compile_protos_js] do
  compile_js_cmd = '"cd spec/js-client-src; yarn install; yarn run webpack"'
  sh "docker compose run --rm --use-aliases --remove-orphans ruby #{compile_js_cmd}"
end

desc "Build the Node client with tsc"
task compile_node_client: [:down, :build, :compile_protos_ts] do
  compile_node_cmd = '"cd spec/node-client; yarn install; yarn build"'
  sh "docker compose run --use-aliases --remove-orphans ruby #{compile_node_cmd}"
end

desc "Build the browser JS and Node clients"
task compile_clients: [:compile_js_client, :compile_node_client]

desc "Generate code from the protos and build the clients"
task compile: [:compile_protos, :compile_clients]

# bundle exec sets BUNDLE_GEMFILE to an absolute host path, which the container can't resolve.
def container_gemfile
  gemfile = File.expand_path(ENV.fetch("BUNDLE_GEMFILE", "Gemfile"))
  Pathname.new(gemfile).relative_path_from(__dir__).to_s
end

desc "Run the specs in the ruby container"
task :run_specs_in_docker do
  sh "docker compose run --rm --use-aliases --remove-orphans " \
     "-e BUNDLE_GEMFILE=#{container_gemfile} ruby bundle exec rspec"
end

desc "Build everything and run the specs in Docker, as CI does"
task default: %i(
  clean
  down
  build
  compile
  run_specs_in_docker
)
