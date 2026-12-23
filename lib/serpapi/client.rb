# Client implementation for SerpApi.com
#
module SerpApi
  # Client for SerpApi.com
  # powered by HTTP.rb
  #
  #  features:
  #  * async non-block search
  #  * persistent HTTP connection
  #  * search API with JSON, HTML, and Markdown output
  #  * image API
  #  * location API
  #  * account API
  #  * search archive API
  #
  class Client
    # Backend service URL
    BACKEND = 'serpapi.com'.freeze
    # SerpApi errors are JSON even when HTML or Markdown output was requested.
    # Decode the actual Content-Type so JSON responses become Hashes.
    CONTENT_TYPE_DECODERS = { 'application/json' => :json, 'text/html' => :html, 'text/markdown' => :md }.freeze
    # Errors raised when a request fails before a complete response is received.
    # HTTP.rb wraps socket errors in HTTP::Error, but not TLS errors such as an invalid certificate.
    CONNECTION_ERRORS = [HTTP::Error, OpenSSL::SSL::SSLError].freeze

    # HTTP timeout requests
    attr_reader :timeout,
                # Query parameters
                :params,
                # HTTP persistent
                :persistent,
                # HTTP.rb client
                :socket

    # Constructor
    # The `Serpapi::Client` constructor takes a hash of options as input.
    #
    # **Example:**
    #
    # ```ruby
    # require 'serpapi'
    #
    # client = SerpApi::Client.new(
    #   api_key: "secure API key",
    #   engine: "google",
    #   timeout: 30,
    #   persistent: true
    # )
    #
    # result = client.search(q: "coffee")
    #
    # client.close
    # ```
    #
    # **Parameters:**
    #
    # * `api_key`: [String] User secret API key.
    # * `engine`: [String] Search engine selected.
    # * `persistent`: [Boolean] Keep socket connection open to save on SSL handshake / connection reconnectino (2x
    # faster). [default: true]
    # * `async`: [Boolean] Support non-blocking job submission. [default: false]
    # * `timeout`: [Integer] HTTP get max timeout in seconds [default: 120s == 2m]
    # * `symbolize_names`: [Boolean] Convert JSON keys to symbols. [default: true]
    #
    # **Key:**kr
    #
    # The `key` parameter can be either a symbol or a string.
    #
    # **Note:**
    #
    # * All parameters are optional.
    # * The `close` method should be called when the client is no longer needed.
    #
    # @param [Hash] params default for the search
    #
    def initialize(params = {})
      raise SerpApiError, 'params cannot be nil' if params.nil?
      raise SerpApiError, "params must be hash, not: #{params.class}" unless params.is_a?(Hash)

      # store client HTTP request timeout
      @timeout = option(params, :timeout) || 120
      @timeout.freeze

      # enable HTTP persistent mode
      @persistent = option(params, :persistent, true)
      @persistent.freeze

      # set default query parameters without the client only configuration keys
      # (reject returns a new hash, so the caller's hash is never modified)
      @params = params.reject { |key, _| [:timeout, :persistent].any? { |name| name.to_s == key.to_s } }

      # ensure default parameter would not be modified later
      @params.freeze

      # create connection socket
      return unless persistent?

      @socket = http_client.persistent("https://#{BACKEND}")
    end

    # perform a search using SerpApi.com
    #
    # see: https://serpapi.com/search-api
    #
    # note that the raw response
    #                 from the search engine is converted to JSON by SerpApi.com backend.
    #                 thus, most of the compute power is on the backsdend and not on the client side.
    # A search that completed with empty results (e.g. "Google hasn't returned any results for this query.")
    # is successful: it is returned with a top-level `error` key instead of raising.
    #
    # @param [Hash] params includes engine, api_key, search fields and more..
    #                this override the default params provided to the constructor.
    # @return [Hash|String] search results formatted as a Hash or raw text.
    # @raise [SerpApiError] if the HTTP status is not 200.
    def search(params = {})
      get('/search', :json, params)
    end

    # html search perform a search using SerpApi.com
    #  the output is raw HTML from the search engine.
    #  it is useful for training AI models, RAG, debugging
    #   or when you need to parse the HTML yourself.
    #
    # @return [String] raw HTML search results.
    def html(params = {})
      get('/search', :html, force_output(params, 'html'))
    end

    # Perform a search using SerpApi.com and return results optimized for LLMs and AI agents.
    # The output contains Markdown tables, links, and YAML frontmatter.
    #
    # @param [Hash] params includes engine, api_key, search fields and more.
    # @return [String] search results formatted as Markdown.
    def md(params = {})
      get('/search', :md, force_output(params, 'md'))
    end

    # Extract the content of any public web page using the Extract API.
    #
    # The Extract API returns the page's main content as Markdown, along with
    # page information, meta tags, Open Graph / Twitter Card / Dublin Core,
    # JSON-LD, microdata, inline links / images / videos / audios, and feeds.
    # URLs covered by a dedicated SerpApi engine (such as Google or Bing search
    # pages) are redirected to that engine and return its results.
    #
    # Modes (via the `mode` parameter):
    # * `scrape` (default): extract a single page.
    # * `map`: list the website's URLs from page links and sitemaps, returns a `urls` array.
    #   Set `include_sitemap: false` to list only URLs linked from the page.
    #   Set `include_subdomains: true` to include other subdomains (also in `crawl` mode).
    # * `crawl`: follow links on the same website up to `max_pages` / `max_depth`,
    #   returns a `pages` array. Consumes one search credit per extracted page.
    #   `max_pages` defaults to 10 (maximum 100), including the starting page.
    #
    # The `timeout` parameter is the Extract API fetch timeout in milliseconds.
    # The client HTTP timeout is set in seconds with `SerpApi::Client.new(timeout: ...)`.
    #
    # A page that could not be extracted (e.g. the URL does not return an HTML document)
    # is returned like the API returns it: with a top-level `error` key and no `markdown`,
    # instead of raising.
    #
    # **Example:**
    #
    # ```ruby
    # client = SerpApi::Client.new(api_key: ENV['SERPAPI_API_KEY'])
    #
    # # scrape a single page
    # result = client.extract(url: 'https://example.com/')
    # puts result[:markdown]
    #
    # # get only the page's Markdown as a String
    # markdown = client.extract(url: 'https://example.com/', output: 'md')
    #
    # # crawl a website
    # result = client.extract(url: 'https://books.toscrape.com/', mode: 'crawl', max_pages: 3, max_depth: 1)
    # pp result[:pages]
    # ```
    #
    # doc: https://serpapi.com/extract-api
    #
    # @param [Hash] params Extract API parameters, must include :url
    #                (target absolute http(s) URL). Optional parameters:
    #                mode, max_pages, max_depth, include_subdomains,
    #                include_sitemap, prefetch_delay, timeout, include_tags,
    #                exclude_tags, include_markdown, device, no_cache, async,
    #                zero_trace, output, json_restrictor.
    # @return [Hash|String] extraction results as a Hash, or a String for `output: 'md'` or `'html'`.
    # @raise [SerpApiError] if `url` is missing or the HTTP status is not 200.
    def extract(params = {})
      raise SerpApiError, "params must be hash, not: #{params.class}" unless params.is_a?(Hash)
      raise SerpApiError, 'url parameter is required by the extract API' if params[:url].to_s.empty? && params['url'].to_s.empty?

      search(params.reject { |key, _| key.to_s == 'engine' }.merge(engine: 'extract'))
    end

    # Get location using Location API
    #
    # example: spec/serpapi/location_api_spec.rb
    # doc: https://serpapi.com/locations-api
    #
    # @param [Hash] params must includes fields: q, limit
    # @return [Array<Hash>] list of matching locations
    def location(params = {})
      get('/locations.json', :json, params)
    end

    # Upload an image using the Image API.
    # The returned image ID can be supplied to Search API engines that support
    # uploaded images, such as Google Lens. Image IDs expire after 10 minutes.
    #
    # doc: https://serpapi.com/image-api
    #
    # @param [String, Pathname, IO] image path or readable image stream
    # @param [Hash] params request parameters, such as an API key overriding the client default
    # @return [Hash] upload result containing the image ID
    def upload_image(image, params = {})
      if image.is_a?(String) || (defined?(Pathname) && image.is_a?(Pathname))
        ::File.open(image, 'rb') do |file|
          post('/image', :json, params, image: HTTP::FormData::File.new(file))
        end
      else
        post('/image', :json, params, image: HTTP::FormData::File.new(image).tap(&:rewind))
      end
    end

    # Retrieve search result from the Search Archive API
    #
    # ```ruby
    # client = SerpApi::Client.new(engine: 'google', api_key: ENV['SERPAPI_API_KEY'])
    # results = client.search(q: 'Coffee', location: 'Portland')
    # search_id = results[:search_metadata][:id]
    # archive_search = client.search_archive(search_id)
    # ```
    # example: spec/serpapi/client/search_archive_api_spec.rb
    # doc: https://serpapi.com/search-archive-api
    #
    # Archived searches with empty results are returned with a top-level `error` key instead of raising.
    #
    # @param [String|Integer] search_id from original search `results[:search_metadata][:id]`
    # @param [Symbol] format :json, :html, or :md [default: the client `output`, or :json]
    # @return [String|Hash] raw HTML, Markdown, or JSON / Hash
    # @raise [SerpApiError] if the HTTP status is not 200.
    def search_archive(search_id, format = nil)
      format = (format || option(@params, :output) || :json).to_s.downcase
      raise SerpApiError, 'format must be json, html, or md' unless %w[json html md].include?(format)

      # The path extension sets the format. An `output` query parameter would take precedence
      # over it, so don't send the client default.
      get("/searches/#{search_id}.#{format}", format.to_sym, output: nil)
    end

    # Get account information using Account API
    #
    # example: spec/serpapi/client/account_api_spec.rb
    # doc: https://serpapi.com/account-api
    #
    # @param [String] api_key secret key [optional if already provided to the constructor]
    # @return [Hash] account information
    def account(api_key = nil)
      params = (api_key.nil? ? {} : { api_key: api_key })
      get('/account', :json, params)
    end

    # @return [String] default search engine
    def engine
      option(@params, :engine)
    end

    # @return [String] api_key user secret API key as provided to the constructor
    def api_key
      option(@params, :api_key)
    end

    # close open connection if active
    def close
      @socket.close if @socket
    end

    # User-Agent sent with every request so SerpApi can report library usage by version, Ruby runtime, and platform.
    #
    # @return [String] e.g. "serpapi-ruby/1.1.0 ruby/3.4.1 (darwin; arm64)"
    def user_agent
      "serpapi-ruby/#{SerpApi::VERSION} #{RUBY_ENGINE}/#{RUBY_ENGINE_VERSION} (#{Gem::Platform.local.os}; #{Gem::Platform.local.cpu})"
    end

    def inspect
      masked_key = api_key && (api_key.length > 8 ? "#{api_key[..3]}****#{api_key[-4..]}" : '****')
      "#<#{self.class} @engine=#{engine} @timeout=#{timeout} @persistent=#{persistent} api_key=#{masked_key}>"
    end

    private

    # Read an option passed with either a Symbol or a String key, the Symbol key first.
    def option(hash, name, default = nil)
      hash.fetch(name) { hash.fetch(name.to_s, default) }
    end

    def force_output(params, format)
      return params unless params.is_a?(Hash)

      params.reject { |key, _| key.to_s == 'output' }.merge(output: format)
    end

    # @param [Hash] params to merge with default parameters provided to the constructor.
    # @return [Hash] merged query parameters after cleanup, with Symbol keys
    def query(params)
      raise SerpApiError, "params must be hash, not: #{params.class}" unless params.is_a?(Hash)

      # merge default params with custom params, which override a default
      # given with either key type (String or Symbol). to_h copies a Hash subclass to a plain Hash
      # first: in ActiveSupport::HashWithIndifferentAccess, key? finds every String key by its Symbol,
      # so symbolize_keys would drop them all
      q = symbolize_keys(@params.to_h).merge(symbolize_keys(params.to_h))

      # do not pollute default params with custom params
      q.delete(:symbolize_names)

      # delete empty key/value
      q.compact
    end

    # A String and a Symbol key name the same request parameter. When a hash has both,
    # the Symbol key wins, as in #option.
    def symbolize_keys(hash)
      hash.reject { |key, _| key.is_a?(String) && hash.key?(key.to_sym) }.transform_keys(&:to_sym)
    end

    # @return [Boolean] HTTP session persistent enabled
    def persistent?
      persistent
    end

    # Perform HTTP GET request to the SerpApi.com backend endpoint.
    #
    # @param [String] endpoint HTTP service URI
    # @param [Symbol] decoder type :json, :html, or :md
    # @param [Hash] params custom search inputs
    # @return [String|Hash] raw text or decoded response as JSON / Hash
    def get(endpoint, decoder = :json, params = {})
      response = execute_request(:get, endpoint, params: query(params))
      handle_response(response, response_decoder(response, decoder), endpoint, params)
    rescue *CONNECTION_ERRORS => e
      raise_connection_error(e, endpoint, params, decoder)
    end

    # Perform an HTTP POST request with a multipart/form-data body
    #
    # @param [String] endpoint relative SerpApi endpoint, such as "/image"
    # @param [Symbol] decoder response decoder, either :json or :html
    # @param [Hash] params request parameters
    # @param [Hash] form multipart-specific fields, including uploaded files
    # @return [String|Hash] raw HTML or decoded response as JSON / Hash
    def post(endpoint, decoder = :json, params = {}, form = {})
      response = execute_request(:post, endpoint, form: query(params).merge(form))
      handle_response(response, decoder, endpoint, params)
    rescue *CONNECTION_ERRORS => e
      raise_connection_error(e, endpoint, params, decoder)
    end

    # Send the request and read the whole response body.
    # HTTP.rb closes the connection when a request fails, but not when reading the body fails or is
    # interrupted, for example by Timeout.timeout, because the body is read after the request returns.
    # The connection then still waits for the rest of the response, and the next request fails.
    # Closing it makes the next request reconnect. This must be an ensure clause: in Ruby 3.2 and
    # earlier, Timeout.timeout interrupts with throw, which skips rescue clauses.
    def execute_request(method, endpoint, options)
      completed = false
      client = persistent? ? @socket : http_client
      url = persistent? ? endpoint : "https://#{BACKEND}#{endpoint}"
      response = client.public_send(method, url, **options)
      response.body.to_s
      completed = true
      response
    ensure
      @socket&.close unless completed
    end

    # @return [HTTP::Client] HTTP client with the request timeout and the library User-Agent
    def http_client
      HTTP.timeout(timeout).headers('User-Agent' => user_agent)
    end

    def response_decoder(response, default)
      content_type = response.headers['Content-Type'].to_s.partition(';').first.strip.downcase
      CONTENT_TYPE_DECODERS.fetch(content_type, default)
    end

    def handle_response(response, decoder, endpoint, params)
      # Check the status before decoding: an error body may not be JSON.
      raise_for_status!(response, decoder, endpoint, params)

      case decoder
      when :json
        parse_json(response, endpoint, params)
      when :html, :md
        response.body.to_s
      else
        raise SerpApiError, "not supported decoder: #{decoder}, available: :json, :html, :md"
      end
    end

    # Only the HTTP status decides whether a request failed. A top-level `error` key alone
    # does not: SerpApi returns HTTP 200 with an `error` message for searches with empty
    # results, and failed searches come with a non-200 status.
    # see: https://serpapi.com/api-status-and-error-codes
    def raise_for_status!(response, decoder, endpoint, params)
      return if response.status == 200

      details = error_details(response)
      raise_http_error(response, details, endpoint, params, explicit_error: json_value(details, :error), decoder: decoder)
    end

    # SerpApi errors are JSON whatever the requested output. A body that isn't JSON, such as
    # a Cloudflare error page, has no SerpApi error message, so only the status is reported.
    # JSON.parse converts the body to UTF-8 from the charset in Content-Type, which raises
    # an EncodingError when the bytes don't match that charset.
    def error_details(response)
      JSON.parse(response.body)
    rescue JSON::ParserError, EncodingError
      nil
    end

    def parse_json(response, endpoint, params)
      JSON.parse(response.body, symbolize_names: [option(params, :symbolize_names), option(@params, :symbolize_names), true].compact.first)
    rescue JSON::ParserError, EncodingError
      raise_parser_error(response, endpoint, params)
    end

    # Centralized error raising to clean up the logic methods
    def raise_http_error(response, data, endpoint, params, explicit_error: nil, decoder: :json)
      msg = "HTTP request failed with status: #{response.status}"
      msg += " error: #{explicit_error}" if explicit_error

      raise SerpApiError.new(
        "#{msg} from url: https://#{BACKEND}#{endpoint}",
        # SerpApiError requires Strings; a malformed body must not turn this into a TypeError
        serpapi_error: (explicit_error || json_value(data, :error))&.to_s,
        search_params: params,
        response_status: response.status,
        search_id: json_value(json_value(data, :search_metadata), :id)&.to_s,
        decoder: decoder
      )
    end

    # Read a JSON value whether keys were symbolized or not (`symbolize_names: false`).
    def json_value(data, key)
      data.fetch(key) { data[key.to_s] } if data.is_a?(Hash)
    end

    # Raise TimeoutError or ConnectionError. Called from a rescue clause, so Ruby sets #cause to the original error.
    def raise_connection_error(error, endpoint, params, decoder)
      error_class, msg = error.is_a?(HTTP::TimeoutError) ? [TimeoutError, 'timed out'] : [ConnectionError, 'failed']
      raise error_class.new(
        "HTTP request #{msg}: #{error.message} from url: https://#{BACKEND}#{endpoint}",
        search_params: params,
        decoder: decoder
      )
    end

    def raise_parser_error(response, endpoint, params)
      raise SerpApiError.new(
        "JSON parse error: #{response.body} from url: https://#{BACKEND}#{endpoint}",
        search_params: params,
        response_status: response.status,
        decoder: :json
      )
    end
  end
end
