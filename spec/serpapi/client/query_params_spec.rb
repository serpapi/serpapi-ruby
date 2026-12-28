require 'spec_helper'
require 'stringio'

# These specs stub HTTP::Client#perform, so they make no HTTP request to serpapi.com.
describe 'query parameters' do
  let(:response) do
    double(status: 200, body: '{}', headers: { 'Content-Type' => 'application/json' }, cookies: [], flush: nil)
  end
  let(:requests) { [] }

  before do
    allow_any_instance_of(HTTP::Client).to receive(:perform) do |_http, request, _options|
      requests << request
      response
    end
  end

  # Query string of the last request as [name, value] pairs, duplicates included
  def sent_query
    URI.decode_www_form(requests.last.uri.query)
  end

  [['engine', :engine], [:engine, 'engine']].each do |default_key, call_key|
    it "overrides a #{default_key.inspect} client default with #{call_key.inspect}" do
      client = SerpApi::Client.new(default_key => 'google', api_key: 'test-key', persistent: false)

      client.search(call_key => 'bing', q: 'coffee')

      expect(sent_query).to contain_exactly(%w[engine bing], %w[api_key test-key], %w[q coffee])
      expect(client.params).to eq(default_key => 'google', api_key: 'test-key')
    end
  end

  it 'removes a client default when a search sets it to nil with the other key type' do
    client = SerpApi::Client.new('location' => 'Austin, TX', api_key: 'test-key', persistent: false)

    client.search(q: 'coffee', location: nil)

    expect(sent_query).to contain_exactly(%w[api_key test-key], %w[q coffee])
  end

  it 'sends the Symbol key value when a search has both key types' do
    client = SerpApi::Client.new(api_key: 'test-key', persistent: false)

    client.search(q: 'coffee', 'output' => 'html', output: 'json')

    expect(sent_query).to contain_exactly(%w[api_key test-key], %w[q coffee], %w[output json])
  end

  it 'overrides a client default API key in an image upload' do
    client = SerpApi::Client.new('api_key' => 'default-key', persistent: false)

    client.upload_image(StringIO.new('image data'), api_key: 'call-key')

    body = +''
    requests.last.body.each { |chunk| body << chunk }
    expect(body.scan(/name="api_key"\r\n\r\n(.*?)\r\n/)).to eq([['call-key']])
  end

  %i[json html md].each do |format|
    it "requests a #{format.inspect} archive over the client default output" do
      client = SerpApi::Client.new(output: 'md', api_key: 'test-key', persistent: false)

      client.search_archive('archive-id', format)

      expect(requests.last.uri.path).to eq("/searches/archive-id.#{format}")
      expect(sent_query).to contain_exactly(%w[api_key test-key], ['output', format.to_s])
    end
  end

  %w[html MD json_with_pixel_position].each do |output|
    it "sends the client default output #{output} with an archive request without a format" do
      client = SerpApi::Client.new(output: output, api_key: 'test-key', persistent: false)

      client.search_archive('archive-id')

      expect(sent_query).to contain_exactly(%w[api_key test-key], ['output', output])
    end
  end

  it 'requests a JSON archive without a format and a client default output' do
    client = SerpApi::Client.new(api_key: 'test-key', persistent: false)

    client.search_archive('archive-id')

    expect(requests.last.uri.path).to eq('/searches/archive-id.json')
    expect(sent_query).to contain_exactly(%w[api_key test-key])
  end

  [false, 'md', :xml].each do |format|
    it "rejects the archive format #{format.inspect}" do
      client = SerpApi::Client.new(api_key: 'test-key', persistent: false)

      expect { client.search_archive('archive-id', format) }.to raise_error(SerpApi::SerpApiError, /format must be/)
      expect(requests).to be_empty
    end
  end

  context 'when the response has no Content-Type' do
    let(:response) { double(status: 200, body: '{}', headers: {}, cookies: [], flush: nil) }

    { json: {}, html: '{}', md: '{}' }.each do |format, result|
      it "decodes a #{format.inspect} archive in the requested format" do
        client = SerpApi::Client.new(output: 'md', api_key: 'test-key', persistent: false)

        expect(client.search_archive('archive-id', format)).to eq(result)
      end
    end
  end

  context 'when an archive request fails' do
    let(:response) { double(status: 404, body: '{}', headers: {}, cookies: [], flush: nil) }
    let(:client) { SerpApi::Client.new(api_key: 'test-key', persistent: false) }

    it 'reports no search params without a format' do
      expect { client.search_archive('archive-id') }.to raise_error(SerpApi::SerpApiError) { |error|
        expect(error).to have_attributes(search_params: {}, decoder: :json)
      }
    end

    it 'reports the requested format' do
      expect { client.search_archive('archive-id', :md) }.to raise_error(SerpApi::SerpApiError) { |error|
        expect(error).to have_attributes(search_params: { output: :md }, decoder: :md)
      }
    end
  end
end
