# This script initializes default parameters for interacting with the SerpApi service.
# The `default_params` hash contains the following keys:
# - `engine`: Specifies the search engine to be used, in this case, 'google'.
# - `api_key`: Retrieves the API key from the environment variable `SERPAPI_API_KEY`.
# Ensure that the `SERPAPI_API_KEY` environment variable is set before running this script.

raise 'SERPAPI_API_KEY environment variable must be set' if ENV['SERPAPI_API_KEY'].nil?

require 'serpapi'

# client initialization with default parameters
client = SerpApi::Client.new(
  engine: 'google',
  api_key: ENV['SERPAPI_API_KEY']
)
# search for coffee
results = client.search(q: 'coffee')
unless results[:organic_results]
  puts 'no organic results found'
  exit 1
end
pp results[:organic_results]
puts 'done'
exit 0
