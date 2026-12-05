{
  buildGoModule,
  fetchFromGitHub,
}: buildGoModule rec {
  pname = "pelican-wings";
  version = "1.0.0-rc.4";

  src = fetchFromGitHub {
    owner = "pelican-dev";
    repo = "wings";
    rev = "v${version}";
    hash = "sha256-oyBzRi//ljWRMhMpjDr569yTR2XJqtIxoLFCCTvu0Y8=";
  };

  vendorHash = "sha256-DqXKoi8uw5dbpK7tsu2qWq/kFG09SMX0HYhlE5JZng8=";

  # These tests set setgid/sticky bits, which the Nix build sandbox forbids.
  checkFlags = [
    "-skip=^(TestFilesystem_ChmodAppliesSpecialBitsFromUnixMode|TestFilesystem_ChmodKeepsSetgidAndSticky)$"
  ];

  # subPackages = [ "cmd/wings" ];

  # -X stamps the real version into the binary (otherwise `wings version` says "develop").
  ldflags = [ "-s" "-w" "-X github.com/pelican/wings/system.Version=${version}" ];
}
