class VscodeLanguageServers < Formula
  desc "CSS/LESS/SCSS, HTML, and JSON language servers from VS Code"
  homepage "https://github.com/microsoft/vscode"
  url "https://github.com/microsoft/vscode/archive/refs/tags/1.149.1.tar.gz"
  sha256 "a56a30a3ca6927a2bb8153f921e6bafccff556281e36ebeee22e34e34282c1db"
  license "MIT"

  livecheck do
    url :stable
    strategy :github_latest
  end

  bottle do
    root_url "https://github.com/slop-bucket/homebrew-tap/releases/download/vscode-language-servers-1.149.0"
    sha256 cellar: :any_skip_relocation, arm64_tahoe:  "c7496f5109818f530ad5f65093b8b203838353ebf9cf83f84e146a7a9efe4ddd"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "56f03d8829d8e0d382e0b1166ad2eda3209d1e7c34ac425dfe8d9529a1433a18"
  end

  depends_on "pnpm" => :build
  depends_on "typescript" => :build
  depends_on "node"

  SERVERS = %w[css json html].freeze

  def install
    inreplace "extensions/json-language-features/server/tsconfig.json" do |s|
      s.gsub!(/^\s*"sourceMap": true,\n/, "")
      s.gsub!(%r{^\s*"sourceRoot": "\.\./src",\n}, "")
    end
    inreplace "extensions/json-language-features/server/src/node/jsonServerMain.ts",
              "fs.readFile(uri.fsPath, encoding)",
              "fs.readFile(uri.fsPath, encoding ?? null)"
    inreplace "extensions/html-language-features/server/src/modes/javascriptLibs.ts",
              "../../node_modules/typescript/lib",
              "node_modules/typescript/lib"

    pnpm_args = %W[
      --ignore-workspace
      --node-linker=hoisted
      --store-dir=#{buildpath}/.pnpm-store
    ]

    SERVERS.each do |lang|
      cd "extensions/#{lang}-language-features/server" do
        system "pnpm", "install", *pnpm_args
        if lang == "html"
          # HTML language server requires TypeScript 6's createLanguageService API at runtime.
          system "pnpm", "add", *pnpm_args, "typescript@npm:@typescript/typescript6"
        end
        system "tsc"
        rm_r("node_modules/@types") if (Pathname.pwd/"node_modules/@types").exist?
        items = %w[node_modules out package.json]
        items << "lib" if (Pathname.pwd/"lib").exist?
        (libexec/lang).install items
      end

      bin_name = "vscode-#{lang}-language-server"
      (bin/bin_name).write <<~SH
        #!/bin/sh
        exec "#{formula_opt_bin("node")}/node" "#{libexec}/#{lang}/out/node/#{lang}ServerNodeMain.js" "$@"
      SH
      chmod 0755, bin/bin_name
    end
  end

  test do
    require "open3"

    json = <<~JSON
      {
        "jsonrpc": "2.0",
        "id": 1,
        "method": "initialize",
        "params": {
          "processId": null,
          "rootUri": null,
          "capabilities": {}
        }
      }
    JSON

    input = "Content-Length: #{json.bytesize}\r\n\r\n#{json}"
    SERVERS.each do |lang|
      Open3.popen2(bin/"vscode-#{lang}-language-server", "--stdio") do |stdin, stdout, wait_thr|
        stdin.write(input)
        stdin.flush
        header = stdout.gets("\r\n\r\n")
        assert_match(/Content-Length: \d+/, header)
        length = header[/Content-Length: (\d+)/, 1].to_i
        body = stdout.read(length)
        assert_match(/"capabilities":/, body)
        Process.kill("TERM", wait_thr.pid)
      end
    end
  end
end
