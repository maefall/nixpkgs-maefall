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

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      rust-overlay,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;

      # flectar-mail needs rustc 1.95, newer than the pinned nixpkgs.
      # Pin the exact version the upstream Cargo.toml declares.
      rustFor =
        pkgs:
        let
          rustPkgs = pkgs.extend rust-overlay.overlays.default;
          rust = rustPkgs.rust-bin.stable."1.95.0".default;
        in
        {
          inherit rust;
          rustPlatform = rustPkgs.makeRustPlatform {
            cargo = rust;
            rustc = rust;
          };
        };
    in
    {

      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (rustFor pkgs) rustPlatform;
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

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (rustFor pkgs) rust rustPlatform;
          flectar = pkgs.callPackage ./packages/flectar-mail { inherit rustPlatform; };
        in
        {
          flectar-mail = pkgs.mkShell {
            packages = flectar.nativeBuildInputs ++ flectar.buildInputs ++ [ rust ];
          };
        }
      );

      homeManagerModules =
        let
          dir = ./modules/home-manager;
          names = builtins.attrNames (builtins.readDir dir);
          toAttr = f: {
            name = nixpkgs.lib.removeSuffix ".nix" f;
            value = import (dir + "/${f}");
          };
        in
        builtins.listToAttrs (map toAttr names);

      nixosModules =
        let
          dir = ./modules/nixos;
          names = builtins.attrNames (builtins.readDir dir);
          toAttr = f: {
            name = nixpkgs.lib.removeSuffix ".nix" f;
            value = import (dir + "/${f}");
          };
        in
        builtins.listToAttrs (map toAttr names);
    };
}
