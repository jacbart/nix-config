# midnight — Lua dialect (JSX-style markup, match/classes/catch) that
# compiles to Lua; Harmony bots (~/workspace/personal/harmony) are written in
# it. `midnight compile`/`fmt`/`lint` need the CLI on PATH; the server itself
# shells out to `midnight compile -p <file>` (MIDNIGHT_BIN, or `midnight` on
# PATH) to turn .mn files into Lua at bot-load time.
{
  lib,
  buildGoModule,
  fetchFromGitHub,
  go_1_27,
}:

# go.mod requires go >= 1.27; nixpkgs' default `go` here is 1.26.
(buildGoModule.override { go = go_1_27; }) rec {
  pname = "midnight";
  version = "unstable-2026-11-22";

  src = fetchFromGitHub {
    owner = "taybart";
    repo = "midnight";
    rev = "b7227b6681fd1ac2ce6ccf070d7d29a513c1cc5e";
    hash = "sha256-uwwmXpA5iPQPIMW6raApXHVfviFwJSZVkuuGRhOwinw=";
  };

  # cmd/midnight's main.go dispatches to `convert`/`lsp` subcommands whose
  # implementations (convert.go / lsp.go) aren't in this tree at this rev —
  # an upstream gap, not a packaging bug. Harmony's own use of `midnight`
  # (`compile`, plus `fmt`/`lint` for development) never calls either, so
  # stub them rather than carry a bigger patch. Drop once upstream restores
  # the real files.
  postPatch = ''
        cat > cmd/midnight/stubs.go <<'EOF'
    package main

    import "fmt"

    func convertCommand(args []string) int {
    	fmt.Println("convert: not available in this build")
    	return 1
    }

    func lspCommand(args []string) int {
    	fmt.Println("lsp: not available in this build")
    	return 1
    }
    EOF
  '';

  subPackages = [ "cmd/midnight" ];

  vendorHash = "sha256-98FflhCyjhFx6q3EzcvbsOGoMaDlDp4NJJOdplzY9UM=";

  ldflags = [
    "-s"
    "-w"
  ];

  doCheck = false;

  meta = {
    description = "Lua dialect with JSX-style markup, compiled to Lua (gopher-lua fork)";
    homepage = "https://github.com/taybart/midnight";
    license = lib.licenses.mit;
    mainProgram = "midnight";
    platforms = lib.platforms.unix;
  };
}
