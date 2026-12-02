# frozen_string_literal: true

require "grpc"
require "google/protobuf/wrappers_pb"

# Declares one RPC of each streaming kind, for specs covering how streaming RPCs are handled.
class TestStreamingService
  include ::GRPC::GenericService

  self.marshal_class_method = :encode
  self.unmarshal_class_method = :decode
  self.service_name = "TestStreamingService"

  rpc :ServerStream, Google::Protobuf::StringValue, stream(Google::Protobuf::StringValue)
  rpc :ClientStream, stream(Google::Protobuf::StringValue), Google::Protobuf::StringValue
  rpc :BidiStream, stream(Google::Protobuf::StringValue), stream(Google::Protobuf::StringValue)

  def server_stream(request, _call = nil)
    [Google::Protobuf::StringValue.new(value: request.value)].each
  end

  def client_stream(_call)
    Google::Protobuf::StringValue.new
  end

  def bidi_stream(requests, _call = nil)
    requests
  end
end
