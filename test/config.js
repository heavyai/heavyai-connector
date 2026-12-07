// SPDX-FileCopyrightText: Copyright (c) 2026, NVIDIA CORPORATION & AFFILIATES. All rights reserved.
// SPDX-License-Identifier: Apache-2.0

const fs = require("fs")
const path = require("path")

require("@babel/register")({
  ignore: [/node_modules/, /thrift/]
})

// The generated Thrift browser bindings use implicit globals. Apply the same
// adapter used by webpack so unit tests can import them as CommonJS modules.
const babelLoader = require.extensions[".js"]
const thriftDirectory = path.join(__dirname, "..", "thrift")
const transformThrift = require("../scripts/thrift-globals-to-exports-loader")

globalThis.Thrift = require("thrift").Thrift

require.extensions[".js"] = function loadJavaScript(module, fileName) {
  if (fileName.startsWith(`${thriftDirectory}${path.sep}`)) {
    const source = fs.readFileSync(fileName, "utf8")
    const transformed = transformThrift.call({ resourcePath: fileName }, source)
    module._compile(transformed, fileName)
    return
  }

  babelLoader(module, fileName)
}
