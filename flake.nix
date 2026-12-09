{
  description = "3DS game dev shell";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    devkitnix = {
      url = "github:bandithedoge/devkitNix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      devkitnix,
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ devkitnix.overlays.default ];
      };
      armShell = pkgs.mkShell.override {
        stdenv = pkgs.devkitNix.stdenvARM;
      };
    in
    {
      devShells.${system} = {
        default = armShell {
          packages = [
            pkgs.zig_0_16
            pkgs.azahar
          ];
          shellHook = ''
            export PATH="${pkgs.zig_0_16}/bin:${pkgs.azahar}/bin:$PATH"
            echo "zig:    $(command -v zig || echo missing)"
            echo "azahar: $(command -v azahar || echo missing)"
          '';
        };

        emu = pkgs.mkShell {
          packages = [
            pkgs.azahar
            pkgs.zig_0_16
          ];
        };
      };
    };
}
