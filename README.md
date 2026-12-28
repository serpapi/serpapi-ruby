# SerpApi Ruby Library

[![serpapi-ruby](https://github.com/serpapi/serpapi-ruby/actions/workflows/ci.yml/badge.svg)](https://github.com/serpapi/serpapi-ruby/actions/workflows/ci.yml) [![Gem Version](https://badge.fury.io/rb/serpapi.svg)](https://badge.fury.io/rb/serpapi)

Integrate search results and web page content into your AI workflow, RAG, fine-tuning, or Ruby application using this official [SerpApi Ruby SDK](https://serpapi.com/integrations/ruby). Search Google, Google Maps, Google Shopping, Baidu, Yandex, Yahoo, eBay, App Stores, and more with [200+ Search APIs](https://serpapi.com/search-engine-apis), and get the content of any public web page with the [Extract API](https://serpapi.com/extract-api).

## Installation

Install the SDK directly with RubyGems:

```bash
gem install serpapi
```

Or add it to your application's `Gemfile`:

```ruby
gem "serpapi"
```

Then install it with Bundler:

```bash
bundle install
```

Ruby 2.7 or later is required. On Ruby versions older than 3.2 we recommend to install the gem using Bundler which selects compatible versions of the dependencies. `gem install serpapi` alone fails because it picks the latest ones. To install without Bundler, install compatible versions first:

```bash
gem install ffi --platform ruby
gem install public_suffix:5.1.1 http:5.3.1
gem install serpapi
```

## Quickstart

[Create a SerpApi account](https://serpapi.com/users/sign_up?plan=free) to get your API key, then store it in an environment variable:

```bash
export SERPAPI_API_KEY="your_api_key"
```

Run a search for any of our 200+ search engines like Google Search below and access the results as a Ruby `Hash`:

```ruby
require 'serpapi'

client = SerpApi::Client.new(engine: 'google', api_key: ENV['SERPAPI_API_KEY'])
results = client.search(q: 'coffee')
pp results[:organic_results]
```

Get the page of any result page or any public page as a Markdown with the Extract API, using the same client:

```ruby
page = client.extract(url: results[:organic_results].first[:link], output: 'md')
puts page
```

## Features

Here's the list of the main features for the SerpApi Ruby SDK:

- SDK methods for [search APIs](https://serpapi.com/search-engine-apis), the [Extract API](https://serpapi.com/extract-api), [Image API](https://serpapi.com/image-api), [Location API](https://serpapi.com/locations-api), [Search Archive API](https://serpapi.com/search-archive-api), and [Account API](https://serpapi.com/account-api)
- [Asynchronous searches](./demo/demo_async.rb) for submitting non-blocking jobs and retrieving completed results from the Search Archive API
- [Persistent connections and connection pooling](./demo/demo_thread_pool.rb) for reusing HTTP connections across searches
- Configurable HTTP timeouts
- [JSON, token-efficient Markdown, or raw HTML output formats](#output-formats)
- Symbolized or string JSON keys

## Configuration

One client can access all 200+ search engines as well as Extract API. Set defaults when creating it, then override them in individual calls:

```ruby
client = SerpApi::Client.new(
  api_key: ENV['SERPAPI_API_KEY'],
  engine: 'google',
  hl: 'en',
  gl: 'us',
  timeout: 60
)

results = client.search(q: 'coffee', gl: 'gb')
page = client.extract(url: 'https://example.com/')
```

| Option | Default | Description |
| --- | --- | --- |
| `api_key` | None | Your SerpApi API key. Use an environment variable rather than committing it to source control. |
| `engine` | None | The search engine used by `search`, such as `google` or `google_maps`. `extract` always uses the Extract API. |
| `output` | `json` | `json` returns a `Hash`, while `md` (Markdown) and `html` return a `String`. It can be set on the client or per call. See [Output formats](#output-formats). |
| `persistent` | `true` | Reuses the HTTP connection between requests. Use one client per thread, and call `client.close` to release the connection when you no longer need the client. |
| `timeout` | `120` | Timeout in seconds for HTTP requests. A request that takes longer raises `SerpApi::TimeoutError`. |
| `async` | `false` | Submits searches without waiting for them to complete. It can be set on the client or per search. |
| `symbolize_names` | `true` | Returns JSON object keys as symbols. Pass `false` to receive string keys. It can be set on the client or per call. |

API parameters, such as `hl` and `gl` for Google, can also be supplied when creating the client or in each call. Parameters passed to `search` or `extract` override client defaults.

### Output formats

You can request data from any engine in three formats; JSON, Markdown, and HTML.

`search` returns JSON results as a Ruby `Hash` by default. Use `md` for token-efficient Markdown optimized for LLMs and AI agents, or `html` for the raw search-engine HTML. Both return a `String`:

```ruby
results = client.search(q: 'coffee')
markdown = client.md(q: 'coffee')
raw_html = client.html(q: 'coffee')
```

`extract` also returns a `Hash` by default. Pass `output: 'md'` to get only the page's Markdown as a `String`:

```ruby
markdown = client.extract(url: 'https://example.com/', output: 'md')
```

Archived searches are available in the same formats with `client.search_archive(search_id)`, `client.search_archive(search_id, :md)`, or `client.search_archive(search_id, :html)`. Without a format, `search_archive` uses the client's `output` default, or JSON.

Learn more about [SerpApi Markdown output](https://serpapi.com/markdown-output).

### Timeouts

The client `timeout` is not the same as the `timeout` parameter of `extract`. The client `timeout` is in seconds and covers the whole HTTP request. The `extract` `timeout` is in milliseconds and sets how long the Extract API waits for the page. Raise the client `timeout` for slow pages and crawls:

```ruby
client = SerpApi::Client.new(api_key: ENV['SERPAPI_API_KEY'], timeout: 180)
results = client.extract(url: 'https://example.com/', timeout: 60_000)
```

## Examples

Here are some examples for some of our popular search APIs as well as Extract API. You can find the full list of supported engines and parameters in our [documentation](https://serpapi.com/search-engine-apis).

### Google Immersive Product

Get the full product details from Google's immersive product pop-up, including stores and prices, ratings, reviews, and more. The `page_token` comes from `immersive_product_page_token` in Google Shopping results.

```ruby
require 'serpapi'

client = SerpApi::Client.new(api_key: ENV['SERPAPI_API_KEY'])
shopping = client.search(engine: 'google_shopping', q: 'espresso machine')
product = shopping[:shopping_results].find { |result| result[:immersive_product_page_token] }
results = client.search(engine: 'google_immersive_product', page_token: product[:immersive_product_page_token])
pp results[:product_results]
```

[See documentation](https://serpapi.com/google-immersive-product-api)

### Google Images

Scrape Google Images search results, including image URLs, thumbnails, titles, and source pages.

```ruby
require 'serpapi'

client = SerpApi::Client.new(engine: 'google_images', api_key: ENV['SERPAPI_API_KEY'])
results = client.search(q: 'coffee')
pp results[:images_results]
```

[See documentation](https://serpapi.com/images-results)

**Google Images Light**

A [light variant](https://serpapi.com/google-images-light-api) engine called `google_images_light` is also available for faster, lower-cost image searches.

### Google Shopping

Scrape Google Shopping results with product names, prices, ratings, and merchant information.

```ruby
require 'serpapi'

client = SerpApi::Client.new(engine: 'google_shopping', api_key: ENV['SERPAPI_API_KEY'])
results = client.search(q: 'Macbook M4')
pp results[:shopping_results]
```

[See documentation](https://serpapi.com/google-shopping-api)

**Google Shopping Light**

A [light variant](https://serpapi.com/google-shopping-light-api) engine called `google_shopping_light` is also available for faster, lower-cost shopping searches.

### Google Maps

Scrape Google Maps places, including addresses, ratings, reviews, opening hours, and GPS coordinates. The `ll` parameter sets the center and zoom of the map.

```ruby
require 'serpapi'

client = SerpApi::Client.new(engine: 'google_maps', api_key: ENV['SERPAPI_API_KEY'])
results = client.search(q: 'pizza', ll: '@40.7455096,-74.0083012,14z')
pp results[:local_results]
```

[See documentation](https://serpapi.com/google-maps-api)

### Google AI Overview

Google Search results include the AI Overview in `ai_overview` when Google shows one. When Google loads it separately, `ai_overview` contains a `page_token` instead. Pass it to the `google_ai_overview` engine right away, as it expires within a minute.

```ruby
require 'serpapi'

client = SerpApi::Client.new(engine: 'google', api_key: ENV['SERPAPI_API_KEY'])
results = client.search(q: 'how does espresso work')
ai_overview = results[:ai_overview]
if ai_overview&.key?(:page_token)
  ai_overview = client.search(engine: 'google_ai_overview', page_token: ai_overview[:page_token])[:ai_overview]
end
pp ai_overview
```

[See documentation](https://serpapi.com/google-ai-overview-api)

**Google AI Mode**

The [Google AI Mode API](https://serpapi.com/google-ai-mode-api) engine called `google_ai_mode` returns the AI-generated answers of Google AI Mode, with text blocks, references, and more.

### Extract API

Get the main content of any public web page as Markdown, along with page information, meta tags, structured data (Open Graph, Twitter Card, Dublin Core, JSON-LD, microdata), inline links, images, videos, audios, and feeds:

```ruby
require 'serpapi'

client = SerpApi::Client.new(api_key: ENV['SERPAPI_API_KEY'])
results = client.extract(url: 'https://example.com/')
if results[:error]
  puts "Nothing extracted: #{results[:error]}"
else
  pp results[:page_information]
  puts results[:markdown]
end
```

Set `mode` to list the URLs of a website or crawl it. Crawl mode consumes one search credit per extracted page, including the starting page. `max_pages` defaults to `10` (maximum `100`), so a crawl without it can consume up to 10 credits.

```ruby
# List the URLs of a website from page links and sitemaps
results = client.extract(url: 'https://books.toscrape.com/', mode: 'map')
pp results[:urls]

# Crawl a website and extract every visited page
results = client.extract(url: 'https://books.toscrape.com/', mode: 'crawl', max_pages: 3, max_depth: 1)
pp results[:pages]
```

> **Note:** URLs of pages covered by a dedicated SerpApi engine (such as Google, Bing, eBay, or Walmart search pages) are redirected to that engine and return its results.

[See documentation](https://serpapi.com/extract-api) · [See demo](https://github.com/serpapi/serpapi-ruby/blob/master/demo/demo_extract.rb)

## Error handling

The `SerpApi::SerpApiError` exception is raised when the HTTP status of the request is not `200` (for example, an invalid API key, a missing parameter, or no searches left), when a successful JSON response can't be parsed, or when SerpApi can't be reached (see [Connection errors](#connection-errors)). For a failed response, the error includes the details returned by SerpApi:

```ruby
begin
  results = client.search(q: 'coffee')
rescue SerpApi::SerpApiError => e
  e.serpapi_error   # => "Invalid API key. Your API key should be here: https://serpapi.com/manage-api-key"
  e.response_status # => 401
  e.search_id       # => ID of the failed search, when SerpApi created one
end
```

A search with no results from the search engine is still successful, so it is returned like any other search, with the message in `results[:error]`:

```ruby
results = client.search(q: 'a query without results')
results[:search_metadata][:status] # => "Success"
results[:error]                    # => "Google hasn't returned any results for this query."
```

The same applies to `search_archive`, so you can retrieve the metadata of archived searches with empty results, and to `extract`, which returns a page that can't be extracted with the reason in `results[:error]` and no `markdown`.

See [Status and Error Codes](https://serpapi.com/api-status-and-error-codes) for the full list of statuses.

### Connection errors

When the request fails before a complete response is received (for example, DNS resolution, a refused connection, or a TLS error), the client raises `SerpApi::ConnectionError`. When it takes longer than the client `timeout`, the client raises `SerpApi::TimeoutError`, a subclass of `ConnectionError`. Both are subclasses of `SerpApiError`, so `rescue SerpApi::SerpApiError` catches every failed request. They have no `response_status`, and the original error from HTTP.rb or OpenSSL is available as `cause`:

```ruby
begin
  results = client.search(q: 'coffee')
rescue SerpApi::TimeoutError => e
  # retry later, or increase the client timeout
rescue SerpApi::ConnectionError => e
  e.message # => "HTTP request failed: failed to connect: ... from url: https://serpapi.com/search"
  e.cause   # => #<HTTP::ConnectionError: failed to connect: ...>
end
```

When a request doesn't complete, because of a connection error or because something like `Timeout.timeout` interrupted it, the client closes its persistent connection, and the next request opens a new one.

## Documentation

Browse the [Search API documentation](https://serpapi.com/search-engine-apis) for all supported engines and their parameters, and the [Extract API documentation](https://serpapi.com/extract-api) for its modes and options. Use the [Playground](https://serpapi.com/playground) to build a request and generate Ruby code.

Additional SDK resources:

- [Ruby SDK integration page](https://serpapi.com/integrations/ruby)
- [Ruby SDK API reference](https://rubydoc.info/github/serpapi/serpapi-ruby/master)
- [RubyGems package](https://rubygems.org/gems/serpapi)
- [SerpApi status](https://serpapi.com/status)

## Upgrading

Here are important changes from the previous 1.x version:

- Searches with empty results no longer raise `SerpApiError` with the default symbol keys. If you rescued `SerpApiError` to detect them, check `results[:error]` instead. With `symbolize_names: false`, they were already returned, with the message in `results["error"]`.
- Connection failures and timeouts no longer raise the HTTP.rb errors (`HTTP::ConnectionError`, `HTTP::TimeoutError`, ...) or `OpenSSL::SSL::SSLError` directly. If you rescued them, rescue `SerpApi::ConnectionError` and `SerpApi::TimeoutError` instead.
- `symbolize_names: false` passed to `SerpApi::Client.new` now applies to every JSON response. It was ignored before, so if you set it and read results with symbol keys, switch to string keys or remove the option.
- `client.html` now always returns HTML. It returned the JSON response as text before, unless you passed `output: 'html'`. If you parsed that JSON, use `client.search` instead.
- With `http` 6, which is used on Ruby 3.2 or later unless your bundle keeps `http` 5, `client.socket` is an `HTTP::Session` instead of an `HTTP::Client`.

## Performance

### Persistent connections

See how persistent connections can improve the performance of your application across Ruby versions:

| Metric | Ruby 2.7.8 | Ruby 3.4.4 | Ruby 4.0.0 | Improvement (3.4.4 vs 2.7.8) | Improvement (4.0.0 vs 3.4.4) |
|--------|------------|------------|------------|------------------------------|------------------------------|
| **Non-Persistent** | 100.93 req/s | 114.97 req/s | 120.09 req/s | **+13.9%** | **+4.5%** |
| **Persistent** | 226.82 req/s | 255.07 req/s | 296.05 req/s | **+12.4%** | **+16.1%** |

This benchmark was performed on warmup search results using a MacBook Pro 2025 connected via Wi-Fi 6.0 home network on AT&T fiber from Austin, TX (no network optimization).

## Contributing

Contributions are welcome. Make sure to read our [contributing guide](https://github.com/serpapi/serpapi-ruby/blob/master/CONTRIBUTING.md).

© 2026 [SerpApi, LLC](https://serpapi.com)
