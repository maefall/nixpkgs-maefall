{
  description = "maefall's custom packages and home-manager modules";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/25.11";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, rust-overlay, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in {

      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          # flectar-mail needs rustc 1.95, newer than the pinned nixpkgs.
          # Pin the exact version the upstream Cargo.toml declares.
          rustPkgs = pkgs.extend rust-overlay.overlays.default;
          rust = rustPkgs.rust-bin.stable."1.95.0".default;
          rustPlatform = rustPkgs.makeRustPlatform {
            cargo = rust;
            rustc = rust;
          };
        in
        pkgs.lib.filesystem.packagesFromDirectoryRecursive {
          callPackage = pkgs.callPackage;
          directory = ./packages;
        }
        // {
          flectar-mail = {
            default = pkgs.callPackage ./packages/flectar-mail {
              inherit rustPlatform;
            };
          };
        }
      );

      homeManagerModules =
        let
          dir = ./modules/home-manager;
          names = builtins.attrNames (builtins.readDir dir);
          toAttr = f: {
            name  = nixpkgs.lib.removeSuffix ".nix" f;
            value = import (dir + "/${f}");
          };
        in builtins.listToAttrs (map toAttr names);

      nixosModules =
        let
          dir = ./modules/nixos;
          names = builtins.attrNames (builtins.readDir dir);
          toAttr = f: {
            name  = nixpkgs.lib.removeSuffix ".nix" f;
            value = import (dir + "/${f}");
          };
        in builtins.listToAttrs (map toAttr names);
    };
}
