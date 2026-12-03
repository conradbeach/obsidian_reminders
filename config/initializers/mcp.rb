# The MCP server rescues exceptions raised by its tools, answering with a generic internal error; report them too.
MCP.configure do |config|
  config.exception_reporter = ->(exception, server_context) { Rails.error.report(exception, context: server_context) }
end
