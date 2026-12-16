class Lfortran < Formula
  desc "Modern interactive LLVM-based Fortran compiler"
  homepage "https://lfortran.org"
  url "https://github.com/lfortran/lfortran/releases/download/v0.71.0/lfortran-0.71.0.tar.gz"
  sha256 "2b4f979c1f0862245c85c2d283957de92c8f15b3d625fde46e15dae5c25df961"
  license "BSD-3-Clause"

  livecheck do
    url :stable
    strategy :github_latest
    regex(/^v?(\d+(?:\.\d+)+)$/i)
  end

  bottle do
    root_url "https://github.com/fortran-lang/homebrew-fortran/releases/download/lfortran-0.71.0"
    sha256 cellar: :any, arm64_tahoe:   "31a7a4c1706a420c5fa8efd4a1e4a04f38f1bbff977d7a0e8d96da9b1e28b60d"
    sha256 cellar: :any, arm64_sequoia: "8beb0fbd8671d0b1f1df90b44d82b511d01b3372d0a3e51d2034b79308cc96f3"
    sha256 cellar: :any, arm64_linux:   "05f27b3c6f939e3103093f769ba3df9534dcc4ba1563413842fda9550a342c55"
    sha256 cellar: :any, x86_64_linux:  "598b3936a9e952a2ad11f2368330d9fedf27f211874a16035919636ecd19c55d"
  end

  depends_on "cmake" => :build
  depends_on "emscripten" => :build
  depends_on "ninja" => :build
  depends_on "node" => :build
  depends_on "python@3.15" => :build
  depends_on "lld"
  depends_on "llvm"
  depends_on "zlib"

  def install
    # wasm targets look for the SDK at "$EMSDK_PATH/upstream/emscripten/emcc",
    # but Homebrew's emscripten installs the SDK tree directly under libexec.
    # Link it into the expected layout; `caveats` points users at the same shim.
    (libexec/"emsdk/upstream").mkpath
    ln_s formula_opt_libexec("emscripten"), libexec/"emsdk/upstream/emscripten"
    ENV["EMSDK_PATH"] = (libexec/"emsdk").to_s
    # emcc's wrapper falls back to `command -v python3`, which is Xcode's 3.9
    # on macOS and absent on Linux under superenv; point it at our python.
    ENV["EMSDK_PYTHON"] = formula_opt_bin("python@3.15")/"python3.15"
    # emcc generates its sysroot into its cache, which lives in emscripten's
    # Cellar; the build sandbox only allows writes to our own.
    ENV["EM_CACHE"] = (buildpath/"emcache").to_s

    # 0.70.0 uses std::ldexpf/std::frexpf, which GCC 13's libstdc++ (in the
    # brew:main Linux container) does not declare; the float overloads of
    # std::ldexp/std::frexp are equivalent.
    inreplace "src/libasr/pass/intrinsic_functions.h" do |s|
      s.gsub! "std::ldexpf(", "std::ldexp("
      s.gsub! "std::frexpf(", "std::frexp("
    end

    # Homebrew's lld is shared-only; in-process LLD needs static archives to
    # mix with the static LLVM, so ELF keeps the compiler driver.
    inreplace "CMakeLists.txt", 'CMAKE_SYSTEM_NAME STREQUAL "Linux"', "FALSE"

    # superenv defaults to -Os and would override the -O3 release flags below;
    # keep -O3 to match upstream and conda-forge (compiler and runtime).
    ENV.O3

    cmake_args = std_cmake_args
    cmake_args << "-DCMAKE_CXX_FLAGS_RELEASE=-O3 -funroll-loops -DNDEBUG"
    # LLVM's static libraries drag in an unused libz3; don't record the load.
    cmake_args << "-DCMAKE_EXE_LINKER_FLAGS=-Wl,-dead_strip_dylibs" if OS.mac?
    cmake_args << "-DWITH_LLVM=ON"
    cmake_args << "-DWITH_LSP=yes"
    cmake_args << "-DWITH_TARGET_WASM=yes"
    if OS.linux? && Hardware::CPU.intel?
      cmake_args << "-DCMAKE_C_FLAGS=-fuse-ld=lld"
      cmake_args << "-DCMAKE_CXX_FLAGS=-fuse-ld=lld"
    end
    system "cmake", *cmake_args, "-G", "Ninja", "-B", "build"
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  def caveats
    <<~EOS
      Compiling to WebAssembly needs Emscripten, which is only a build dependency:
        brew install emscripten
        export EMSDK_PATH=#{opt_libexec}/emsdk
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/lfortran --version")

    (testpath/"hello.f90").write <<~EOS
      program hello
        print *, "Hello, World!"
      end
    EOS

    system bin/"lfortran", testpath/"hello.f90", "-o", testpath/"hello"
    assert_path_exists testpath/"hello"
    assert_equal "Hello, World!", shell_output("#{testpath}/hello").strip

    # The driver appends this to the link line for emscripten targets.
    assert_path_exists lib/"lfortran_runtime_wasm_emcc.o"

    (testpath/"read.f90").write <<~EOS
      program read_stdin
        integer :: x
        read(*, '(I4)') x
        if (x /= 42) error stop 1
      end
    EOS

    system bin/"lfortran", testpath/"read.f90", "-o", testpath/"read_stdin"
    assert_empty pipe_output("#{testpath}/read_stdin", "4 2 \n", 0)
  end
end
