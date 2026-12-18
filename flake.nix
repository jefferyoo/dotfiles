{
  description = "Configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    catppuccin.url = "github:catppuccin/nix";

    nix-index-database.url = "github:nix-community/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";

    # Not following nixpkgs: autolith pins its own tested nixpkgs (matches its binary cache)
    autolith.url = "github:lambda-symbolics/autolith";

#     xdg-termfilepickers.url = "github:Guekka/xdg-desktop-portal-termfilepickers/195ba6bb4a4f0224b0e749f2198fc88696be6383";
  };

  outputs = { nixpkgs, home-manager, catppuccin, ... } @ inputs: {
    nixosConfigurations.yoops = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        ./hardware-configuration.nix # Include the results of the hardware scan

        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "backup";
          home-manager.extraSpecialArgs = {
            inherit inputs;
          };

          home-manager.users.yoops = {
            imports = [
              ./home.nix

              catppuccin.homeModules.catppuccin
#               xdg-termfilepickers.homeManagerModules.default
            ];
          };
        }
      ];
    };
  };
}
