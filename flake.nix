{
  description = "leancents: Type-safe money with proven split totals in Lean 4";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    treefmt-nix.url = "github:numtide/treefmt-nix";
    leankeel.url = "github:conao3/rust-leankeel/a5815bf6a1432902444e14514e26b9421ea0a1f0";
    leankeel.inputs.nixpkgs.follows = "nixpkgs";
    leanfran.url = "github:conao3/lean-leanfran/7c7a1edf5a25ca3d6351aa06617227215481e79a";
    leanfran.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.treefmt-nix.flakeModule ];

      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];

      perSystem =
        {
          pkgs,
          config,
          system,
          ...
        }:
        let
          leankeel = inputs.leankeel.packages.${system}.default;
          leanfran = inputs.leanfran.packages.${system}.leanfran;
          src = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [
              ./lakefile.toml
              ./lake-manifest.json
              ./lean-toolchain
              ./LeanCents.lean
              ./LeanCents
              ./Tests.lean
              ./Tests
              ./TestMain.lean
              ./LICENSE
            ];
          };
        in
        {
          packages.default = pkgs.stdenv.mkDerivation {
            pname = "leancents";
            inherit (builtins.fromTOML (builtins.readFile ./lakefile.toml)) version;
            inherit src;
            nativeBuildInputs = [ pkgs.lean4 ];
            buildPhase = ''
              runHook preBuild
              export HOME="$TMPDIR"
              lake build --wfail LeanCents leancents_test
              lake test
              runHook postBuild
            '';
            installPhase = ''
              runHook preInstall
              mkdir -p "$out/bin" "$out/share/leancents"
              cp .lake/build/bin/leancents_test "$out/bin/leancents-test"
              cp -r LeanCents.lean LeanCents lakefile.toml lake-manifest.json lean-toolchain LICENSE "$out/share/leancents/"
              cp -r .lake/build "$out/share/leancents/build"
              runHook postInstall
            '';
            meta = {
              description = "Type-safe money with proven split totals in Lean 4";
              license = pkgs.lib.licenses.asl20;
              mainProgram = "leancents-test";
            };
          };

          treefmt = {
            projectRootFile = "flake.nix";
            programs.nixfmt.enable = true;
          };

          devShells.default = pkgs.mkShell {
            packages = [
              pkgs.lean4
              pkgs.gnumake
              leankeel
              config.treefmt.build.wrapper
            ];
          };

          devShells.bindings = pkgs.mkShell {
            packages = [
              pkgs.lean4
              pkgs.gnumake
              leanfran
              pkgs.nodejs
              pkgs.typescript
              pkgs.python3
              pkgs.uv
              pkgs.rustc
              pkgs.cargo
              pkgs.go
              pkgs.gcc
              config.treefmt.build.wrapper
            ];
          };
        };
    };
}
