require_relative 'lib/serpapi/version'

Gem::Specification.new do |s|
  s.name        = 'serpapi'
  s.version     = SerpApi::VERSION
  s.summary     = 'Official Ruby library for SerpApi'
  s.description = 'Give your applications access to real-time search data from 200+ search engines and the ability to read any public page with our new Extract API. Access a vast range of data, including web search results, local business listings, and product information from Google, Google Maps, Google Shopping, Baidu, Yandex, Yahoo, eBay, App Store, and more.'
  s.authors     = ['Josef Strzibny', 'Victor Benarbia', 'Julien Khaleghy']
  s.email       = 'support@serpapi.com'
  s.files       = Dir['{lib}/serpapi.rb'] + Dir['{lib}/serpapi/*.rb'] + ['LICENSE']
  s.require_paths = ['lib']
  s.homepage    = 'https://github.com/serpapi/serpapi-ruby'
  s.license     = 'MIT'
  s.metadata    = {
    'source_code_uri' => 'https://github.com/serpapi/serpapi-ruby',
    'changelog_uri' => 'https://github.com/serpapi/serpapi-ruby/blob/master/CHANGELOG.md',
    'bug_tracker_uri' => 'https://github.com/serpapi/serpapi-ruby/issues'
  }
  s.required_ruby_version = '>= 2.7'
  s.add_dependency 'http', '>= 5.2', '< 7'
end
