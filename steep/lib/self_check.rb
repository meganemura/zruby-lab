require_relative "environment"
require "steep"
require "steep/cli"
require_relative "../minimal/loaded" if ENV["LAB_TYPED_DIR"]
ENV["GEM_PATH"] = File.expand_path("../../.work", __dir__)
Gem.clear_paths
require "rubygems"
require "bundler"
load File.expand_path("../../.work/steep/exe/steep", __dir__)
