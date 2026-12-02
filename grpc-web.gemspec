# frozen_string_literal: true

lib = File.expand_path("lib", __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

require "grpc_web/version"

Gem::Specification.new do |spec|
  spec.name          = "grpc-web"
  spec.version       = GRPCWeb::VERSION
  spec.authors       = ["Gusto Open Source"]
  spec.email         = ["open-source@gusto.com"]

  spec.summary       = "Host gRPC-Web endpoints for Ruby gRPC services in a Rack or Rails app " \
                       "(over HTTP/1.1). Client included."
  spec.description   = spec.summary
  spec.homepage      = "https://github.com/gusto/grpc-web-ruby"
  spec.license       = "MIT"

  spec.files         = Dir["lib/**/*"]
  spec.require_paths = ["lib"]

  spec.add_dependency "base64"
  spec.add_dependency "google-protobuf"
  spec.add_dependency "grpc"
  spec.add_dependency "rack", ">= 2"

  spec.add_development_dependency "appraisal"
  spec.add_development_dependency "capybara"
  spec.add_development_dependency "pry-byebug"
  spec.add_development_dependency "rack-cors"
  spec.add_development_dependency "rackup"
  spec.add_development_dependency "rake"
  spec.add_development_dependency "rspec"
  spec.add_development_dependency "rubocop"
  spec.add_development_dependency "rubocop-gusto"
  spec.add_development_dependency "rubocop-rspec"
  spec.add_development_dependency "selenium-webdriver"
  spec.add_development_dependency "simplecov"
  spec.add_development_dependency "webmock"
  spec.add_development_dependency "webrick"
end
