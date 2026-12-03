ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module StubHelper
  # Replaces a class method for the duration of the block (minitest 6 no
  # longer ships minitest/mock).
  def with_stubbed_method(klass, method_name, return_value)
    original = klass.method(method_name)
    klass.define_singleton_method(method_name) { |*args, **kwargs| return_value }
    yield
  ensure
    klass.define_singleton_method(method_name, original)
  end
end

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
    include StubHelper
  end
end
