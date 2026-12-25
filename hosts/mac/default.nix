{ ... }:
{
  networking.hostName = "mac";

  theming.name = "osaka-jade";

  dev = {
    rust.enable = true;
    python.enable = true;
    js.enable = true;
    apple.enable = true;
  };
}
