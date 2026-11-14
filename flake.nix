{
  description = "brotli as a single self-contained binary";

  nixConfig = {
    extra-substituters = [ "https://unpins.cachix.org" ];
    extra-trusted-public-keys = [ "unpins.cachix.org-1:DDaShjbZ8VvcqxeTcAU3kV9vxZQBlyb7V/uLBHfTynI=" ];
  };

  inputs.unpins-lib.url = "github:unpins/nix-lib";

  # One program (`brotli`, `-d` to decompress). `multicall` below declares
  # just that one program, only to route every build — the `.exe` included —
  # through the unpin-llvm engine. Windows is the engine's mingw cross
  # (clang/lld + UCRT), not Cosmopolitan.
  #
  # nixpkgs installs library man3 pages (constants/decode/encode/types.h.3)
  # beside brotli.1; ship only the tool, so `tune` drops man3 on every target
  # (else withMan embeds them). Same tune native + windows → the mingw cross
  # harvests its own brotli.1, so no winManRoot and no graft.
  outputs = { self, unpins-lib }:
    let
      ulib = unpins-lib.lib;
      # Prune the library man3 pages; state the test gate explicitly.
      tune = drv: drv.overrideAttrs (old: {
        # nixpkgs already runs brotli's ctest suite under this same gate
        # (stdenv ands doCheck with canExecute); stated here so the suite keeps
        # running if nixpkgs stops enabling it. 12/12 pass under static-musl.
        doCheck = drv.stdenv.buildPlatform.canExecute drv.stdenv.hostPlatform;
        postInstall = (old.postInstall or "") + "\n" + ''
          for o in $outputs; do
            d="''${!o}"
            rm -rf "$d/share/man/man3"
          done
        '';
      });
    in
    ulib.mkStandaloneFlake {
      inherit self;
      name = "brotli";
      smoke = [ "--version" ];
      smokePattern = "brotli 1";

      engine = "unpin-llvm";
      multicall = {
        # The `.exe` on the engine too, not the nixpkgs mingw-gcc cross.
        windows = true;
        programs = [{ name = "brotli"; }];
      };

      build = pkgs: tune pkgs.pkgsStatic.brotli;
      windowsBuild = pkgs: tune (ulib.mingwStaticCross pkgs).brotli;
    };
}
