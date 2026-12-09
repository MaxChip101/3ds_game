{
  description = "3ds daw dev shell";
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
    in
    {
      devShells.${system} = {
        default = pkgs.mkShell {
          packages = with pkgs; [
            zig_0_16
            azahar
          ];
        };
        dkp =
          (pkgs.mkShell.override {
            stdenv = pkgs.devkitNix.stdenvARM;
          })
            {
            };
      };
    };
}
