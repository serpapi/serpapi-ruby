require 'spec_helper'

# These specs stub the HTTP client, so they make no HTTP request to serpapi.com.
describe 'symbolize_names search option' do
  let(:http) { double }
  let(:client) { SerpApi::Client.new(api_key: 'test-key', engine: 'google', persistent: false) }
  let(:response) do
    double(status: 200, body: '{"search_metadata":{"id":"1"}}', headers: { 'Content-Type' => 'application/json' })
  end

  before do
    allow(HTTP).to receive(:timeout).and_return(double(headers: http))
    allow(http).to receive(:get).and_return(response)
  end

  [:symbolize_names, 'symbolize_names'].each do |key|
    it "returns String keys and keeps #{key.inspect} out of the request" do
      results = client.search(q: 'coffee', key => false)

      expect(results).to eq('search_metadata' => { 'id' => '1' })
      expect(http).to have_received(:get) do |_url, options|
        expect(options[:params].keys.map(&:to_s)).not_to include('symbolize_names')
      end
    end
  end

  it 'returns Symbol keys by default' do
    expect(client.search(q: 'coffee')).to eq(search_metadata: { id: '1' })
  end

  [:symbolize_names, 'symbolize_names'].each do |key|
    it "returns Symbol keys when #{key.inspect} is nil" do
      expect(client.search(q: 'coffee', key => nil)).to eq(search_metadata: { id: '1' })
    end
  end

  describe 'client default' do
    [:symbolize_names, 'symbolize_names'].each do |key|
      it "returns String keys and keeps #{key.inspect} out of the request" do
        client = SerpApi::Client.new(api_key: 'test-key', persistent: false, key => false)

        expect(client.search(q: 'coffee')).to eq('search_metadata' => { 'id' => '1' })
        expect(http).to have_received(:get) do |_url, options|
          expect(options[:params].keys.map(&:to_s)).not_to include('symbolize_names')
        end
      end
    end

    it 'is overridden by the search option' do
      client = SerpApi::Client.new(api_key: 'test-key', persistent: false, symbolize_names: false)

      expect(client.search(q: 'coffee', 'symbolize_names' => true)).to eq(search_metadata: { id: '1' })
    end

    it 'is used when the search option is nil' do
      client = SerpApi::Client.new(api_key: 'test-key', persistent: false, symbolize_names: false)

      expect(client.search(q: 'coffee', symbolize_names: nil)).to eq('search_metadata' => { 'id' => '1' })
    end

    [:symbolize_names, 'symbolize_names'].each do |key|
      it "keeps Symbol keys when #{key.inspect} is nil" do
        client = SerpApi::Client.new(api_key: 'test-key', persistent: false, key => nil)

        expect(client.search(q: 'coffee')).to eq(search_metadata: { id: '1' })
        expect(client.search_archive('1')).to eq(search_metadata: { id: '1' })
      end
    end

    it 'applies to search_archive, which has no search option' do
      client = SerpApi::Client.new(api_key: 'test-key', persistent: false, symbolize_names: false)

      expect(client.search_archive('1')).to eq('search_metadata' => { 'id' => '1' })
    end
  end
end
