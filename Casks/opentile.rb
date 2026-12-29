cask "opentile" do
  version "1.8.0"
  sha256 "483b0650fdc762d3fdfbb1c3907c3d2e1391d5dc32e77204087b838d9994a93d"

  url "https://github.com/danieldominguez8/OpenTile/releases/download/v#{version}/OpenTile-#{version}.dmg"
  name "OpenTile"
  desc "Arrange Mac windows with keyboard shortcuts and custom layouts"
  homepage "https://danieldominguez8.github.io/OpenTile/"

  auto_updates true
  depends_on macos: :ventura

  app "OpenTile.app"
end
