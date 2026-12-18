{ pkgs, ... }:

let
  # `:AI` backend: stdin is the prompt built by neovim.lua, stdout the text to insert
  nvim-ai = pkgs.writeShellApplication {
    name = "nvim-ai";
    runtimeInputs = [ pkgs.omp ];
    text = let
      # pinned so the eval tool always has sympy, whatever venv nvim runs in
      overlay = pkgs.writeText "nvim-ai.yml" ''
        python:
          interpreter: ${pkgs.python3.withPackages (ps: [ ps.sympy ps.numpy ])}/bin/python3
      '';
      system = pkgs.writeText "nvim-ai-system.md" ''
        You process text selected in a Neovim buffer. The user message gives the file type,
        read-only document context preceding the selection (given values, definitions,
        notation), the selection, and an instruction. Apply the instruction to the
        selection. With no specific instruction: solve, evaluate, or simplify the math in
        the selection; the user wants the tedious algebra and arithmetic done.

        - Do every non-trivial algebraic or numeric step with sympy in the python eval
          tool; never do arithmetic in your head. Use given values from the context.
        - Output ONLY the text to insert into the document: no preamble, no code fences,
          no mention of tools or of checking your work.
        - Write math in the file's native syntax: Typst math for typst (e.g.
          `$ V_1 = frac(207, 79) "V" approx 2.620 "V" $`), LaTeX for tex/markdown, plain
          text otherwise. Match the notation used in the context.
        - Be concise: the key intermediate steps a grader expects, then the result(s)
          with units; give exact forms plus a 4 significant figure decimal when useful.
          Answer only what the selection or instruction asks; no extra quantities.
      '';
    in ''
      # clean cwd: no project AGENTS.md/.venv leaks into the prompt or eval kernel
      dir="''${XDG_CACHE_HOME:-$HOME/.cache}/nvim-ai"
      mkdir -p "$dir"
      cd "$dir"
      exec omp -p --no-session --no-title --no-skills --no-rules --no-extensions --no-lsp \
        --tools eval --thinking medium \
        --config ${overlay} --system-prompt "$(<${system})"
    '';
  };
in
{
  programs.neovim = {
    enable = true;
    
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    withRuby = false;
    withPython3 = false;

    plugins = with pkgs.vimPlugins; [
      telescope-nvim
      telescope-zoxide
      telescope-undo-nvim

      luasnip
      nvim-lspconfig
      nvim-cmp
      cmp-nvim-lsp
      cmp-buffer
      cmp-path
      cmp_luasnip

      typst-preview-nvim

      (nvim-treesitter.withPlugins (p: [
      	p.systemverilog
      	p.vhdl
      	p.asm
        p.rust
      	p.c
        p.cpp
        p.bash
      	p.arduino
      	# p.matlab # inactive for now
      	p.nix
      	p.lua
      	p.luadoc
      	p.java
      	p.javadoc
      	p.python
      	p.yaml
      	p.json
        p.typst
      ]))
    ];

    extraPackages = with pkgs; [
      verible
      vhdl-ls
      asm-lsp
      rust-analyzer
      clang-tools
      arduino-language-server
      arduino-cli
      bash-language-server
      shellcheck # bashls diagnostics
      nil
      lua-language-server
      jdt-language-server
      pyright
      yaml-language-server
      vscode-langservers-extracted
      tinymist
      nvim-ai
    ];

    initLua = builtins.readFile ./neovim.lua;
  };

  # K falls back to :Man when no language server has hover info
  home.packages = with pkgs; [
    man-pages       # Linux syscalls and libc (man 2, 3)
    man-pages-posix # POSIX utilities and headers (man 1p, 3p)
  ];
}
