require 'spec_helper'

describe 'Response formats' do
  let(:socket) { double }
  let(:client) { SerpApi::Client.new(api_key: 'test-key') }

  before do
    allow(HTTP).to receive(:timeout).and_return(double(headers: double(persistent: socket)))
  end

  def stub_response(body, content_type, output)
    response = double(status: 200, body: body, headers: { 'Content-Type' => content_type }, flush: nil)
    allow(socket).to receive(:get).with('/search', params: { api_key: 'test-key', q: 'coffee', output: output }).and_return(response)
  end

  it 'returns Markdown when the media type uses mixed case' do
    stub_response('# Results', 'Text/Markdown; charset=UTF-8', 'md')

    expect(client.search(q: 'coffee', output: 'md')).to eq('# Results')
  end

  it 'returns HTML when the media type has whitespace before the parameter' do
    stub_response('<p>Results</p>', 'text/html ; charset=UTF-8', 'html')

    expect(client.search(q: 'coffee', output: 'html')).to eq('<p>Results</p>')
  end

  it 'keeps the requested decoder when there is no recognized media type' do
    stub_response('# Results', nil, 'md')

    expect(client.md(q: 'coffee')).to eq('# Results')
  end
end
