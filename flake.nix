{
  description = "Dotify for Nix";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      # Systems with upstream builds supported by nixpkgs unstable.
      # (Upstream also has an Intel macOS build, but x86_64-darwin was
      # dropped from nixpkgs unstable.)
      systems = [ "x86_64-linux" "aarch64-darwin" ];
      forAll = f: nixpkgs.lib.genAttrs systems (s: f nixpkgs.legacyPackages.${s});
    in {
      packages = forAll (pkgs: {
        default = pkgs.callPackage ./package.nix { };
      });

      overlays.default = final: prev: {
        dotify = final.callPackage ./package.nix { };
      };
    };
}
