import { Metadata, RpcError } from "grpc-web";

import { HelloServiceClient } from "./pb-ts/HelloServiceClientPb";
import { EmptyRequest, HelloRequest } from "./pb-ts/hello_pb";

// grpc-web sends requests with XMLHttpRequest, which Node doesn't have.
globalThis.XMLHttpRequest = require("xhr2");

// Usage: node dist/client.js http://server:port grpcMethod username password name
const [serverUrl, grpcMethod, username, password, helloName] = process.argv.slice(2);

const client = new HelloServiceClient(serverUrl);
const metadata: Metadata = {};

if (username && password) {
  const encodedCredentials = Buffer.from(`${username}:${password}`).toString("base64");
  metadata["Authorization"] = `Basic ${encodedCredentials}`;
}

function call(): Promise<{ toObject(): object }> {
  switch (grpcMethod) {
    case "SayHello": {
      const request = new HelloRequest();
      request.setName(helloName);
      return client.sayHello(request, metadata);
    }
    case "SayNothing":
      return client.sayNothing(new EmptyRequest(), metadata);
    default:
      return Promise.reject(new Error(`Unknown gRPC method ${grpcMethod}`));
  }
}

// RpcError's message isn't enumerable, so JSON.stringify would drop it.
call().then(
  (response) => console.log(JSON.stringify({ response: response.toObject() })),
  (error: RpcError) => console.log(JSON.stringify({ error: { code: error.code, message: error.message } })),
);
