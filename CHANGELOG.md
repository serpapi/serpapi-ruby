# Changelog

## 2.0.0

* **BREAKING:** JSON responses with HTTP 200 and a top-level `error` key no longer raise `SerpApiError`. SerpApi returns searches with empty results this way (e.g. "Google hasn't returned any results for this query."), so `search`, `search_archive`, and `extract` now return them as a Hash with the message in `results[:error]`. `SerpApiError` is raised only for non-200 responses. Code that rescued `SerpApiError` to detect empty results must check `results[:error]` instead. With `symbolize_names: false`, these responses were already returned, with the message in `results["error"]` #17
* **BREAKING:** Raise `SerpApi::ConnectionError` instead of HTTP.rb errors (`HTTP::ConnectionError`, ...) and `OpenSSL::SSL::SSLError` when a request fails before a complete response is received, and `SerpApi::TimeoutError` (a `ConnectionError`) instead of `HTTP::TimeoutError`. Both are `SerpApiError`s, so `rescue SerpApi::SerpApiError` catches every failed request. The original error is available as `#cause`, and its message is included
* **BREAKING:** Apply the client's `symbolize_names` default to JSON responses, including `search_archive`, `account`, and `upload_image`. Before, only a `symbolize_names` passed to a search was used, so a client created with `symbolize_names: false` still returned Symbol keys #44
* **BREAKING:** Request HTML in `html`. Before, it didn't send `output`, so it returned the JSON response as text unless `output: 'html'` was given
* Return a String from `html` and `search_archive(id, :html)`, as documented, instead of an `HTTP::Response::Body`
* Allow `http` 6, which requires Ruby 3.2 or later. Older Rubies keep using `http` 5, which Bundler selects automatically (see the README for installing without Bundler). With `http` 6, `Client#socket` is an `HTTP::Session` instead of an `HTTP::Client`
* Include the `LICENSE` file in the gem and link the source code, changelog, and issue tracker on RubyGems.org
* Accept Hash subclasses as params, such as the `ActiveSupport::HashWithIndifferentAccess` that Rails returns from `params.permit(...).to_h`
* Return `search_archive` results in the requested format when the client has an `output` default. Before, a client created with `output: 'md'` returned Markdown for `search_archive(id, :json)` and `search_archive(id, :html)`. Without a format, `search_archive` still uses the client's `output` default
* Treat `symbolize_names: nil` like an omitted option: a search uses the client default, and the client returns Symbol keys. Before, `nil` passed to a search returned String keys
* Override client defaults with search parameters given with the other key type (String or Symbol). Before, both values were sent, and a `nil` didn't remove the default #45
* Identify the library, Ruby runtime, and platform in the `User-Agent` header (e.g. `serpapi-ruby/2.0.0 ruby/3.4.1 (darwin; arm64)`) instead of the `source` query parameter
* Set `SerpApiError#serpapi_error` and `#search_id` when using `symbolize_names: false`
* Raise the timeout instead of `HTTP::StateError: body is being streamed` when reading a response body on a persistent connection times out or is interrupted, for example by `Timeout.timeout`, and close the connection so the next request doesn't fail with `HTTP::StateError` (`http` 5) or `HTTP::SocketWriteError` (`http` 6)
* Raise `SerpApiError` instead of `TypeError` for non-200 responses whose `error` or `search_metadata.id` is not a String
* Report the HTTP status instead of a JSON parse error for non-200 responses whose body is not JSON, such as a Cloudflare error page
* Raise `SerpApiError` instead of an `EncodingError` when a response can't be parsed because its body doesn't match the charset in its Content-Type. Older `json` versions don't check the charset, and parse such a body without an error
* Stop `Client.new` from modifying the params hash passed in, and accept frozen hashes
* Read `api_key`, `engine`, `timeout`, `persistent`, and `symbolize_names` given with String keys, and stop sending a String `symbolize_names` key to the API
* Add native Extract API support via the `extract` method
* Apply the `timeout` option to persistent connections
* Add Image API support
* Add Markdown search and archive output support

## 1.0.3

* Enhance error object #16

## 1.0.2

* Implement `inspect` functions for client #13

## 1.0.1

* Add support for old Ruby versions (2.7, 3.0)

## 1.0.0

* Full API support
