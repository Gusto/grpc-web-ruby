# frozen_string_literal: true

RSpec.describe ::GRPCWeb::GRPCRequestProcessor do
  describe "#process" do
    subject(:process) { described_class.process(initial_request) }

    let(:initial_request) do
      instance_double(::GRPCWeb::GRPCWebRequest, service:, service_method:)
    end

    let(:text_coder) { ::GRPCWeb::TextCoder }
    let(:framing) { ::GRPCWeb::RequestFraming }
    let(:serialization) { ::GRPCWeb::MessageSerialization }

    let(:decoded_request) { instance_double(::GRPCWeb::GRPCWebRequest) }
    let(:unframed_request) { instance_double(::GRPCWeb::GRPCWebRequest) }
    let(:deserialized_request) do
      instance_double(
        ::GRPCWeb::GRPCWebRequest,
        service:,
        service_method:,
        body: instance_double(HelloRequest),
        content_type: request_content_type,
        accept: request_accept,
      )
    end
    # A real instance, since the processor looks the RPC up on the service's class.
    let(:service) { TestHelloService.new }
    let(:service_method) { :SayHello }
    let(:request_content_type) { ::GRPCWeb::ContentTypes::JSON_CONTENT_TYPE }
    let(:request_accept) { "*/*" }
    let(:service_response) { HelloResponse.new(message: "not hello") }
    let(:expected_initial_response) { instance_of(::GRPCWeb::GRPCWebResponse) }
    let(:serialized_response) { instance_double(::GRPCWeb::GRPCWebResponse) }
    let(:framed_response) { instance_double(::GRPCWeb::GRPCWebResponse) }
    let(:encoded_response) { instance_double(::GRPCWeb::GRPCWebResponse) }

    before do
      allow(text_coder).to receive(:decode_request).and_return(decoded_request)
      allow(framing).to receive(:unframe_request).and_return(unframed_request)
      allow(serialization).to receive(:deserialize_request).and_return(deserialized_request)
      allow(service).to receive(:say_hello).and_return(service_response)
      allow(serialization).to receive(:serialize_response).and_return(serialized_response)
      allow(framing).to receive(:frame_response).and_return(framed_response)
      allow(text_coder).to receive(:encode_response).and_return(encoded_response)
    end

    it "decodes the initial request" do
      expect(text_coder).to receive(:decode_request).with(initial_request)
      process
    end

    it "unframes the decoded request" do
      expect(framing).to receive(:unframe_request).with(decoded_request)
      process
    end

    it "deserializes the unframed request" do
      expect(serialization).to receive(:deserialize_request).with(unframed_request)
      process
    end

    it "executes the request" do
      expect(service).to receive(:say_hello).with(deserialized_request.body)
      process
    end

    describe "execution response" do
      shared_examples_for "produces the expected initial response" do
        it "produces the expected initial response" do
          expect(serialization).to receive(:serialize_response).with(
            ::GRPCWeb::GRPCWebResponse.new(expected_response_content_type, expected_response_body),
          )
          process
        end
      end

      shared_examples_for "produces the expected initial response with the correct content type" do
        context "when the request accept is nil" do
          let(:request_accept) { nil }

          it_behaves_like "produces the expected initial response" do
            let(:expected_response_content_type) { request_content_type }
          end
        end

        context 'when the request accept is "*/*"' do
          let(:request_accept) { "*/*" }

          it_behaves_like "produces the expected initial response" do
            let(:expected_response_content_type) { request_content_type }
          end
        end

        context 'when the request accept is ""' do
          let(:request_accept) { "" }

          it_behaves_like "produces the expected initial response" do
            let(:expected_response_content_type) { request_content_type }
          end
        end

        context "when the request accepts only a specific content type" do
          let(:request_accept) { ::GRPCWeb::ContentTypes::TEXT_PROTO_CONTENT_TYPE }

          it_behaves_like "produces the expected initial response" do
            let(:expected_response_content_type) { request_accept }
          end
        end
      end

      context "when the service returns a valid response" do
        before { allow(service).to receive(:say_hello).and_return(service_response) }

        it_behaves_like "produces the expected initial response with the correct content type" do
          let(:expected_response_body) { service_response }
        end
      end

      context "when the service raises an error" do
        let(:error) { StandardError.new("something went wrong") }

        before { allow(service).to receive(:say_hello).and_raise(error) }

        it_behaves_like "produces the expected initial response with the correct content type" do
          let(:expected_response_body) { error }
        end
        it "calls the error handler" do
          expect(::GRPCWeb.on_error).to receive(:call).with(error, service, service_method)
          process
        end
      end
    end

    it "serializes the initial response" do
      expect(serialization).to receive(:serialize_response).with(expected_initial_response)
      process
    end

    it "frames the serialized response" do
      expect(framing).to receive(:frame_response).with(serialized_response)
      process
    end

    it "encodes the framed response" do
      expect(text_coder).to receive(:encode_response).with(framed_response)
      process
    end

    it "returns the encoded response" do
      expect(process).to eq(encoded_response)
    end
  end

  # The handler for an RPC named Send is #send, which shadows Object#send.
  describe "#process with an RPC named Send" do
    subject(:process) { described_class.process(request) }

    let(:service) do
      Class.new do
        include ::GRPC::GenericService

        self.marshal_class_method = :encode
        self.unmarshal_class_method = :decode
        self.service_name = "TestSendService"

        rpc :Send, Google::Protobuf::StringValue, Google::Protobuf::StringValue

        def send(request, _call = nil)
          Google::Protobuf::StringValue.new(value: "sent #{request.value}")
        end
      end.new
    end
    let(:request) do
      message = Google::Protobuf::StringValue.encode(Google::Protobuf::StringValue.new(value: "it"))
      body = ::GRPCWeb::MessageFraming.pack_frames([::GRPCWeb::MessageFrame.payload_frame(message)])
      ::GRPCWeb::GRPCWebRequest.new(
        service,
        :Send,
        ::GRPCWeb::ContentTypes::PROTO_CONTENT_TYPE,
        "*/*",
        body,
      )
    end

    it "calls the handler with the request" do
      payloads = ::GRPCWeb::MessageFraming.unpack_frames(process.body).select(&:payload?)
      values = payloads.map { Google::Protobuf::StringValue.decode(it.body).value }
      expect(values).to eq(["sent it"])
    end
  end

  describe "#process with a streaming RPC" do
    subject(:process) { described_class.process(request) }

    # The body isn't valid gRPC-Web framing, so the spec fails if the request gets decoded.
    let(:request) do
      ::GRPCWeb::GRPCWebRequest.new(service, service_method, content_type, "*/*", "not decoded")
    end
    let(:service) { TestStreamingService.new }
    let(:content_type) { ::GRPCWeb::ContentTypes::PROTO_CONTENT_TYPE }
    let(:response_frames) { ::GRPCWeb::MessageFraming.unpack_frames(process.body) }

    shared_examples_for "an unimplemented RPC" do |handler, kind|
      it "responds with only an UNIMPLEMENTED trailer" do
        expect(response_frames.map(&:frame_type)).to eq([::GRPCWeb::MessageFrame::HEADER_FRAME_TYPE])
        expect(response_frames.first.body).to eq(
          "grpc-status:12\r\ngrpc-message:#{service_method} is a #{kind} RPC, " \
          "which grpc-web-ruby does not support\r\nx-grpc-web:1\r\n",
        )
      end

      it "does not call the handler" do
        expect(service).not_to receive(handler)
        process
      end

      it "does not call the error handler" do
        expect(::GRPCWeb.on_error).not_to receive(:call)
        process
      end
    end

    context "with a server streaming RPC" do
      let(:service_method) { :ServerStream }

      it_behaves_like "an unimplemented RPC", :server_stream, "server streaming"
    end

    context "with a client streaming RPC" do
      let(:service_method) { :ClientStream }

      it_behaves_like "an unimplemented RPC", :client_stream, "client streaming"
    end

    context "with a bidirectional streaming RPC" do
      let(:service_method) { :BidiStream }

      it_behaves_like "an unimplemented RPC", :bidi_stream, "bidirectional streaming"
    end

    context "with a grpc-web-text request" do
      let(:service_method) { :ServerStream }
      let(:content_type) { ::GRPCWeb::ContentTypes::TEXT_CONTENT_TYPE }

      it "base64-encodes the trailer" do
        frames = ::GRPCWeb::MessageFraming.unpack_frames(Base64.strict_decode64(process.body))
        expect(frames.first.body).to start_with("grpc-status:12\r\n")
      end
    end
  end
end
