require 'spec_helper'

# Errors raised before a complete response is received (DNS, connection, TLS, timeouts)
# are re-raised as SerpApi::ConnectionError or SerpApi::TimeoutError, keeping the original error as #cause.
describe 'Connection error handling' do
  let(:socket) { double(close: nil) }
  let(:client) { SerpApi::Client.new(api_key: 'test-key', engine: 'google') }

  before do
    allow(HTTP).to receive(:timeout).and_return(double(headers: double(persistent: socket)))
  end

  def json_response(status, body)
    double(status: status, body: JSON.generate(body), headers: { 'Content-Type' => 'application/json' }, flush: nil)
  end

  it 'raises ConnectionError with the original error as cause' do
    original = HTTP::ConnectionError.new('failed to connect: getaddrinfo: nodename nor servname provided')
    allow(socket).to receive(:get).with('/search', anything).and_raise(original)

    expect {
      client.search(q: 'coffee')
    }.to raise_error(SerpApi::ConnectionError) do |error|
      expect(error).to be_a(SerpApi::SerpApiError)
      expect(error).not_to be_a(SerpApi::TimeoutError)
      expect(error.message).to eq('HTTP request failed: failed to connect: getaddrinfo: nodename nor servname provided ' \
                                  'from url: https://serpapi.com/search')
      expect(error.cause).to be(original)
      expect(error.search_params).to eq(q: 'coffee')
      expect(error.response_status).to be_nil
      expect(error.decoder).to eq(:json)
    end
  end

  it 'raises TimeoutError for timeouts' do
    allow(socket).to receive(:get).with('/account', anything).and_raise(HTTP::TimeoutError, 'Read timed out after 120 seconds')

    expect {
      client.account
    }.to raise_error(SerpApi::TimeoutError, %r{\AHTTP request timed out: Read timed out after 120 seconds from url: https://serpapi.com/account\z}) do |error|
      expect(error).to be_a(SerpApi::ConnectionError)
      expect(error.cause).to be_a(HTTP::TimeoutError)
    end
  end

  it 'raises TimeoutError for connect timeouts' do
    allow(socket).to receive(:get).and_raise(HTTP::ConnectTimeoutError, 'Connect timed out after 120 seconds')

    expect { client.search(q: 'coffee') }.to raise_error(SerpApi::TimeoutError) do |error|
      expect(error.cause).to be_a(HTTP::ConnectTimeoutError)
    end
  end

  # HTTP.rb doesn't wrap TLS errors such as an invalid certificate
  it 'raises ConnectionError for TLS errors' do
    allow(socket).to receive(:get).and_raise(OpenSSL::SSL::SSLError, 'certificate verify failed (self-signed certificate)')

    expect { client.search(q: 'coffee') }.to raise_error(SerpApi::ConnectionError, /certificate verify failed/) do |error|
      expect(error.cause).to be_a(OpenSSL::SSL::SSLError)
    end
  end

  it 'keeps the requested decoder' do
    allow(socket).to receive(:get).and_raise(HTTP::ConnectionError, 'failed to connect')

    expect { client.html(q: 'coffee') }.to raise_error(SerpApi::ConnectionError) do |error|
      expect(error.decoder).to eq(:html)
    end
  end

  it 'closes the persistent connection so the next request reconnects' do
    allow(socket).to receive(:get).and_raise(HTTP::ConnectionError, 'failed to connect')
    expect(socket).to receive(:close)

    expect { client.search(q: 'coffee') }.to raise_error(SerpApi::ConnectionError)
  end

  # The body is read lazily, after the request returned. Flushing a body that failed
  # to read raises HTTP::StateError, which must not replace the original error.
  it 'raises the original error when reading the body fails' do
    response = double(status: 200, headers: { 'Content-Type' => 'application/json' })
    allow(response).to receive(:body).and_raise(HTTP::TimeoutError, 'Read timed out after 120 seconds')
    allow(response).to receive(:flush).and_raise(HTTP::StateError, 'body is being streamed')
    allow(socket).to receive(:get).with('/search', anything).and_return(response)

    expect {
      client.search(q: 'coffee')
    }.to raise_error(SerpApi::TimeoutError, /Read timed out after 120 seconds/)
    expect(response).not_to have_received(:flush)
  end

  it 'still flushes the response after a successful request' do
    response = json_response(200, search_metadata: { id: '1' })
    allow(socket).to receive(:get).and_return(response)

    client.search(q: 'coffee')

    expect(response).to have_received(:flush)
  end

  it 'raises ConnectionError for image uploads' do
    allow(socket).to receive(:post).with('/image', anything).and_raise(HTTP::ConnectionError, 'error writing to socket')

    expect {
      client.upload_image(StringIO.new('image'))
    }.to raise_error(SerpApi::ConnectionError, %r{\AHTTP request failed: error writing to socket from url: https://serpapi.com/image\z})
  end

  it 'raises ConnectionError without a persistent connection' do
    http_client = double
    allow(HTTP).to receive(:timeout).and_return(double(headers: http_client))
    allow(http_client).to receive(:get).with('https://serpapi.com/search', anything).and_raise(HTTP::ConnectionError, 'failed to connect')

    client = SerpApi::Client.new(api_key: 'test-key', engine: 'google', persistent: false)

    expect { client.search(q: 'coffee') }.to raise_error(SerpApi::ConnectionError, /failed to connect/)
  end

  it 'does not wrap errors unrelated to the connection' do
    expect {
      client.upload_image('/nonexistent/image.png')
    }.to raise_error(Errno::ENOENT)
  end
end

# The same errors raised by HTTP.rb and OpenSSL over real sockets, from a local server
describe 'Connection error handling with a local server' do
  def start_server(server)
    @servers << server
    @threads << Thread.new do
      loop do
        connection = begin
          server.accept
        rescue OpenSSL::SSL::SSLError, SystemCallError
          next
        end
        @threads << Thread.new(connection) { |c| yield c }
      end
    rescue IOError
      nil # the server was closed
    end
    server.addr[1]
  end

  def self_signed_context
    key = OpenSSL::PKey::EC.generate('prime256v1')
    cert = OpenSSL::X509::Certificate.new
    cert.version = 2
    cert.serial = 1
    cert.subject = cert.issuer = OpenSSL::X509::Name.parse('/CN=127.0.0.1')
    cert.public_key = key
    cert.not_before = Time.now - 60
    cert.not_after = Time.now + 3600
    cert.sign(key, OpenSSL::Digest.new('SHA256'))
    OpenSSL::SSL::SSLContext.new.tap do |context|
      context.cert = cert
      context.key = key
    end
  end

  before do
    @servers = []
    @threads = []
  end

  after do
    @servers.each(&:close)
    @threads.each(&:kill)
  end

  it 'raises ConnectionError when the connection is refused' do
    port = TCPServer.open('127.0.0.1', 0) { |server| server.addr[1] }
    stub_const('SerpApi::Client::BACKEND', "127.0.0.1:#{port}")
    client = SerpApi::Client.new(api_key: 'test-key', engine: 'google', timeout: 5)

    expect { client.search(q: 'coffee') }.to raise_error(SerpApi::ConnectionError, /\AHTTP request failed: failed to connect: /) do |error|
      expect(error.cause).to be_a(HTTP::ConnectionError)
    end
  end

  it 'raises ConnectionError for an invalid certificate' do
    port = start_server(OpenSSL::SSL::SSLServer.new(TCPServer.new('127.0.0.1', 0), self_signed_context), &:close)
    stub_const('SerpApi::Client::BACKEND', "127.0.0.1:#{port}")

    [true, false].each do |persistent|
      client = SerpApi::Client.new(api_key: 'test-key', engine: 'google', timeout: 5, persistent: persistent)

      expect { client.search(q: 'coffee') }.to raise_error(SerpApi::ConnectionError, /certificate verify failed/) do |error|
        expect(error.cause).to be_a(OpenSSL::SSL::SSLError)
      end
    end
  end

  # Before, the timeout was hidden by "HTTP::StateError: body is being streamed",
  # and every later request failed because the connection was still waiting for the body.
  it 'raises TimeoutError when the body stalls, and the next request reconnects' do
    requests = 0
    port = start_server(TCPServer.new('127.0.0.1', 0)) do |connection|
      while (line = connection.gets)
        next unless line == "\r\n"

        requests += 1
        if requests == 1
          connection.write "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 100\r\n\r\n{\"search"
          sleep
        else
          connection.write "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}"
        end
      end
    end
    client = SerpApi::Client.new(api_key: 'test-key', engine: 'google', timeout: 1)
    # The client connects to https://serpapi.com; use a plain HTTP persistent connection to the local server.
    client.instance_variable_set(:@socket, client.send(:http_client).persistent("http://127.0.0.1:#{port}"))

    expect { client.search(q: 'coffee') }.to raise_error(SerpApi::TimeoutError) do |error|
      expect(error.cause).to be_a(HTTP::TimeoutError)
    end
    expect(client.search(q: 'coffee')).to eq({})
  end
end
