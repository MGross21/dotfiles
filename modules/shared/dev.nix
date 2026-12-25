{ lib, ... }:
{
  options.dev = {
    rust.enable = lib.mkEnableOption "the Rust toolchain";
    python.enable = lib.mkEnableOption "the Python toolchain";
    js.enable = lib.mkEnableOption "the JavaScript toolchain";
    jvm.enable = lib.mkEnableOption "the JVM / Kotlin toolchain";
    android.enable = lib.mkEnableOption "Android tooling";
    apple.enable = lib.mkEnableOption "the Swift / iOS toolchain";
  };
}
