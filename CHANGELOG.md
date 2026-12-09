# Changelog
 * [Unreleased] Allow `http` 6, which requires Ruby 3.2 or later. Older Rubies keep using `http` 5. With `http` 6, `Client#socket` is an `HTTP::Session` instead of an `HTTP::Client`
 * [Unreleased] Include the `LICENSE` file in the gem and link the source code, changelog, and issue tracker on RubyGems.org
 * [Unreleased] Accept Hash subclasses as params, such as the `ActiveSupport::HashWithIndifferentAccess` that Rails returns from `params.permit(...).to_h`
 * [Unreleased] Apply the client's `symbolize_names` default to JSON responses, including `search_archive`, `account`, and `upload_image`. Before, only a `symbolize_names` passed to a search was used #44
 * [Unreleased] Treat `symbolize_names: nil` like an omitted option: a search uses the client default, and the client returns Symbol keys. Before, `nil` passed to a search returned String keys
 * [Unreleased] Override client defaults with search parameters given with the other key type (String or Symbol). Before, both values were sent, and a `nil` didn't remove the default #45
 * [Unreleased] Decode response media types case-insensitively and allow whitespace before parameters
 * [Unreleased] Identify the library, Ruby runtime, and platform in the `User-Agent` header (e.g. `serpapi-ruby/1.1.0 ruby/3.4.1 (darwin; arm64)`) instead of the `source` query parameter
 * [Unreleased] **BREAKING:** JSON responses with HTTP 200 and a top-level `error` key no longer raise `SerpApiError`. SerpApi returns searches with empty results this way (e.g. "Google hasn't returned any results for this query."), so `search`, `search_archive`, and `extract` now return them as a Hash with the message in `results[:error]`. `SerpApiError` is raised only for non-200 responses. Code that rescued `SerpApiError` to detect empty results must check `results[:error]` instead. With `symbolize_names: false`, these responses were already returned, with the message in `results["error"]` #17
 * [Unreleased] Set `SerpApiError#serpapi_error` and `#search_id` when using `symbolize_names: false`
 * [Unreleased] Raise `SerpApiError` instead of `TypeError` for non-200 responses whose `error` or `search_metadata.id` is not a String
 * [Unreleased] Report the HTTP status instead of a JSON parse error for non-200 responses whose body is not JSON, such as a Cloudflare error page
 * [Unreleased] Raise `SerpApiError` instead of an `EncodingError` for responses whose body doesn't match the charset in their Content-Type
 * [Unreleased] Stop `Client.new` from modifying the params hash passed in, and accept frozen hashes
 * [Unreleased] Read `api_key`, `engine`, `timeout`, `persistent`, and `symbolize_names` given with String keys, and stop sending a String `symbolize_names` key to the API
 * [Unreleased] Add native Extract API support via the `extract` method
 * [Unreleased] Apply the `timeout` option to persistent connections
 * [Unreleased] Add Image API support
 * [Unreleased] Add Markdown search and archive output support
 * [Unreleased] Raise `SerpApiError` for non-200 text responses, including 404 responses from `get('/invalid')`
 * [2026-02-23] 1.0.3 Enhance error object #16
 * [2025-11-17] 1.0.2 Implement `inspect` functions for client #13
 * [2025-07-18] 1.0.1 Add support for old Ruby versions (2.7, 3.0)
 * [2025-07-01] 1.0.0 Full API support
