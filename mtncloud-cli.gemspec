# coding: utf-8
lib = File.expand_path('../lib', __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require 'mtncloud/cli/version'

Gem::Specification.new do |spec|
  spec.name          = "mtncloud-cli"
  spec.version       = MtnCloud::Cli::VERSION
  spec.authors       = ["Joseph Henry", "Joshua Ukpozi", "MTN Cloud"]
  spec.summary       = "Provides CLI Interface to MTN Cloud"
  spec.description   = "Cloud application management & orchestration CLI for MTN Cloud. Easily manage and orchestrate VMs on private or public infrastructure and containerized architectures."
  spec.license       = "MIT"

  spec.files         = `git ls-files -z`.split("\x0")
  
  spec.executables   = spec.files.grep(%r{^bin/}) { |f| File.basename(f) }
  spec.test_files    = spec.files.grep(%r{^(test|spec|features)/})
  spec.require_paths = ["lib"]

  spec.required_ruby_version = '>= 2.5.1' # according to http.rb doc
  spec.add_dependency "tins", '~> 1.43.0'
  spec.add_dependency "public_suffix", "4.0.7" # https://github.com/weppos/publicsuffix-ruby/blob/main/CHANGELOG.md
  spec.add_dependency "ffi", "1.15.5" # Fix for mismatched deps: https://github.com/ffi/ffi/issues/1103
  spec.add_development_dependency "bundler", ">= 2.2"
  spec.add_development_dependency "rake"
  spec.add_development_dependency "csv" # the tests parse CSV output; not a default gem from Ruby 3.4
  spec.add_dependency 'term-ansicolor', '~> 1.3.0'
  spec.add_dependency "rest-client", "2.0.2"
  spec.add_dependency 'multipart-post'
  spec.add_dependency "filesize"
  spec.add_dependency 'mime-types'
  spec.add_dependency "http", "5.3.1"
  spec.add_dependency "rubyzip", '~> 2.3.2'
  spec.add_dependency "test-unit"
  # No longer part of Ruby's default libraries as of Ruby 4.0
  spec.add_dependency "readline"
  spec.add_dependency "logger"
  spec.add_dependency "ostruct"
end
