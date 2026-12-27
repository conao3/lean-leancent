{
  description = "leancent: Type-safe money arithmetic, rounding, and allocation verified in Lean 4";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    treefmt-nix.url = "github:numtide/treefmt-nix";
    leankeel.url = "github:conao3/rust-leankeel";
    leankeel.inputs.nixpkgs.follows = "nixpkgs";
    leanfran.url = "github:conao3/lean-leanfran";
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
          leankeel = inputs.leankeel.packages.${system}.default.overrideAttrs { doCheck = false; };
          leanfran = inputs.leanfran.packages.${system}.leanfran;
          src = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [
              ./lakefile.toml
              ./lake-manifest.json
              ./lean-toolchain
              ./Leancent.lean
              ./Leancent
              ./Tests.lean
              ./Tests
              ./Main.lean
              ./TestMain.lean
              ./ParityMain.lean
              ./bindings/parity-cases.json
              ./LICENSE
            ];
          };
        in
        {
          packages.default = pkgs.stdenv.mkDerivation {
            pname = "leancent";
            inherit (builtins.fromTOML (builtins.readFile ./lakefile.toml)) version;
            inherit src;
            nativeBuildInputs = [ pkgs.lean4 ];
            buildPhase = ''
              runHook preBuild
              export HOME="$TMPDIR"
              lake build --wfail Leancent leancent leancent_test leancent_parity
              lake test
              lake exe leancent_parity bindings/parity-cases.json
              runHook postBuild
            '';
            installPhase = ''
              runHook preInstall
              mkdir -p "$out/bin" "$out/share/leancent"
              cp .lake/build/bin/leancent "$out/bin/leancent"
              cp .lake/build/bin/leancent_test "$out/bin/leancent-test"
              cp -r Leancent.lean Leancent lakefile.toml lake-manifest.json lean-toolchain LICENSE "$out/share/leancent/"
              cp -r .lake/build "$out/share/leancent/build"
              runHook postInstall
            '';
            meta = {
              description = "Type-safe money arithmetic, rounding, and allocation verified in Lean 4";
              license = pkgs.lib.licenses.asl20;
              mainProgram = "leancent-test";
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
              pkgs.nodejs_24
              pkgs.pnpm
              leankeel
              config.treefmt.build.wrapper
            ];
            # The type-aware linter of site/ ships a static build that also runs on NixOS.
            shellHook = pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
              export TSRS_BINARY="$(git rev-parse --show-toplevel)/site/node_modules/.pnpm/node_modules/@tsrs/linux-x64-musl/tsrs"
            '';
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
