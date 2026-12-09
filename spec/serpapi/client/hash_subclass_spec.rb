require 'spec_helper'

# These specs stub the HTTP client, so they make no HTTP request to serpapi.com.
describe 'params given as a Hash subclass' do
  let(:client) { SerpApi::Client.new(engine: 'google', api_key: 'test_key', persistent: false) }
  let(:hash_subclass) { Class.new(Hash) }

  # Behaves like ActiveSupport::HashWithIndifferentAccess, which Rails returns from
  # params.permit(...).to_h: keys are Strings, key? finds them with Symbols too,
  # and reject and merge return the same class with String keys.
  let(:indifferent_hash) do
    Class.new(Hash) do
      def key?(key)
        super(key.to_s)
      end

      def reject(&block)
        self.class[super]
      end

      def merge(other)
        self.class[super(other.transform_keys(&:to_s))]
      end
    end
  end

  # Returns the query parameters sent over HTTP, after merging client defaults.
  def sent_params
    http = double
    response = double(status: 200, body: '{}', headers: { 'Content-Type' => 'application/json' })
    sent = nil
    allow(HTTP).to receive(:timeout).and_return(double(headers: http))
    allow(http).to receive(:get) do |_url, params:|
      sent = params
      response
    end
    yield
    sent
  end

  it 'builds a client from a Hash subclass' do
    client = SerpApi::Client.new(hash_subclass[engine: 'google', api_key: 'test_key', persistent: false])

    expect(client.engine).to eq('google')
    expect(client.api_key).to eq('test_key')
    expect(client.persistent).to be false
    expect(client.params).to eq(engine: 'google', api_key: 'test_key')
  end

  it 'searches with a Hash subclass' do
    params = sent_params { client.search(hash_subclass[q: 'coffee']) }

    expect(params).to eq(engine: 'google', api_key: 'test_key', q: 'coffee')
  end

  it 'extracts with a Hash subclass' do
    params = sent_params { client.extract(hash_subclass[url: 'https://example.com/']) }

    expect(params).to eq(engine: 'extract', api_key: 'test_key', url: 'https://example.com/')
  end

  it 'overrides a client default with an indifferent hash' do
    params = sent_params { client.search(indifferent_hash['engine' => 'bing', 'q' => 'coffee']) }

    expect(params).to eq(engine: 'bing', api_key: 'test_key', q: 'coffee')
  end

  it 'sends the defaults of a client built from an indifferent hash' do
    client = SerpApi::Client.new(indifferent_hash['engine' => 'google', 'api_key' => 'test_key', 'persistent' => false])

    params = sent_params { client.html(q: 'coffee') }

    expect(params).to eq(engine: 'google', api_key: 'test_key', q: 'coffee', output: 'html')
  end

  it 'replaces the client engine when extracting with an indifferent hash' do
    params = sent_params { client.extract(indifferent_hash['url' => 'https://example.com/']) }

    expect(params).to eq(engine: 'extract', api_key: 'test_key', url: 'https://example.com/')
  end
end
