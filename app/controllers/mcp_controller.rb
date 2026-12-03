# The MCP server that Claude's apps connect to as a custom connector, to add, list, and complete reminders. Claude
# calls it from the internet (through Tailscale Funnel; see config/tailscale/serve.json), and it takes nothing but a
# user's API token: no cookies, no browser session.
class McpController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  TOOLS = [CreateReminderTool, ListRemindersTool, CompleteReminderTool].freeze

  before_action :authenticate

  def serve
    status, headers, body = transport.handle_request(request)
    self.status = status
    response.headers.merge!(headers)
    self.response_body = body
  end

  private

  def authenticate
    authenticate_with_http_token { |token| Current.user = User.find_by(api_token: token) } ||
      request_http_token_authentication
  end

  def transport
    server = MCP::Server.new(name: "obsidian_reminders", tools: TOOLS, server_context: { user: Current.user })
    # Stateless, so nothing is kept between requests. The DNS rebinding check, which only accepts loopback hosts, is
    # off: every request needs a bearer token, which a browser never attaches on its own.
    MCP::Server::Transports::StreamableHTTPTransport.new(server, stateless: true, enable_json_response: true,
      serve_subscriptions_listen: false, dns_rebinding_protection: false)
  end
end
