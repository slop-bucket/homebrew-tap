class Anyzig < Formula
  desc "Universal executables that run any version of zig and zls"
  homepage "https://github.com/marler8997/anyzig"
  url "https://github.com/marler8997/anyzig/archive/refs/tags/v2026_12_29.tar.gz"
  sha256 "796b721992e418a61679b116eb2a4e3d26fed51a9e87fb25a320a138a20d76f7"
  license "MIT"

  livecheck do
    url :stable
    regex(/^v?(\d+(?:[._]\d+)+)$/i)
    strategy :git do |tags, regex|
      tags.filter_map { |tag| tag[regex, 1]&.tr("_", ".") }
    end
  end

  bottle do
    root_url "https://github.com/slop-bucket/homebrew-tap/releases/download/anyzig-2026.12.29"
    sha256 cellar: :any_skip_relocation, arm64_tahoe:  "8da338de3b9439102d5523c301dd1402c3c962b67b8747f84bf40681cacbd342"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "6aa63ddb2c406b48cb6c75c5e4a53e3da94f7dad6b8ee3985d4eb4ee213bc510"
  end

  keg_only "it conflicts with zig and zls"

  depends_on "zig" => :build

  deny_network_access!

  def fetch
    system "zig", "build", "--fetch=all"
  end

  def version_tag
    version.to_s.tr(".", "_")
  end

  def install
    # zig-patch preserves the read-only permissions of Homebrew's Zig standard library.
    cp_r formula_opt_lib("zig")/"zig", buildpath/"zig-lib"
    chmod_R "u+w", buildpath/"zig-lib"
    ENV["ZIG_LIB_DIR"] = buildpath/"zig-lib"

    args = %W[-Dforce-version=v#{version_tag}]
    system "zig", "build", *args, *std_zig_args
    system "zig", "build", "install-zls", *args, *std_zig_args
  end

  test do
    assert_match "v#{version_tag}", shell_output("#{bin}/zig any version").strip
    assert_match "v#{version_tag}", shell_output("#{bin}/zls any version").strip
    system bin/"zig", "any", "list-installed"
    system bin/"zls", "any", "list-installed"
  end
end
