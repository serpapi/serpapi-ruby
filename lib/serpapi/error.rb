# Module includes SerpApi error handling.
# frozen_string_literal: true

module SerpApi
  # Custom error class for SerpApi-related errors.
  # Inherits from StandardError.
  # Includes optional attributes for detailed error context.
  # Attributes:
  # - serpapi_error: String error message from SerpApi (optional)
  # - search_params: Hash of search parameters used (optional)
  # - response_status: Integer HTTP or response status code (optional)
  # - search_id: String id returned by the service for the search (optional)
  # - decoder: Symbol representing the decoder/format used (optional) (e.g. :json or :md)
  class SerpApiError < StandardError
    attr_reader :serpapi_error, :search_params, :response_status, :search_id, :decoder

    # All attributes are optional keyword arguments.
    #
    # @param message [String, nil] an optional human message passed to StandardError
    # @param serpapi_error [String, nil] optional error string coming from SerpAPI
    # @param search_params [Hash, nil] optional hash of the search parameters used
    # @param response_status [Integer, nil] optional HTTP or response status code
    # @param search_id [String, nil] optional id returned by the service for the search
    # @param decoder [Symbol, nil] optional decoder/format used (e.g. :json or :md)
    def initialize(message = nil,
                   serpapi_error: nil,
                   search_params: nil,
                   response_status: nil,
                   search_id: nil,
                   decoder: nil)
      super(message)

      @serpapi_error = validate_optional_string(serpapi_error, :serpapi_error)
      @search_params = search_params.dup
      @response_status = validate_optional_integer(response_status, :response_status)
      @search_id = validate_optional_string(search_id, :search_id)
      @decoder = validate_optional_symbol(decoder, :decoder)
    end

    # Return a compact hash representation (omits nil values).
    #
    # @return [Hash]
    def to_h
      {
        message: message,
        serpapi_error: serpapi_error,
        search_params: search_params.dup,
        response_status: response_status,
        search_id: search_id,
        decoder: decoder
      }.compact
    end

    private

    def validate_optional_string(value, name = nil)
      return nil if value.nil?
      raise TypeError, "expected #{name || 'value'} to be a String, got #{value.class}" unless value.is_a?(String)

      value.freeze
    end

    def validate_optional_integer(value, name = nil)
      return nil if value.nil?
      return value if value.is_a?(Integer)

      # Accept numeric-like strings (e.g. "200") by converting; fail otherwise.
      begin
        Integer(value)
      rescue ArgumentError, TypeError
        raise TypeError, "expected #{name || 'value'} to be an Integer (or integer-like), got #{value.inspect}"
      end
    end

    def validate_optional_symbol(value, name = nil)
      return nil if value.nil?
      raise TypeError, "expected #{name || 'value'} to be a Symbol, got #{value.class}" unless value.is_a?(Symbol)

      value
    end
  end

  # Raised when the request to SerpApi fails before a complete response is received:
  # DNS resolution, the connection, the TLS handshake, or reading the response failed.
  # The original error from HTTP.rb or OpenSSL is available as #cause, and its message is included.
  # #response_status is nil.
  class ConnectionError < SerpApiError; end

  # Raised when the request to SerpApi times out (see the client `timeout` option).
  # The original HTTP::TimeoutError is available as #cause.
  class TimeoutError < ConnectionError; end
end
