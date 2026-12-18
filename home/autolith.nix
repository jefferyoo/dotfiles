{ pkgs, inputs, ... }:

{
  home.packages = [
    inputs.autolith.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  # Settings changed in-app persist to preferences.sexp, so init.lisp can stay read-only
  xdg.configFile."autolith/init.lisp".source = ./autolith.lisp;
}
